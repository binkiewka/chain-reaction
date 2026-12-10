extends SceneTree

const BASE := "res://levels/special_delivery.json"
const RunWorldScript := preload("res://sim/run_world.gd")
const GoalMonitorScript := preload("res://sim/goal_monitor.gd")
const LayoutScript := preload("res://core/layout.gd")
const LevelScript := preload("res://core/level.gd")

var _level: LevelData


func _initialize() -> void:
	call_deferred("_probe")


func _probe() -> void:
	var raw := FileAccess.get_file_as_string(BASE)
	var base: Dictionary = JSON.parse_string(raw)
	_level = LevelScript.from_dict(base)
	var cases: Array[Dictionary] = [
		{
			"name": "single spring cradle-edge",
			"target": Vector2(350, 205),
			"spring": Vector2(410, 430),
			"rot": 15.0
		},
		{
			"name": "single spring lower-edge",
			"target": Vector2(350, 400),
			"spring": Vector2(430, 520),
			"rot": -15.0
		},
		{
			"name": "single spring high-launch",
			"target": Vector2(350, 190),
			"spring": Vector2(350, 420),
			"rot": 45.0
		},
		{
			"name": "one long ramp + spring",
			"target": Vector2(350, 250),
			"ramp": Vector2(560, 430),
			"rrot": 0.0,
			"spring": Vector2(790, 490),
			"rot": 15.0
		},
		{
			"name": "one rising ramp + spring",
			"target": Vector2(350, 220),
			"ramp": Vector2(530, 400),
			"rrot": -15.0,
			"spring": Vector2(780, 490),
			"rot": 15.0
		},
		{
			"name": "one feeder + right spring",
			"target": Vector2(350, 250),
			"ramp": Vector2(440, 350),
			"rrot": 15.0,
			"spring": Vector2(780, 490),
			"rot": 15.0
		},
		{
			"name": "one ramp high guard bypass",
			"target": Vector2(350, 190),
			"ramp": Vector2(580, 380),
			"rrot": -15.0,
			"spring": Vector2(810, 430),
			"rot": 45.0
		},
	]
	for spec in cases:
		var parts: Array[Dictionary] = []
		parts.append(_part("p1", 1, "target_marble", spec.target.x, spec.target.y, 0.0, true))
		if spec.has("ramp"):
			parts.append(_part("p2", 2, "ramp", spec.ramp.x, spec.ramp.y, spec.rrot))
		var spring_id := "p%d" % (parts.size() + 1)
		parts.append(
			_part(spring_id, parts.size() + 1, "spring_pad", spec.spring.x, spec.spring.y, spec.rot)
		)
		var data: Dictionary = {
			"schema_version": 1, "level_id": "special_delivery", "level_version": 3, "parts": parts
		}
		var valid: Dictionary = LayoutScript.validate(data, _level)
		if not valid.ok:
			print("PROBE %s REJECT %s" % [spec.name, valid.error_key])
			continue
		var result := await _simulate(valid.layout, str(spec.name))
		print("PROBE %s %s" % [spec.name, JSON.stringify(result)])
	quit()


func _part(
	pid: String,
	order: int,
	ptype: String,
	x: float,
	y: float,
	rotation: float,
	marked: bool = false
) -> Dictionary:
	var p: Dictionary = {
		"id": pid, "order": order, "type": ptype, "x": x, "y": y, "rot": rotation, "flip": false
	}
	if marked:
		p["mark"] = "delivery_target"
	return p


func _simulate(layout: LayoutData, _label: String) -> Dictionary:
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
	var body_pos := Vector2.ZERO
	if world.dynamic_bodies.size() > 0:
		body_pos = world.dynamic_bodies[0].position
	result["body_pos"] = body_pos
	result["spring_hits"] = world.spring_activation_log.size()
	world.queue_free()
	await physics_frame
	await physics_frame
	return result
