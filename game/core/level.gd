class_name LevelData
extends RefCounted

var level_id: String = ""
var level_version: int = 1
var title_key: String = ""
var task_key: String = ""
var board_size: Vector2 = Vector2(1200.0, 700.0)
var build_rect: Rect2 = Rect2(10.0, 40.0, 1180.0, 640.0)
var fixtures: Array[Dictionary] = []
var inventory: Dictionary = {}
var goal: Dictionary = {}
var time_cap_ticks: int = 1800
var hint_ghost: Dictionary = {}
var hints: Array[String] = []


static func load_from_file(path: String) -> LevelData:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return null
	return from_dict(parsed)


static func from_dict(data: Dictionary) -> LevelData:
	var lvl: LevelData = LevelData.new()
	lvl.level_id = str(data.get("level_id", ""))
	lvl.level_version = int(data.get("level_version", 1))
	lvl.title_key = str(data.get("title_key", ""))
	lvl.task_key = str(data.get("task_key", ""))

	var board: Dictionary = data.get("board", {})
	lvl.board_size = Vector2(float(board.get("w", 1200.0)), float(board.get("h", 700.0)))
	var br: Array = board.get("build_rect", [10, 40, 1180, 640])
	if br.size() == 4:
		lvl.build_rect = Rect2(float(br[0]), float(br[1]), float(br[2]), float(br[3]))

	var raw_fixtures: Array = data.get("fixtures", [])
	for item: Variant in raw_fixtures:
		if item is Dictionary:
			lvl.fixtures.append((item as Dictionary).duplicate(true))

	var inv: Dictionary = data.get("inventory", {})
	for k: Variant in inv.keys():
		lvl.inventory[str(k)] = int(inv[k])

	var g: Variant = data.get("goal", {})
	if g is Dictionary:
		lvl.goal = (g as Dictionary).duplicate(true)

	lvl.time_cap_ticks = int(data.get("time_cap_ticks", 1800))

	var hg: Variant = data.get("hint_ghost", {})
	if hg is Dictionary:
		lvl.hint_ghost = (hg as Dictionary).duplicate(true)

	var raw_hints: Array = data.get("hints", [])
	for h: Variant in raw_hints:
		lvl.hints.append(str(h))

	return lvl


func get_fixture_rect(fix: Dictionary) -> Rect2:
	var ftype: String = str(fix.get("type", ""))
	if ftype == "bell_button":
		var rx: float = float(fix.get("rest_x", 1134.0))
		var y: float = float(fix.get("y", 650.0))
		return Rect2(rx - 8.0, y - 22.0, 16.0, 44.0)
	var r: Array = fix.get("rect", [])
	if r.size() == 4:
		return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	return Rect2()
