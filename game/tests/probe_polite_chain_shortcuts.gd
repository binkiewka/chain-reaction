extends SceneTree

const RunWorldScript := preload("res://sim/run_world.gd")
const GoalMonitorScript := preload("res://sim/goal_monitor.gd")
const LayoutScript := preload("res://core/layout.gd")
const LevelScript := preload("res://core/level.gd")

var _level: LevelData
var _base_parts: Array[Dictionary]


func _initialize() -> void:
	call_deferred("_probe")


func _probe() -> void:
	_level = LevelScript.load_from_file("res://levels/polite_chain.json")
	var solution: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://levels/fixtures/polite_chain_solution_a.json")
	)
	for item: Variant in solution.parts:
		_base_parts.append((item as Dictionary).duplicate(true))
	for ptype: String in ["marble", "steel_ball"]:
		await _run_case("%s direct switch seat" % ptype, [_part("p1", 1, ptype, 680, 570)])
		await _run_case("%s overhead drop" % ptype, [_part("p1", 1, ptype, 680, 520)])
	await _run_case(
		"short domino attempt",
		[
			_part("p1", 1, "marble", 580, 570),
			_part("p2", 2, "domino", 610, 630),
			_part("p3", 3, "domino", 640, 630)
		]
	)
	# Bounded probes of the exposed lower-left entrance: accepted layouts run through physics.
	await _run_case("single domino just left of hatch", [_part_rot("p1", 1, "domino", 614, 630, 0)])
	await _run_case(
		"single angled domino left of hatch", [_part_rot("p1", 1, "domino", 614, 630, 18)]
	)
	await _run_case(
		"marble plus one ramp to switch opening",
		[_part("p1", 1, "marble", 475, 560), _part_rot("p2", 2, "ramp", 566, 630, -12)]
	)
	await _run_case(
		"marble knocks one nearby domino",
		[_part("p1", 1, "marble", 470, 570), _part_rot("p2", 2, "domino", 570, 630, 0)]
	)
	await _run_case(
		"marble knocks two nearby dominoes",
		[
			_part("p1", 1, "marble", 470, 570),
			_part_rot("p2", 2, "domino", 560, 630, 0),
			_part_rot("p3", 3, "domino", 590, 630, 0)
		]
	)
	await _run_case(
		"marble spring impulse at entrance",
		[_part("p1", 1, "marble", 500, 570), _part_rot("p2", 2, "spring_pad", 585, 620, 0)]
	)
	for removed_id: String in ["p1", "p2", "p3", "p6"]:
		var parts: Array[Dictionary] = []
		for p: Dictionary in _base_parts:
			if str(p.id) != removed_id:
				parts.append(p.duplicate(true))
		await _run_case("reference without %s" % removed_id, parts)
	quit()


func _part(pid: String, order: int, ptype: String, x: float, y: float) -> Dictionary:
	return {"id": pid, "order": order, "type": ptype, "x": x, "y": y, "rot": 0.0, "flip": false}


func _part_rot(
	pid: String, order: int, ptype: String, x: float, y: float, rotation: float
) -> Dictionary:
	return {
		"id": pid, "order": order, "type": ptype, "x": x, "y": y, "rot": rotation, "flip": false
	}


func _run_case(label: String, parts: Array[Dictionary]) -> void:
	var data: Dictionary = {
		"schema_version": 1,
		"level_id": "polite_chain",
		"level_version": _level.level_version,
		"parts": parts
	}
	var valid: Dictionary = LayoutScript.validate(data, _level)
	if not valid.ok:
		print("PROBE %s REJECT %s" % [label, valid.error_key])
		return
	var result: Dictionary = await _simulate(valid.layout)
	print("PROBE %s %s" % [label, JSON.stringify(result)])


func _simulate(layout: LayoutData) -> Dictionary:
	await process_frame
	var world := RunWorldScript.new()
	root.add_child(world)
	world.build(_level, layout)
	var monitor := GoalMonitorScript.new()
	monitor.setup(_level, world.bell_button, world)
	world.add_child(monitor)
	var result := {"success": false, "tick": 0}
	monitor.goal_succeeded.connect(
		func(t: int):
			result.success = true
			result.tick = t
	)
	monitor.timed_out.connect(
		func(t: int):
			result.success = false
			result.tick = t
	)
	var guard := 0
	while not monitor.finished and guard < 2000:
		await physics_frame
		guard += 1
	result["switch_state"] = world.chain_goal_state()
	world.queue_free()
	await physics_frame
	await physics_frame
	return result
