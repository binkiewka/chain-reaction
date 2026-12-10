extends Node

signal warning_raised(message_key: String)

const SCHEMA_VERSION: int = 1
const DEFAULT_PATH: String = "user://workbench_save.json"

var last_warning_key: String = ""
var simulate_write_failure: bool = false

var _save_path: String = DEFAULT_PATH
var _data: Dictionary = {}


func _init() -> void:
	_data = _default_data()


func _ready() -> void:
	load_from_disk()


func _default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"progress": {},
		"drafts": {},
		"settings": Settings.to_dict(),
	}


func set_save_path(path: String) -> void:
	_save_path = path
	_data = _default_data()
	last_warning_key = ""


func get_save_path() -> String:
	return _save_path


func _bak_path() -> String:
	return _save_path + ".bak"


func _tmp_path() -> String:
	return _save_path + ".tmp"


func _corrupt_path() -> String:
	if _save_path.ends_with(".json"):
		return _save_path.trim_suffix(".json") + ".corrupt.json"
	return _save_path + ".corrupt.json"


func load_from_disk() -> bool:
	last_warning_key = ""
	if not FileAccess.file_exists(_save_path):
		if FileAccess.file_exists(_bak_path()):
			var bak_res: Dictionary = _read_and_validate_file(_bak_path())
			if bak_res["ok"]:
				_data = bak_res["data"]
				Settings.apply_dict(_data["settings"])
				return true
		_data = _default_data()
		return true

	var main_res: Dictionary = _read_and_validate_file(_save_path)
	if main_res["ok"]:
		_data = main_res["data"]
		Settings.apply_dict(_data["settings"])
		return true

	# Main file is corrupt: preserve it and fall back without overwriting .bak
	_preserve_corrupt_file(_save_path)
	if FileAccess.file_exists(_bak_path()):
		var bak_res: Dictionary = _read_and_validate_file(_bak_path())
		if bak_res["ok"]:
			_data = bak_res["data"]
			Settings.apply_dict(_data["settings"])
			_raise_warning("err_save_corrupt")
			return false

	_data = _default_data()
	_raise_warning("err_save_corrupt")
	return false


func _preserve_corrupt_file(path: String) -> void:
	var corrupt: String = _corrupt_path()
	if FileAccess.file_exists(corrupt):
		DirAccess.remove_absolute(corrupt)
	var err: Error = DirAccess.rename_absolute(path, corrupt)
	if err != OK:
		var src: FileAccess = FileAccess.open(path, FileAccess.READ)
		if src != null:
			var content: String = src.get_as_text()
			src.close()
			var dst: FileAccess = FileAccess.open(corrupt, FileAccess.WRITE)
			if dst != null:
				dst.store_string(content)
				dst.close()
		DirAccess.remove_absolute(path)


func _read_and_validate_file(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "data": {}}
	var raw: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(raw) != OK or not (json.data is Dictionary):
		return {"ok": false, "data": {}}
	return _validate_envelope(json.data)


func _validate_envelope(raw: Dictionary) -> Dictionary:
	if not raw.has("schema_version") or int(raw["schema_version"]) != SCHEMA_VERSION:
		return {"ok": false, "data": {}}
	if typeof(raw["schema_version"]) != TYPE_INT and typeof(raw["schema_version"]) != TYPE_FLOAT:
		return {"ok": false, "data": {}}
	var progress: Variant = raw.get("progress", {})
	var drafts: Variant = raw.get("drafts", {})
	var settings_val: Variant = raw.get("settings", {})
	if (
		not (progress is Dictionary)
		or not (drafts is Dictionary)
		or not (settings_val is Dictionary)
	):
		return {"ok": false, "data": {}}
	var clean: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"progress": (progress as Dictionary).duplicate(true),
		"drafts": (drafts as Dictionary).duplicate(true),
		"settings": (settings_val as Dictionary).duplicate(true),
	}
	return {"ok": true, "data": clean}


func save_to_disk() -> bool:
	_data["schema_version"] = SCHEMA_VERSION
	_data["settings"] = Settings.to_dict()
	if simulate_write_failure:
		_raise_warning("err_save_write")
		return false

	var json_str: String = JSON.stringify(_data, "  ")
	var tmp: String = _tmp_path()
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		_raise_warning("err_save_write")
		return false
	file.store_string(json_str)
	file.flush()
	file.close()

	var verify_res: Dictionary = _read_and_validate_file(tmp)
	if not verify_res["ok"]:
		DirAccess.remove_absolute(tmp)
		_raise_warning("err_save_write")
		return false

	# Backup existing valid main file before replacing
	if FileAccess.file_exists(_save_path):
		var cur_res: Dictionary = _read_and_validate_file(_save_path)
		if cur_res["ok"]:
			var bak: String = _bak_path()
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(bak)
			DirAccess.rename_absolute(_save_path, bak)
		else:
			DirAccess.remove_absolute(_save_path)

	var rename_err: Error = DirAccess.rename_absolute(tmp, _save_path)
	if rename_err != OK:
		# Fallback copy if rename across virtual filesystems fails
		var dst: FileAccess = FileAccess.open(_save_path, FileAccess.WRITE)
		if dst == null:
			_raise_warning("err_save_write")
			return false
		dst.store_string(json_str)
		dst.flush()
		dst.close()
		DirAccess.remove_absolute(tmp)
	return true


func save_draft(level_id: String, layout_dict: Dictionary) -> bool:
	var drafts: Dictionary = _data["drafts"]
	var had_previous: bool = drafts.has(level_id)
	var previous: Variant = drafts.get(level_id, null)
	drafts[level_id] = layout_dict.duplicate(true)
	if save_to_disk():
		return true
	if had_previous:
		drafts[level_id] = previous
	else:
		drafts.erase(level_id)
	return false


func preserve_draft_copy(source_level_id: String, archive_level_id: String) -> bool:
	var drafts: Dictionary = _data.get("drafts", {})
	if not drafts.has(source_level_id) or drafts.has(archive_level_id):
		return false
	var original: Variant = drafts[source_level_id]
	if not (original is Dictionary):
		return false
	drafts[archive_level_id] = (original as Dictionary).duplicate(true)
	if save_to_disk():
		return true
	drafts.erase(archive_level_id)
	return false


func get_draft(level_id: String) -> Dictionary:
	var drafts: Dictionary = _data.get("drafts", {})
	if drafts.has(level_id) and drafts[level_id] is Dictionary:
		return (drafts[level_id] as Dictionary).duplicate(true)
	return {}


func clear_draft(level_id: String) -> bool:
	var drafts: Dictionary = _data["drafts"]
	drafts.erase(level_id)
	return save_to_disk()


func record_solve(level_id: String, ticks: int) -> bool:
	var progress: Dictionary = _data["progress"]
	var entry: Dictionary = {}
	if progress.has(level_id) and progress[level_id] is Dictionary:
		entry = (progress[level_id] as Dictionary).duplicate(true)
	entry["solved"] = true
	var prev_best: int = int(entry.get("best_ticks", 0))
	if prev_best <= 0 or ticks < prev_best:
		entry["best_ticks"] = ticks
	progress[level_id] = entry
	return save_to_disk()


func get_progress(level_id: String) -> Dictionary:
	var progress: Dictionary = _data.get("progress", {})
	if progress.has(level_id) and progress[level_id] is Dictionary:
		return (progress[level_id] as Dictionary).duplicate(true)
	return {"solved": false, "best_ticks": 0}


func save_settings() -> bool:
	return save_to_disk()


func _raise_warning(key: String) -> void:
	last_warning_key = key
	warning_raised.emit(key)
