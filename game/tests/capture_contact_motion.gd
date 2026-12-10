extends SceneTree

const OUT_DIR: String = "res://../docs/media/contact-shadow-motion"
var _world: RunWorld
var _viewport: SubViewport
var _level: LevelData
var _layout: LayoutData
var _captured: Dictionary = {}
var _physics_steps: int = 0


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_level = LevelData.load_from_file("res://levels/doorbell.json")
	var raw: String = FileAccess.get_file_as_string(
		"res://levels/fixtures/doorbell_solution_a.json"
	)
	var validated: Dictionary = LayoutData.validate(raw, _level)
	if _level == null or not bool(validated.get("ok", false)):
		push_error("Failed to load Doorbell motion fixture")
		quit(1)
		return
	_layout = validated["layout"]
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1200, 700)
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_viewport)
	PhysicsServer2D.space_set_active(_viewport.find_world_2d().space, true)
	_world = RunWorld.new()
	_viewport.add_child(_world)
	_world.build(_level, _layout)

	for _i: int in range(2400):
		await physics_frame
		_physics_steps += 1
		await _capture_contact_states()
		if _captured.size() == 3:
			break
	for key: String in ["ramp", "seesaw", "airborne"]:
		if not _captured.has(key):
			push_error("Motion evidence state not observed: %s" % key)
			quit(1)
			return
	print("Contact motion captures saved; each file has adjacent tick/support metadata.")
	quit(0)


func _capture_contact_states() -> void:
	var marble: RigidBody2D = _body_named("p2")
	var spool: RigidBody2D = _body_named("p4")
	if marble != null and not _captured.has("ramp"):
		var m_support: Dictionary = _world._nearest_support(
			marble.position, _world._body_radius(marble), marble
		)
		if (
			str(m_support.get("kind", "")) == "ramp"
			and float(m_support["distance"]) < 3.0
			and marble.linear_velocity.length() > 55.0
		):
			await _save_state("ramp", marble, m_support)
			return
	if spool != null and not _captured.has("seesaw") and _physics_steps >= 20:
		var s_support: Dictionary = _world._nearest_support(
			spool.position, _world._body_radius(spool), spool
		)
		var plank: RigidBody2D = _body_named("p3_plank")
		var plank_is_moving: bool = false
		if plank != null:
			var initial_angle: float = PartDefs.seesaw_initial_angle_rad(false)
			plank_is_moving = (
				absf(plank.angular_velocity) > 0.08
				or absf(wrapf(plank.rotation - initial_angle, -PI, PI)) > 0.04
			)
		if (
			str(s_support.get("kind", "")) == "seesaw"
			and float(s_support["distance"]) < 3.0
			and plank_is_moving
		):
			await _save_state("seesaw", spool, s_support)
			return
	if marble != null and not _captured.has("airborne"):
		var a_support: Dictionary = _world._nearest_support(
			marble.position, _world._body_radius(marble), marble
		)
		if a_support.is_empty() and marble.linear_velocity.length() > 15.0:
			await _save_state("airborne", marble, {})


func _save_state(name: String, body: RigidBody2D, support: Dictionary) -> void:
	var snapshot: Dictionary = {
		"physics_steps": _physics_steps,
		"body": body.name,
		"position": body.position,
		"velocity": body.linear_velocity,
		"support": support.duplicate(true),
	}
	var plank: RigidBody2D = _body_named("p3_plank")
	if plank != null:
		snapshot["plank_angle"] = plank.rotation
		snapshot["plank_angular_velocity"] = plank.angular_velocity
	paused = true
	for _frame: int in range(2):
		await process_frame
	var base: String = ProjectSettings.globalize_path(OUT_DIR + "/" + name)
	_viewport.get_texture().get_image().save_png(base + ".png")
	var frozen_support: Dictionary = snapshot["support"]
	var info: String = (
		(
			"physics_steps=%d body=%s pos=%s velocity=%s support=%s "
			+ "point=%s normal=%s gap=%s plank_angle=%s plank_angular_velocity=%s\n"
		)
		% [
			int(snapshot["physics_steps"]),
			str(snapshot["body"]),
			str(snapshot["position"]),
			str(snapshot["velocity"]),
			str(frozen_support.get("kind", "none")),
			str(frozen_support.get("point", Vector2.ZERO)),
			str(frozen_support.get("normal", Vector2.ZERO)),
			str(frozen_support.get("distance", -1.0)),
			str(snapshot.get("plank_angle", NAN)),
			str(snapshot.get("plank_angular_velocity", NAN))
		]
	)
	var file := FileAccess.open(base + ".txt", FileAccess.WRITE)
	file.store_string(info)
	file.close()
	_captured[name] = true
	print(info.strip_edges())
	paused = false


func _body_named(body_name: String) -> RigidBody2D:
	for body: RigidBody2D in _world.dynamic_bodies:
		if body.name == body_name:
			return body
	return null
