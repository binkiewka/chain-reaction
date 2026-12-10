class_name LevelData
extends RefCounted

var level_id: String = ""
var level_version: int = 1
var title_key: String = ""
var task_key: String = ""
var board_size: Vector2 = Vector2(1200.0, 700.0)
var build_rect: Rect2 = Rect2(10.0, 40.0, 1180.0, 640.0)
var target_start_rect: Rect2 = Rect2()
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
	var level: LevelData = from_dict(parsed)
	if not level.goal_configuration_valid():
		return null
	return level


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
	var target_start: Array = board.get("target_start_rect", [])
	if target_start.size() == 4:
		lvl.target_start_rect = Rect2(
			float(target_start[0]),
			float(target_start[1]),
			float(target_start[2]),
			float(target_start[3])
		)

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


# gdlint: disable=max-returns
func goal_configuration_valid() -> bool:
	var goal_type: String = str(goal.get("type", ""))
	if goal_type == "button_press":
		return true
	if goal_type == "free_build":
		if level_id != "free_build" or time_cap_ticks != 0 or fixtures.size() != 4:
			return false
		if int(inventory.get("target_marble", 0)) != 0:
			return false
		var expected_parts: Array[String] = [
			"marble", "steel_ball", "ramp", "seesaw", "spool", "spring_pad", "domino", "motor_belt"
		]
		for part_type: String in expected_parts:
			if int(inventory.get(part_type, 0)) <= 0:
				return false
		for fix: Dictionary in fixtures:
			if not ["rail", "floor", "wall"].has(str(fix.get("type", ""))):
				return false
		return true
	if goal_type == "switch_without_spill":
		var switch_rect := Rect2(
			float(goal.get("switch_x", -1.0)),
			float(goal.get("switch_y", -1.0)),
			float(goal.get("switch_w", 0.0)),
			float(goal.get("switch_h", 0.0))
		)
		var spill_sensor := Rect2(
			float(goal.get("spill_x", -1.0)),
			float(goal.get("spill_y", -1.0)),
			float(goal.get("spill_w", 0.0)),
			float(goal.get("spill_h", 0.0))
		)
		var finite_values: Array[float] = [
			switch_rect.position.x,
			switch_rect.position.y,
			switch_rect.size.x,
			switch_rect.size.y,
			spill_sensor.position.x,
			spill_sensor.position.y,
			spill_sensor.size.x,
			spill_sensor.size.y
		]
		for value: float in finite_values:
			if is_nan(value) or is_inf(value):
				return false
		var has_end_switch: bool = false
		var has_spill_tray: bool = false
		var chain_guards: Dictionary = {
			"switch_roof": Rect2(640.0, 565.0, 120.0, 10.0),
			"switch_right_wall": Rect2(750.0, 565.0, 10.0, 105.0),
		}
		var seen_guards: Dictionary = {}
		var has_switch_keep_clear: bool = false
		for fix: Dictionary in fixtures:
			var fixture_type: String = str(fix.get("type", ""))
			has_end_switch = has_end_switch or fixture_type == "end_switch"
			has_spill_tray = has_spill_tray or fixture_type == "spill_tray"
			var fixture_id: String = str(fix.get("id", ""))
			if fixture_type == "chain_guard":
				if not chain_guards.has(fixture_id) or seen_guards.has(fixture_id):
					return false
				var guard_rect: Rect2 = get_fixture_rect(fix)
				if (
					guard_rect != chain_guards[fixture_id]
					or not Rect2(Vector2.ZERO, board_size).encloses(guard_rect)
				):
					return false
				seen_guards[fixture_id] = true
			if fixture_type == "no_build" and fixture_id == "switch_keep_clear":
				has_switch_keep_clear = get_fixture_rect(fix) == Rect2(630.0, 555.0, 130.0, 115.0)
		return (
			has_end_switch
			and has_spill_tray
			and seen_guards.size() == chain_guards.size()
			and has_switch_keep_clear
			and switch_rect.size.x > 0.0
			and switch_rect.size.y > 0.0
			and spill_sensor.size.x > 0.0
			and spill_sensor.size.y > 0.0
			and Rect2(Vector2.ZERO, board_size).encloses(switch_rect)
			and Rect2(Vector2.ZERO, board_size).encloses(spill_sensor)
			and time_cap_ticks > 0
			and time_cap_ticks <= 100000
		)
	if goal_type != "receiver_dwell":
		return false
	var mark: String = str(goal.get("target_mark", ""))
	if level_id == "special_delivery":
		var board_rect := Rect2(Vector2.ZERO, board_size)
		if (
			target_start_rect.size.x <= 0.0
			or target_start_rect.size.y <= 0.0
			or not board_rect.encloses(target_start_rect)
		):
			return false
		var delivery_guard_count: int = 0
		for fixture: Dictionary in fixtures:
			if str(fixture.get("type", "")) == "delivery_guard":
				var guard_rect: Rect2 = get_fixture_rect(fixture)
				if (
					guard_rect.size.x <= 0.0
					or guard_rect.size.y <= 0.0
					or not board_rect.encloses(guard_rect)
				):
					return false
				delivery_guard_count += 1
		if delivery_guard_count != 1:
			return false
	var sensor := Rect2(
		float(goal.get("sensor_x", -1.0)),
		float(goal.get("sensor_y", -1.0)),
		float(goal.get("sensor_w", 0.0)),
		float(goal.get("sensor_h", 0.0))
	)
	var speed: float = float(goal.get("max_speed", -1.0))
	var dwell: int = int(goal.get("dwell_ticks", 0))
	return (
		not mark.is_empty()
		and sensor.size.x > 0.0
		and sensor.size.y > 0.0
		and Rect2(Vector2.ZERO, board_size).encloses(sensor)
		and not is_nan(speed)
		and not is_inf(speed)
		and speed > 0.0
		and speed <= 500.0
		and dwell >= 2
		and dwell <= time_cap_ticks
	)
