extends SceneTree

const OUTPUT_DIR: String = "res://../docs/media/spring-feedback-2026-12-10"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var level: LevelData = LevelData.load_from_file("res://levels/special_delivery.json")
	var layout: LayoutData = LayoutData.empty_for_level(level)
	layout.parts = [
		{
			"id": "p1",
			"order": 1,
			"type": "spring_pad",
			"x": 540.0,
			"y": 430.0,
			"rot": 0.0,
			"flip": false
		},
		{
			"id": "p2",
			"order": 2,
			"type": "marble",
			"x": 540.0,
			"y": 322.0,
			"rot": 0.0,
			"flip": false
		}
	]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1200, 700)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(viewport)
	PhysicsServer2D.space_set_active(viewport.find_world_2d().space, true)
	var world := RunWorld.new()
	viewport.add_child(world)
	world.build(level, layout)
	await process_frame
	await process_frame
	var base: String = ProjectSettings.globalize_path(OUTPUT_DIR + "/bounce")
	viewport.get_texture().get_image().save_png(base + "-before.png")
	var marble: RigidBody2D = world.dynamic_bodies[0]
	marble.linear_velocity = Vector2(0.0, 694.8)
	var activation: Dictionary = {}
	for _i: int in range(120):
		await physics_frame
		if not world.spring_activation_log.is_empty():
			activation = world.spring_activation_log[0]
			break
	if activation.is_empty():
		push_error("Controlled spring front-face impact did not activate")
		quit(1)
		return
	await physics_frame
	var measured: Vector2 = marble.linear_velocity
	var face_center: Vector2 = (
		Vector2(540.0, 430.0) + Vector2.UP * (PartDefs.SPRING_PAD_HEIGHT * 0.5)
	)
	for _i: int in range(2):
		await physics_frame
	var post_position: Vector2 = marble.position
	var contact_gap: float = (activation["point"] - face_center).dot(Vector2.UP) - _radius(marble)
	var post_gap: float = (post_position - face_center).dot(Vector2.UP) - _radius(marble)
	paused = true
	await process_frame
	await process_frame
	viewport.get_texture().get_image().save_png(base + "-after.png")
	var metadata := FileAccess.open(base + ".txt", FileAccess.WRITE)
	var metadata_text: String = (
		(
			"tick=%d\nincoming=%s\nexpected_after_impulse=%s\n"
			+ "measured_next_physics_tick=%s\ncontact_point=%s\ncontact_gap=%s\n"
			+ "post_position_after_3_ticks=%s\npost_contact_gap_after_3_ticks=%s\n"
		)
		% [
			int(activation["tick"]),
			str(activation["incoming"]),
			str(activation["expected_outgoing"]),
			str(measured),
			str(activation["point"]),
			str(contact_gap),
			str(post_position),
			str(post_gap)
		]
	)
	metadata.store_string(metadata_text)
	metadata.close()
	print(FileAccess.get_file_as_string(base + ".txt"))
	quit(0)


func _radius(body: RigidBody2D) -> float:
	return float(PartDefs.get_def(str(body.get_meta("part_type")))["radius"])
