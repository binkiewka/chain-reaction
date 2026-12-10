class_name LayoutData
extends RefCounted

const SCHEMA_VERSION: int = 1
const FREE_BUILD_MAX_PARTS: int = 64
const MAX_STABLE_INDEX: int = 1_000_000_000

var schema_version: int = SCHEMA_VERSION
var level_id: String = ""
var level_version: int = 1
var parts: Array[Dictionary] = []


static func empty_for_level(level: LevelData) -> LayoutData:
	var layout := LayoutData.new()
	layout.schema_version = SCHEMA_VERSION
	layout.level_id = level.level_id
	layout.level_version = level.level_version
	layout.parts = []
	return layout


func duplicate_layout() -> LayoutData:
	var copy := LayoutData.new()
	copy.schema_version = schema_version
	copy.level_id = level_id
	copy.level_version = level_version
	for p: Dictionary in parts:
		copy.parts.append(p.duplicate(true))
	return copy


func to_dict() -> Dictionary:
	var out_parts: Array[Dictionary] = []
	for p: Dictionary in parts:
		out_parts.append(p.duplicate(true))
	return {
		"schema_version": schema_version,
		"level_id": level_id,
		"level_version": level_version,
		"parts": out_parts,
	}


func sorted_parts() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for p: Dictionary in parts:
		copy.append(p.duplicate(true))
	copy.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var oa: int = int(a.get("order", 0))
			var ob: int = int(b.get("order", 0))
			if oa != ob:
				return oa < ob
			return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return copy


func count_by_type(part_type: String) -> int:
	var total: int = 0
	for p: Dictionary in parts:
		if str(p.get("type", "")) == part_type:
			total += 1
	return total


func next_id_and_order() -> Dictionary:
	var max_order: int = 0
	var max_num: int = 0
	for p: Dictionary in parts:
		max_order = maxi(max_order, int(p.get("order", 0)))
		var pid: String = str(p.get("id", ""))
		if pid.begins_with("p"):
			var suffix: String = pid.substr(1)
			if suffix.is_valid_int():
				max_num = maxi(max_num, int(suffix))
	return {
		"id": "p%d" % (max_num + 1),
		"order": max_order + 1,
	}


static func _is_finite_number(val: Variant) -> bool:
	if typeof(val) != TYPE_INT and typeof(val) != TYPE_FLOAT:
		return false
	var f: float = float(val)
	return not is_nan(f) and not is_inf(f)


static func _is_stable_part_id(part_id: String) -> bool:
	if not part_id.begins_with("p") or part_id.length() < 2:
		return false
	var suffix: String = part_id.substr(1)
	if not suffix.is_valid_int() or suffix.length() > 10:
		return false
	var index: int = int(suffix)
	return index > 0 and index <= MAX_STABLE_INDEX


static func _is_exact_integer(val: Variant) -> bool:
	if not _is_finite_number(val):
		return false
	var number: float = float(val)
	if absf(number) > float(MAX_STABLE_INDEX):
		return false
	return float(int(number)) == number


static func validate(data: Variant, level: LevelData) -> Dictionary:
	var raw: Variant = data
	if data is String:
		var json := JSON.new()
		if json.parse(data as String) != OK:
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		raw = json.data

	if not (raw is Dictionary):
		return {"ok": false, "error_key": "err_invalid_json", "layout": null}

	var dict: Dictionary = raw
	var sv: Variant = dict.get("schema_version", null)
	if not _is_exact_integer(sv) or int(sv) != SCHEMA_VERSION:
		return {"ok": false, "error_key": "err_schema_version", "layout": null}

	var lid: Variant = dict.get("level_id", null)
	var lver: Variant = dict.get("level_version", null)
	if not (lid is String) or str(lid) != level.level_id:
		return {"ok": false, "error_key": "err_level_mismatch", "layout": null}
	if not _is_exact_integer(lver) or int(lver) != level.level_version:
		return {"ok": false, "error_key": "err_level_mismatch", "layout": null}

	var raw_parts: Variant = dict.get("parts", null)
	if not (raw_parts is Array):
		return {"ok": false, "error_key": "err_invalid_json", "layout": null}
	if level.level_id == "free_build" and (raw_parts as Array).size() > FREE_BUILD_MAX_PARTS:
		return {"ok": false, "error_key": "err_free_build_cap", "layout": null}

	var layout := empty_for_level(level)
	var seen_ids: Dictionary = {}
	var seen_orders: Dictionary = {}
	var counts: Dictionary = {}

	for item: Variant in raw_parts as Array:
		if not (item is Dictionary):
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		var p: Dictionary = item

		var pid_v: Variant = p.get("id", null)
		if not (pid_v is String) or (pid_v as String).is_empty():
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		var pid: String = pid_v
		if level.level_id == "free_build" and not _is_stable_part_id(pid):
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		if seen_ids.has(pid):
			return {"ok": false, "error_key": "err_duplicate_id", "layout": null}
		seen_ids[pid] = true

		var ptype_v: Variant = p.get("type", null)
		if not (ptype_v is String) or not PartDefs.is_known_type(str(ptype_v)):
			return {"ok": false, "error_key": "err_unknown_part", "layout": null}
		var ptype: String = ptype_v

		var xv: Variant = p.get("x", null)
		var yv: Variant = p.get("y", null)
		var rotv: Variant = p.get("rot", 0.0)
		var orderv: Variant = p.get("order", 0)
		var flipv: Variant = p.get("flip", false)
		if (
			not _is_finite_number(xv)
			or not _is_finite_number(yv)
			or not _is_finite_number(rotv)
			or not _is_finite_number(orderv)
		):
			return {"ok": false, "error_key": "err_non_finite", "layout": null}
		if not (flipv is bool):
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}

		if not _is_exact_integer(orderv):
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		var rot_f: float = float(rotv)
		var order_i: int = int(orderv)
		if (
			float(order_i) != float(orderv)
			or order_i < 1
			or order_i > MAX_STABLE_INDEX
			or seen_orders.has(order_i)
		):
			return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		seen_orders[order_i] = true
		for key: Variant in p.keys():
			if not ["id", "order", "type", "x", "y", "rot", "flip", "mark"].has(str(key)):
				return {"ok": false, "error_key": "err_invalid_json", "layout": null}
		var flip_b: bool = flipv
		if not PartDefs.can_rotate(ptype) and absf(rot_f) > 0.001:
			return {"ok": false, "error_key": "err_unsupported_transform", "layout": null}
		if not PartDefs.can_flip(ptype) and flip_b:
			return {"ok": false, "error_key": "err_unsupported_transform", "layout": null}

		var count_so_far: int = int(counts.get(ptype, 0)) + 1
		counts[ptype] = count_so_far
		if count_so_far > int(level.inventory.get(ptype, 0)):
			return {"ok": false, "error_key": "err_over_inventory", "layout": null}

		var clean_part: Dictionary = {
			"id": pid,
			"order": order_i,
			"type": ptype,
			"x": float(xv),
			"y": float(yv),
			"rot": rot_f,
			"flip": flip_b,
		}
		if ptype == "target_marble":
			var expected_mark: String = str(level.goal.get("target_mark", ""))
			if expected_mark.is_empty() or str(p.get("mark", "")) != expected_mark:
				return {"ok": false, "error_key": "err_target_mark", "layout": null}
			clean_part["mark"] = expected_mark
		elif p.has("mark"):
			return {"ok": false, "error_key": "err_target_mark", "layout": null}
		var fp_err: String = Footprint.check_part(clean_part, level, layout.parts)
		if fp_err != "":
			return {"ok": false, "error_key": fp_err, "layout": null}
		layout.parts.append(clean_part)

	layout.parts = layout.sorted_parts()
	return {"ok": true, "error_key": "", "layout": layout}
