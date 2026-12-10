# gdlint: disable=max-file-lines
extends SceneTree

var _failures: Array[String] = []
var _level: LevelData = null


func _initialize() -> void:
	call_deferred("_run_all")


func _pass_test(test_name: String, detail: String = "") -> void:
	if detail.is_empty():
		print("PASS %s" % test_name)
	else:
		print("PASS %s (%s)" % [test_name, detail])


func _fail_test(test_name: String, detail: String) -> void:
	print("FAIL %s: %s" % [test_name, detail])
	_failures.append(test_name)


func _save_store_script() -> GDScript:
	return load("res://autoload/save_store.gd") as GDScript


func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


func _load_fixture_dict(path: String) -> Dictionary:
	var raw: String = _read_text(path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed
	return {}


func _run_simulation(layout: LayoutData, p_level: LevelData = null) -> Dictionary:
	await process_frame
	var run_level: LevelData = _level if p_level == null else p_level
	var world := RunWorld.new()
	root.add_child(world)
	world.build(run_level, layout)

	var monitor := GoalMonitor.new()
	monitor.setup(run_level, world.bell_button, world)
	world.add_child(monitor)

	var result: Dictionary = {"success": false, "tick": -1}
	monitor.goal_succeeded.connect(
		func(tick: int) -> void:
			result["success"] = true
			result["tick"] = tick
	)
	monitor.timed_out.connect(
		func(tick: int) -> void:
			result["success"] = false
			result["tick"] = tick
	)

	var guard: int = 0
	var route_samples: Dictionary = {}
	while not monitor.finished and guard < 4000:
		await physics_frame
		guard += 1
		if run_level.level_id == "special_delivery" and guard in [120, 141, 150, 180]:
			for sample_body: RigidBody2D in world.dynamic_bodies:
				if sample_body.name == "p2":
					route_samples[str(guard)] = sample_body.position

	var final_hash: String = world.compute_state_hash()
	var chain_state: Dictionary = world.chain_goal_state()
	var body_states: Array[Dictionary] = []
	for body: RigidBody2D in world.dynamic_bodies:
		body_states.append(
			{
				"name": body.name,
				"position": body.position,
				"velocity": body.linear_velocity,
				"rotation": body.rotation,
				"angular": body.angular_velocity
			}
		)
	var spring_log: Array[Dictionary] = world.spring_activation_log.duplicate(true)
	var belt_log: Array[Dictionary] = world.motor_belt_activation_log.duplicate(true)
	world.queue_free()
	await physics_frame
	await physics_frame
	result["hash"] = final_hash
	result["spring_activations"] = spring_log
	result["belt_activations"] = belt_log
	result["chain_state"] = chain_state
	result["body_states"] = body_states
	result["route_samples"] = route_samples
	return result


func _run_all() -> void:
	_level = LevelData.load_from_file("res://levels/doorbell.json")
	if _level == null:
		_fail_test("load_level", "Could not load res://levels/doorbell.json")
		quit(1)
		return

	_test_validation()
	_test_debug_overlay_default()
	_test_contact_shadow_support()
	_test_chain_shape_contact()
	var baseline_a: Dictionary = await _run_fixture_by_path(
		"res://levels/fixtures/doorbell_solution_a.json"
	)
	await _test_fixtures()
	await _test_empty_layout()
	var det_a: Dictionary = await _test_determinism()
	await _test_cross_run_consistency(baseline_a, det_a)
	_test_save_store()
	await _test_special_delivery()
	await _test_polite_chain()
	await _test_free_build()

	if _failures.is_empty():
		print("ALL TESTS PASSED")
		quit(0)
	else:
		print("FAILED TESTS: %d" % _failures.size())
		quit(1)


func _test_debug_overlay_default() -> void:
	var hud_source: String = _read_text("res://ui/hud.gd")
	var main_source: String = _read_text("res://ui/main.gd")
	if (
		hud_source.contains("debug_panel.visible = false")
		and not hud_source.contains("debug_panel.visible = level.level_id !=")
		and main_source.contains('_bind_key("ui_debug", KEY_F3)')
	):
		_pass_test("debug_overlay_defaults_hidden_f3_opt_in")
	else:
		_fail_test("debug_overlay_defaults_hidden_f3_opt_in", "default or F3 opt-in regressed")


func _test_chain_shape_contact() -> void:
	var area := Rect2(0.0, 0.0, 20.0, 20.0)
	var circle_body := RigidBody2D.new()
	circle_body.position = Vector2(14.0, 14.0)
	var circle_collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	circle_collision.shape = circle
	circle_body.add_child(circle_collision)
	if not RunWorld.body_shape_overlaps_rect(circle_body, area):
		_fail_test("chain_circle_corner_rejects_aabb_false_positive", "circle corner overlapped")
	else:
		_pass_test("chain_circle_corner_rejects_aabb_false_positive")
	circle_body.position = Vector2(14.0, 10.0)
	if RunWorld.body_shape_overlaps_rect(circle_body, area):
		_pass_test("chain_circle_true_contact")
	else:
		_fail_test("chain_circle_true_contact", "circle edge contact was missed")
	circle_body.free()

	var rect_body := RigidBody2D.new()
	rect_body.position = Vector2(-1.0, -2.5)
	rect_body.rotation = deg_to_rad(-89.0)
	var rect_collision := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(20.0, 2.0)
	rect_collision.shape = rect_shape
	rect_body.add_child(rect_collision)
	if RunWorld.body_shape_overlaps_rect(rect_body, area):
		_fail_test(
			"chain_rotated_rect_corner_rejects_aabb_false_positive", "rotated corner overlapped"
		)
	else:
		_pass_test("chain_rotated_rect_corner_rejects_aabb_false_positive")
	rect_body.position = Vector2(10.0, 15.0)
	if RunWorld.body_shape_overlaps_rect(rect_body, area):
		_pass_test("chain_rotated_rect_true_contact")
	else:
		_fail_test("chain_rotated_rect_true_contact", "SAT contact was missed")
	rect_body.free()


func _test_contact_shadow_support() -> void:
	var r: float = 10.0
	var a := Vector2(100.0, 120.0)
	var b := Vector2(200.0, 70.0)
	var tangent: Vector2 = (b - a).normalized()
	var normal := Vector2(tangent.y, -tangent.x)
	if normal.y > 0.0:
		normal = -normal
	var mid: Vector2 = (a + b) * 0.5
	var ramp := RunWorld._segment_support(mid + normal * (r + 2.0), r, a, b, Vector2.ZERO, "ramp")
	if (
		not ramp.is_empty()
		and str(ramp["kind"]) == "ramp"
		and is_equal_approx(float(ramp["distance"]), 2.0)
	):
		_pass_test("contact_shadow_slope_normal")
	else:
		_fail_test("contact_shadow_slope_normal", str(ramp))

	var gap := RunWorld._segment_support(Vector2(280.0, 120.0), r, a, b, Vector2.ZERO, "ramp")
	if gap.is_empty():
		_pass_test("contact_shadow_rejects_beyond_endpoint")
	else:
		_fail_test("contact_shadow_rejects_beyond_endpoint", str(gap))

	var slop := RunWorld._segment_support(
		Vector2(150.0, 91.0), r, Vector2(100, 100), Vector2(200, 100), Vector2.UP, "seesaw"
	)
	if not slop.is_empty() and float(slop["distance"]) == 0.0:
		_pass_test("contact_shadow_accepts_physics_slop")
	else:
		_fail_test("contact_shadow_accepts_physics_slop", str(slop))

	var endpoint_underside := RunWorld._segment_support(
		Vector2(95.0, 110.0), r, Vector2(100, 100), Vector2(200, 100), Vector2.UP, "seesaw"
	)
	if endpoint_underside.is_empty():
		_pass_test("contact_shadow_rejects_endpoint_underside")
	else:
		_fail_test("contact_shadow_rejects_endpoint_underside", str(endpoint_underside))

	var underside := RunWorld._segment_support(
		Vector2(150.0, 100.0), r, Vector2(100, 100), Vector2(200, 100), Vector2.UP, "seesaw"
	)
	if underside.is_empty():
		_pass_test("contact_shadow_rejects_underside")
	else:
		_fail_test("contact_shadow_rejects_underside", str(underside))

	var world := RunWorld.new()
	root.add_child(world)
	var plank := RigidBody2D.new()
	plank.name = "test_plank"
	plank.position = Vector2(400.0, 300.0)
	plank.rotation = -0.35
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(120.0, 10.0)
	shape.shape = rect
	plank.add_child(shape)
	world.add_child(plank)
	world.dynamic_bodies.append(plank)
	var xf: Transform2D = plank.transform * shape.transform
	var contact: Vector2 = xf * Vector2(0.0, -5.0)
	var plank_normal: Vector2 = xf.basis_xform(Vector2.UP).normalized()
	var moving := world._nearest_support(contact + plank_normal * (r + 1.0), r)
	if not moving.is_empty() and str(moving["kind"]) == "seesaw":
		_pass_test("contact_shadow_moving_seesaw_surface")
	else:
		_fail_test("contact_shadow_moving_seesaw_surface", str(moving))
	world.queue_free()


func _test_validation() -> void:
	var valid_files: Array[String] = [
		"res://levels/fixtures/doorbell_solution_a.json",
		"res://levels/fixtures/doorbell_solution_b.json",
		"res://levels/fixtures/doorbell_nearmiss_a.json",
		"res://levels/fixtures/doorbell_nearmiss_b.json",
	]
	for vf: String in valid_files:
		var raw: String = _read_text(vf)
		var res: Dictionary = LayoutData.validate(raw, _level)
		var tname: String = "validate_%s" % vf.get_file().get_basename()
		if res["ok"]:
			_pass_test(tname)
		else:
			_fail_test(tname, "expected ok, got %s" % res["error_key"])

	var dir: DirAccess = DirAccess.open("res://levels/fixtures")
	if dir == null:
		_fail_test("invalid_fixtures_dir", "Cannot open fixtures directory")
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	var invalid_count: int = 0
	while fname != "":
		if fname.begins_with("invalid_") and fname.ends_with(".json"):
			invalid_count += 1
			var full_path: String = "res://levels/fixtures/" + fname
			var raw_inv: String = _read_text(full_path)
			var res_inv: Dictionary = LayoutData.validate(raw_inv, _level)
			var tname: String = "reject_%s" % fname.get_basename()
			if not res_inv["ok"] and not str(res_inv["error_key"]).is_empty():
				_pass_test(tname, str(res_inv["error_key"]))
			else:
				_fail_test(tname, "expected rejection, got ok=true")
		fname = dir.get_next()
	dir.list_dir_end()
	if invalid_count < 8:
		_fail_test(
			"invalid_fixture_count", "expected >= 8 invalid fixtures, got %d" % invalid_count
		)

	# In-memory NaN / Inf checks
	for bad_val: float in [NAN, INF, -INF]:
		var bad_dict: Dictionary = {
			"schema_version": 1,
			"level_id": "doorbell",
			"level_version": 1,
			"parts":
			[
				{
					"id": "p1",
					"order": 1,
					"type": "marble",
					"x": bad_val,
					"y": 200.0,
					"rot": 0.0,
					"flip": false,
				}
			],
		}
		var res_nan: Dictionary = LayoutData.validate(bad_dict, _level)
		if not res_nan["ok"] and res_nan["error_key"] == "err_non_finite":
			_pass_test("reject_non_finite_%s" % str(bad_val))
		else:
			_fail_test("reject_non_finite", "got %s" % str(res_nan))


func _test_fixtures() -> void:
	var fixture_paths: Array[String] = [
		"res://levels/fixtures/doorbell_solution_a.json",
		"res://levels/fixtures/doorbell_solution_b.json",
		"res://levels/fixtures/doorbell_nearmiss_a.json",
		"res://levels/fixtures/doorbell_nearmiss_b.json",
	]
	for path: String in fixture_paths:
		var tname: String = "sim_%s" % path.get_file().get_basename()
		var dict: Dictionary = _load_fixture_dict(path)
		var vres: Dictionary = LayoutData.validate(dict, _level)
		if not vres["ok"]:
			_fail_test(tname, "invalid fixture: %s" % vres["error_key"])
			continue
		var expected_success: bool = bool(dict.get("expect", {}).get("success", false))
		var sim_res: Dictionary = await _run_simulation(vres["layout"])
		if sim_res["success"] == expected_success:
			_pass_test(tname, "tick=%d" % int(sim_res["tick"]))
		else:
			_fail_test(
				tname,
				(
					"expected success=%s, got success=%s tick=%d"
					% [str(expected_success), str(sim_res["success"]), int(sim_res["tick"])]
				)
			)


func _test_empty_layout() -> void:
	var empty := LayoutData.empty_for_level(_level)
	var sim_res: Dictionary = await _run_simulation(empty)
	if not sim_res["success"] and int(sim_res["tick"]) == _level.time_cap_ticks:
		_pass_test("empty_layout_timeout", "tick=%d" % int(sim_res["tick"]))
	else:
		_fail_test("empty_layout_timeout", "unexpected result %s" % str(sim_res))


func _run_fixture_by_path(path: String) -> Dictionary:
	var dict: Dictionary = _load_fixture_dict(path)
	var vres: Dictionary = LayoutData.validate(dict, _level)
	if not vres["ok"]:
		return {"success": false, "tick": -1, "hash": ""}
	return await _run_simulation(vres["layout"])


func _test_determinism() -> Dictionary:
	var targets: Array[String] = [
		"res://levels/fixtures/doorbell_solution_a.json",
		"res://levels/fixtures/doorbell_nearmiss_a.json",
	]
	var sol_a_summary: Dictionary = {}
	for path: String in targets:
		var tname: String = "determinism_20x_%s" % path.get_file().get_basename()
		var dict: Dictionary = _load_fixture_dict(path)
		var vres: Dictionary = LayoutData.validate(dict, _level)
		if not vres["ok"]:
			_fail_test(tname, "invalid fixture")
			continue
		var layout: LayoutData = vres["layout"]
		var first_tick: int = -999
		var first_hash: String = ""
		var first_succ: bool = false
		var mismatch: String = ""
		for i: int in range(20):
			var sim_res: Dictionary = await _run_simulation(layout)
			if i == 0:
				first_tick = int(sim_res["tick"])
				first_hash = str(sim_res["hash"])
				first_succ = bool(sim_res["success"])
			else:
				if (
					bool(sim_res["success"]) != first_succ
					or int(sim_res["tick"]) != first_tick
					or str(sim_res["hash"]) != first_hash
				):
					mismatch = (
						"run %d diverged: %s vs (%s, %d, %s)"
						% [i, str(sim_res), str(first_succ), first_tick, first_hash]
					)
					break
		if path.ends_with("doorbell_solution_a.json"):
			sol_a_summary = {"success": first_succ, "tick": first_tick, "hash": first_hash}
		if mismatch.is_empty():
			_pass_test(tname, "tick=%d hash=%s" % [first_tick, first_hash])
		else:
			_fail_test(tname, mismatch)
	return sol_a_summary


func _test_cross_run_consistency(baseline_a: Dictionary, det_a: Dictionary) -> void:
	var after_a: Dictionary = await _run_fixture_by_path(
		"res://levels/fixtures/doorbell_solution_a.json"
	)
	var ok_base: bool = (
		bool(baseline_a.get("success", false))
		and bool(after_a.get("success", false))
		and int(baseline_a["tick"]) == int(after_a["tick"])
		and str(baseline_a["hash"]) == str(after_a["hash"])
	)
	var ok_det: bool = (
		int(baseline_a["tick"]) == int(det_a.get("tick", -1))
		and str(baseline_a["hash"]) == str(det_a.get("hash", ""))
	)
	if ok_base and ok_det:
		_pass_test(
			"cross_run_consistency",
			"tick=%d hash=%s" % [int(baseline_a["tick"]), str(baseline_a["hash"])]
		)
	else:
		_fail_test(
			"cross_run_consistency",
			"base=%s det=%s after=%s" % [str(baseline_a), str(det_a), str(after_a)]
		)


func _test_save_store() -> void:
	var tmp_path: String = "/tmp/workbench_test_save_%d.json" % Time.get_ticks_usec()
	var store := Node.new()
	var script: GDScript = _save_store_script()
	store.set_script(script)
	root.add_child(store)
	store.set_save_path(tmp_path)

	var layout := LayoutData.empty_for_level(_level)
	var part_p1: Dictionary = {
		"id": "p1",
		"order": 1,
		"type": "marble",
		"x": 200.0,
		"y": 200.0,
		"rot": 0.0,
		"flip": false,
	}
	layout.parts.append(part_p1)
	var saved1: bool = store.save_draft("doorbell", layout.to_dict())
	var solved1: bool = store.record_solve("doorbell", 240)
	if not saved1 or not solved1:
		_fail_test("save_store_roundtrip", "save returned false")
		store.queue_free()
		return

	# Write a second time so .bak exists with the valid copy
	var solved2: bool = store.record_solve("doorbell", 210)
	if not solved2:
		_fail_test("save_store_bak", "second save returned false")
		store.queue_free()
		return

	# Reload and verify
	store.load_from_disk()
	var prog: Dictionary = store.get_progress("doorbell")
	var draft: Dictionary = store.get_draft("doorbell")
	if (
		bool(prog.get("solved", false))
		and int(prog.get("best_ticks", 0)) == 210
		and draft.get("parts", []).size() == 1
	):
		_pass_test("save_store_roundtrip")
	else:
		_fail_test("save_store_roundtrip", "unexpected reload %s %s" % [str(prog), str(draft)])

	# Corrupt main file: restore .bak & preserve corrupt copy without touching .bak
	var bak_before: String = _read_text(tmp_path + ".bak")
	var bad_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	bad_file.store_string("{corrupt json!!!")
	bad_file.close()

	var ok_load: bool = store.load_from_disk()
	var prog_after: Dictionary = store.get_progress("doorbell")
	var bak_after: String = _read_text(tmp_path + ".bak")
	var corrupt_exists: bool = FileAccess.file_exists(
		tmp_path.trim_suffix(".json") + ".corrupt.json"
	)
	if (
		not ok_load
		and store.last_warning_key == "err_save_corrupt"
		and bool(prog_after.get("solved", false))
		and bak_before == bak_after
		and corrupt_exists
	):
		_pass_test("save_store_corrupt_fallback")
	else:
		_fail_test(
			"save_store_corrupt_fallback",
			"ok=%s warn=%s corrupt=%s" % [str(ok_load), store.last_warning_key, str(corrupt_exists)]
		)

	# Cleanup temp files
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(tmp_path + suffix):
			DirAccess.remove_absolute(tmp_path + suffix)
	var cpath: String = tmp_path.trim_suffix(".json") + ".corrupt.json"
	if FileAccess.file_exists(cpath):
		DirAccess.remove_absolute(cpath)
	store.queue_free()


func _make_chain_part(pid: String, order: int, ptype: String, x: float, y: float) -> Dictionary:
	return {"id": pid, "order": order, "type": ptype, "x": x, "y": y, "rot": 0.0, "flip": false}


func _test_polite_chain() -> void:
	var chain: LevelData = LevelData.load_from_file("res://levels/polite_chain.json")
	if chain == null:
		_fail_test("polite_chain_level_config", "level failed to load")
		return
	_pass_test("polite_chain_level_config")
	if chain.level_version == 2 and chain.time_cap_ticks == 1800:
		_pass_test("polite_chain_guarded_course_revision")
	else:
		_fail_test(
			"polite_chain_guarded_course_revision",
			"version=%d cap=%d" % [chain.level_version, chain.time_cap_ticks]
		)
	var missing_guard_data: Dictionary = _load_fixture_dict("res://levels/polite_chain.json")
	missing_guard_data["fixtures"] = (missing_guard_data["fixtures"] as Array).filter(
		func(f: Dictionary) -> bool: return str(f.get("id", "")) != "switch_roof"
	)
	if not LevelData.from_dict(missing_guard_data).goal_configuration_valid():
		_pass_test("polite_chain_requires_visible_switch_guard")
	else:
		_fail_test("polite_chain_requires_visible_switch_guard", "roof removal accepted")
	if chain.time_cap_ticks == 1800:
		_pass_test("polite_chain_30_second_cap")
	else:
		_fail_test("polite_chain_30_second_cap", "cap=%d" % chain.time_cap_ticks)
	var chain_success_keys: Dictionary = LevelResultRouter.text_keys("polite_chain", true)
	var chain_spill_keys: Dictionary = LevelResultRouter.text_keys("polite_chain", false, "spill")
	var chain_timeout_keys: Dictionary = LevelResultRouter.text_keys(
		"polite_chain", false, "timeout"
	)
	if (
		str(chain_success_keys.title) == "result_chain_success_title"
		and str(chain_spill_keys.title) == "result_chain_failure_title"
		and str(chain_spill_keys.sub) == "result_chain_spill_sub"
		and str(chain_timeout_keys.title) == "result_chain_timeout_title"
		and str(chain_timeout_keys.sub) == "result_chain_timeout_sub"
	):
		_pass_test("polite_chain_result_copy_routes_by_outcome")
		var result_strings: Variant = JSON.parse_string(_read_text("res://data/strings_en.json"))
		var required_result_keys: Array[String] = [
			str(chain_success_keys.title),
			str(chain_success_keys.sub),
			str(chain_spill_keys.title),
			str(chain_spill_keys.sub),
			str(chain_timeout_keys.title),
			str(chain_timeout_keys.sub)
		]
		var all_result_copy_present: bool = result_strings is Dictionary
		for result_key: String in required_result_keys:
			all_result_copy_present = all_result_copy_present and result_strings.has(result_key)
		if all_result_copy_present:
			_pass_test("polite_chain_result_copy_keys_exist")
		else:
			_fail_test("polite_chain_result_copy_keys_exist", str(required_result_keys))
	else:
		_fail_test(
			"polite_chain_result_copy_routes_by_outcome",
			str([chain_success_keys, chain_spill_keys, chain_timeout_keys])
		)
	var bad: LevelData = LevelData.from_dict(_load_fixture_dict("res://levels/polite_chain.json"))
	bad.goal["spill_w"] = INF
	if not bad.goal_configuration_valid():
		_pass_test("polite_chain_rejects_nonfinite_goal")
	else:
		_fail_test("polite_chain_rejects_nonfinite_goal", "nonfinite spill accepted")
	if (
		PartDefs.PART_TYPES.size() == 9
		and PartDefs.can_rotate("domino")
		and PartDefs.can_flip("motor_belt")
	):
		_pass_test("polite_chain_part_contract")
	else:
		_fail_test("polite_chain_part_contract", str(PartDefs.PART_TYPES))
	var right := RunWorld.motor_belt_tangent(0.0, false)
	var reversed := RunWorld.motor_belt_tangent(0.0, true)
	if right.is_equal_approx(Vector2.RIGHT) and reversed.is_equal_approx(Vector2.LEFT):
		_pass_test("motor_belt_flip_reverses_direction")
	else:
		_fail_test("motor_belt_flip_reverses_direction", "%s / %s" % [str(right), str(reversed)])
	var face := Vector2(300.0, 400.0)
	if RunWorld.motor_belt_supports(
		Vector2(300, 378), Vector2(30, 0), face, Vector2.UP, Vector2.RIGHT, 88, 20
	):
		_pass_test("motor_belt_supported_body_eligible")
	else:
		_fail_test("motor_belt_supported_body_eligible", "supported body rejected")
	for invalid_case: Dictionary in [
		{"name": "airborne", "pos": Vector2(300, 350), "vel": Vector2(30, 0)},
		{"name": "off_end", "pos": Vector2(450, 378), "vel": Vector2(30, 0)},
		{"name": "nonfinite", "pos": Vector2(300, 378), "vel": Vector2(INF, 0)}
	]:
		if not RunWorld.motor_belt_supports(
			invalid_case.pos, invalid_case.vel, face, Vector2.UP, Vector2.RIGHT, 88, 20
		):
			_pass_test("motor_belt_rejects_%s" % invalid_case.name)
		else:
			_fail_test(
				"motor_belt_rejects_%s" % invalid_case.name, "unsupported candidate accelerated"
			)
	var goal_world := RunWorld.new()
	root.add_child(goal_world)
	goal_world.build(chain, LayoutData.empty_for_level(chain))
	var probe := RigidBody2D.new()
	var probe_shape := CollisionShape2D.new()
	var probe_circle := CircleShape2D.new()
	probe_circle.radius = PartDefs.MARBLE_RADIUS
	probe_shape.shape = probe_circle
	probe.add_child(probe_shape)
	probe.position = Vector2(float(chain.goal.switch_x) + 10.0, float(chain.goal.switch_y) + 10.0)
	goal_world.add_child(probe)
	goal_world.dynamic_bodies.append(probe)
	if not bool(goal_world.chain_goal_state().switch):
		_pass_test("polite_chain_parked_switch_occupant_ignored")
	else:
		_fail_test("polite_chain_parked_switch_occupant_ignored", "stationary body scored")
	probe.linear_velocity = Vector2(10.0, 0.0)
	if bool(goal_world.chain_goal_state().switch):
		_pass_test("polite_chain_switch_accepts_any_moving_body")
	else:
		_fail_test("polite_chain_switch_accepts_any_moving_body", "moving arbitrary body rejected")
	goal_world.queue_free()
	await physics_frame

	var draft_path: String = "/tmp/polite_chain_drafts_%d.json" % Time.get_ticks_usec()
	var draft_store := Node.new()
	draft_store.set_script(_save_store_script())
	root.add_child(draft_store)
	draft_store.set_save_path(draft_path)
	var empty_doorbell: Dictionary = {"schema_version": 1, "level_id": "doorbell", "parts": []}
	var chain_draft: Dictionary = {"schema_version": 1, "level_id": "polite_chain", "parts": []}
	var saved_separately: bool = (
		draft_store.save_draft("doorbell", empty_doorbell)
		and draft_store.save_draft("polite_chain", chain_draft)
	)
	draft_store.load_from_disk()
	if (
		saved_separately
		and str(draft_store.get_draft("polite_chain").get("level_id", "")) == "polite_chain"
		and str(draft_store.get_draft("doorbell").get("level_id", "")) == "doorbell"
	):
		_pass_test("polite_chain_per_level_draft_isolation")
	else:
		_fail_test("polite_chain_per_level_draft_isolation", "draft crossed levels")
	var legacy_path: String = "/tmp/polite_chain_legacy_%d.json" % Time.get_ticks_usec()
	var legacy_store := Node.new()
	legacy_store.set_script(_save_store_script())
	root.add_child(legacy_store)
	legacy_store.set_save_path(legacy_path)
	var old_direct: Dictionary = {
		"schema_version": 1,
		"level_id": "polite_chain",
		"level_version": 1,
		"parts": [_make_chain_part("p1", 1, "marble", 680.0, 570.0)]
	}
	var old_layout_rejected: bool = not LayoutData.validate(old_direct, chain).ok
	var legacy_archived: bool = (
		legacy_store.save_draft("polite_chain", old_direct)
		and legacy_store.preserve_draft_copy("polite_chain", "polite_chain_legacy_v1")
	)
	legacy_store.load_from_disk()
	var archived_chain: Dictionary = legacy_store.get_draft("polite_chain_legacy_v1")
	if old_layout_rejected and legacy_archived and int(archived_chain.get("level_version", 0)) == 1:
		_pass_test("polite_chain_v1_direct_drop_draft_archived")
	else:
		_fail_test("polite_chain_v1_direct_drop_draft_archived", str(archived_chain))
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(legacy_path + suffix):
			DirAccess.remove_absolute(legacy_path + suffix)
	legacy_store.queue_free()
	await physics_frame
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(draft_path + suffix):
			DirAccess.remove_absolute(draft_path + suffix)
	draft_store.queue_free()

	if (
		GoalMonitor.resolve_chain_goal(true, true) == "spill"
		and GoalMonitor.resolve_chain_goal(true, false) == "success"
	):
		_pass_test("polite_chain_spill_precedes_switch")
	else:
		_fail_test("polite_chain_spill_precedes_switch", "wrong goal priority")
	for part_type: String in ["marble", "steel_ball"]:
		var seated: Dictionary = LayoutData.validate(
			{
				"schema_version": 1,
				"level_id": "polite_chain",
				"level_version": chain.level_version,
				"parts": [_make_chain_part("p1", 1, part_type, 680.0, 570.0)]
			},
			chain
		)
		if not seated.ok and str(seated.error_key) == "err_no_build_zone":
			_pass_test("polite_chain_rejects_%s_switch_seating" % part_type)
		else:
			_fail_test("polite_chain_rejects_%s_switch_seating" % part_type, str(seated))
	var short_direct: Dictionary = LayoutData.validate(
		{
			"schema_version": 1,
			"level_id": "polite_chain",
			"level_version": chain.level_version,
			"parts":
			[
				_make_chain_part("p1", 1, "marble", 580.0, 570.0),
				_make_chain_part("p2", 2, "domino", 610.0, 630.0),
				_make_chain_part("p3", 3, "domino", 640.0, 630.0)
			]
		},
		chain
	)
	if not short_direct.ok and str(short_direct.error_key) == "err_no_build_zone":
		_pass_test("polite_chain_rejects_short_preseated_domino_run")
	else:
		_fail_test("polite_chain_rejects_short_preseated_domino_run", str(short_direct))
	for ptype: String in ["marble", "steel_ball"]:
		var above_roof: Dictionary = LayoutData.validate(
			{
				"schema_version": 1,
				"level_id": "polite_chain",
				"level_version": chain.level_version,
				"parts": [_make_chain_part("p1", 1, ptype, 680.0, 520.0)]
			},
			chain
		)
		if not above_roof.ok:
			_fail_test("polite_chain_%s_roof_drop_layout_valid" % ptype, str(above_roof))
			return
		var roof_drop: Dictionary = await _run_simulation(above_roof.layout, chain)
		if not bool(roof_drop.success) and int(roof_drop.tick) == chain.time_cap_ticks:
			_pass_test("polite_chain_%s_roof_drop_blocked" % ptype, "tick=%d" % int(roof_drop.tick))
		else:
			_fail_test("polite_chain_%s_roof_drop_blocked" % ptype, str(roof_drop))
	for fixture: String in [
		"polite_chain_solution_a.json",
		"polite_chain_solution_b.json",
		"polite_chain_nearmiss_a.json"
	]:
		var data: Dictionary = LayoutData.validate(
			_read_text("res://levels/fixtures/%s" % fixture), chain
		)
		if data.ok:
			_pass_test("%s_layout_validation" % fixture.trim_suffix(".json"))
		else:
			_fail_test("%s_layout_validation" % fixture.trim_suffix(".json"), str(data))
			return
	var solution_data: Dictionary = LayoutData.validate(
		_read_text("res://levels/fixtures/polite_chain_solution_a.json"), chain
	)
	var solution: Dictionary = await _run_simulation(solution_data.layout, chain)
	if bool(solution.success):
		var dominos_tipped := false
		for state: Dictionary in solution.body_states:
			if (
				str(state.name).begins_with("p4")
				or str(state.name).begins_with("p5")
				or str(state.name).begins_with("p6")
			):
				dominos_tipped = dominos_tipped or absf(float(state.rotation)) > 0.2
		if solution.belt_activations.is_empty() or not dominos_tipped:
			_fail_test("sim_polite_chain_uses_belt_and_dominoes", str(solution))
			return
		_pass_test(
			"sim_polite_chain_solution_a",
			(
				"tick=%d belt_ticks=%d tipped=%s"
				% [int(solution.tick), solution.belt_activations.size(), str(dominos_tipped)]
			)
		)
	else:
		_fail_test("sim_polite_chain_solution_a", str(solution))
		return
	var solution_fixture: Dictionary = _load_fixture_dict(
		"res://levels/fixtures/polite_chain_solution_a.json"
	)
	for removed_id: String in ["p1", "p2", "p3"]:
		var shortened_parts: Array[Dictionary] = []
		for part: Dictionary in solution_fixture.parts:
			if str(part.id) != removed_id:
				shortened_parts.append(part.duplicate(true))
		var shortened_data: Dictionary = LayoutData.validate(
			{
				"schema_version": 1,
				"level_id": "polite_chain",
				"level_version": chain.level_version,
				"parts": shortened_parts
			},
			chain
		)
		if not shortened_data.ok:
			_pass_test(
				"polite_chain_removing_%s_is_consequential" % removed_id,
				str(shortened_data.error_key)
			)
		else:
			var shortened_run: Dictionary = await _run_simulation(shortened_data.layout, chain)
			if not bool(shortened_run.success):
				_pass_test(
					"polite_chain_removing_%s_is_consequential" % removed_id,
					"tick=%d" % int(shortened_run.tick)
				)
			else:
				_fail_test(
					"polite_chain_removing_%s_is_consequential" % removed_id, str(shortened_run)
				)
	var baseline_hash: String = str(solution.hash)
	for i: int in range(19):
		var repeat: Dictionary = await _run_simulation(solution_data.layout, chain)
		if (
			not bool(repeat.success)
			or int(repeat.tick) != int(solution.tick)
			or str(repeat.hash) != baseline_hash
		):
			_fail_test("determinism_20x_polite_chain", "run %d: %s" % [i + 2, str(repeat)])
			return
	_pass_test(
		"determinism_20x_polite_chain", "tick=%d hash=%s" % [int(solution.tick), baseline_hash]
	)
	var shorter_data: Dictionary = LayoutData.validate(
		_read_text("res://levels/fixtures/polite_chain_solution_b.json"), chain
	)
	if not shorter_data.ok:
		_fail_test("sim_polite_chain_shorter_valid_route", str(shorter_data))
	else:
		var shorter_result: Dictionary = await _run_simulation(shorter_data.layout, chain)
		if bool(shorter_result.success) and int(shorter_result.tick) == 210:
			_pass_test(
				"sim_polite_chain_shorter_valid_route", "tick=210, two dominoes; no item-count rule"
			)
		else:
			_fail_test("sim_polite_chain_shorter_valid_route", str(shorter_result))
	var near_data: Dictionary = LayoutData.validate(
		_read_text("res://levels/fixtures/polite_chain_nearmiss_a.json"), chain
	)
	var near: Dictionary = await _run_simulation(near_data.layout, chain)
	if (
		not bool(near.success)
		and int(near.tick) < chain.time_cap_ticks
		and bool(near.chain_state.get("spill", false))
	):
		_pass_test("sim_polite_chain_spill_nearmiss", "tick=%d" % int(near.tick))
	else:
		_fail_test("sim_polite_chain_spill_nearmiss", str(near))
	var empty_chain: Dictionary = await _run_simulation(LayoutData.empty_for_level(chain), chain)
	if not bool(empty_chain.success) and int(empty_chain.tick) == 1800:
		_pass_test("sim_polite_chain_empty_layout_30s_timeout", "tick=%d" % int(empty_chain.tick))
	else:
		_fail_test("sim_polite_chain_empty_layout_30s_timeout", str(empty_chain))


func _test_free_build() -> void:
	var free_level: LevelData = LevelData.load_from_file("res://levels/free_build.json")
	if free_level == null:
		_fail_test("free_build_level_config", "level did not validate")
		return
	_pass_test("free_build_level_config")
	var starter_types: Array[String] = [
		"marble", "steel_ball", "ramp", "seesaw", "spool", "spring_pad", "domino", "motor_belt"
	]
	var inventory_ok: bool = int(free_level.inventory.get("target_marble", -1)) == 0
	for ptype: String in starter_types:
		inventory_ok = inventory_ok and int(free_level.inventory.get(ptype, 0)) > 0
	if inventory_ok:
		_pass_test("free_build_has_exact_eight_starters_no_target_alias")
	else:
		_fail_test("free_build_has_exact_eight_starters_no_target_alias", str(free_level.inventory))

	var parts: Array[Dictionary] = []
	for i: int in range(LayoutData.FREE_BUILD_MAX_PARTS):
		var col: int = i % 8
		var row: int = i / 8
		var ptype: String = "steel_ball" if i % 8 == 0 else "marble"
		parts.append(
			{
				"id": "p%d" % (i + 1),
				"order": i + 1,
				"type": ptype,
				"x": 40.0 + float(col) * 28.0,
				"y": 60.0 + float(row) * 28.0,
				"rot": 0.0,
				"flip": false
			}
		)
	var valid_data: Dictionary = LayoutData.validate(
		{"schema_version": 1, "level_id": "free_build", "level_version": 1, "parts": parts},
		free_level
	)
	if bool(valid_data.ok) and valid_data.layout.parts.size() == 64:
		_pass_test("free_build_accepts_64_mixed_parts")
	else:
		_fail_test("free_build_accepts_64_mixed_parts", str(valid_data))
	var too_many: Array[Dictionary] = parts.duplicate(true)
	too_many.append(
		{
			"id": "p65",
			"order": 65,
			"type": "marble",
			"x": 500.0,
			"y": 300.0,
			"rot": 0.0,
			"flip": false
		}
	)
	var overflow: Dictionary = LayoutData.validate(
		{"schema_version": 1, "level_id": "free_build", "level_version": 1, "parts": too_many},
		free_level
	)
	if not bool(overflow.ok) and str(overflow.error_key) == "err_free_build_cap":
		_pass_test("free_build_rejects_65_mixed_parts")
	else:
		_fail_test("free_build_rejects_65_mixed_parts", str(overflow))
	var target_alias: Dictionary = LayoutData.validate(
		{
			"schema_version": 1,
			"level_id": "free_build",
			"level_version": 1,
			"parts":
			[
				{
					"id": "p1",
					"order": 1,
					"type": "target_marble",
					"x": 100.0,
					"y": 100.0,
					"rot": 0.0,
					"flip": false
				}
			]
		},
		free_level
	)
	if not bool(target_alias.ok):
		_pass_test("free_build_rejects_marked_delivery_alias")
	else:
		_fail_test("free_build_rejects_marked_delivery_alias", "target marble was admitted")

	var showcase: Dictionary = LayoutData.validate(
		_read_text("res://levels/fixtures/free_build_showcase.json"), free_level
	)
	if bool(showcase.ok) and showcase.layout.parts.size() == 8:
		_pass_test("free_build_showcase_fixture_validates")
	else:
		_fail_test("free_build_showcase_fixture_validates", str(showcase))

	var original: LayoutData = (
		valid_data.layout if bool(valid_data.ok) else LayoutData.empty_for_level(free_level)
	)
	var exported: String = FreeBuildTransfer.export_layout(original)
	var imported: Dictionary = FreeBuildTransfer.validate_import(exported, free_level)
	if bool(imported.ok) and imported.layout.to_dict() == original.to_dict():
		_pass_test("free_build_json_roundtrip_preserves_ids_order_and_transforms")
	else:
		_fail_test("free_build_json_roundtrip_preserves_ids_order_and_transforms", str(imported))
	var malformed: Dictionary = FreeBuildTransfer.validate_import("{broken", free_level)
	var wrong_level: Dictionary = FreeBuildTransfer.validate_import(
		JSON.stringify(
			{"schema_version": 1, "level_id": "doorbell", "level_version": 1, "parts": []}
		),
		free_level
	)
	var oversized: Dictionary = FreeBuildTransfer.validate_import(
		"x".repeat(FreeBuildTransfer.MAX_JSON_BYTES + 1), free_level
	)
	if (
		not bool(malformed.ok)
		and not bool(wrong_level.ok)
		and not bool(oversized.ok)
		and str(oversized.error_key) == "err_import_too_large"
	):
		_pass_test("free_build_rejects_malformed_wrong_level_and_oversized_imports")
	else:
		_fail_test(
			"free_build_rejects_malformed_wrong_level_and_oversized_imports",
			str([malformed, wrong_level, oversized])
		)
	var fractional_schema: Dictionary = original.to_dict()
	fractional_schema["schema_version"] = 1.9
	var fractional_level: Dictionary = original.to_dict()
	fractional_level["level_version"] = 1.9
	var fractional_order: Dictionary = original.to_dict()
	var fractional_parts: Array = fractional_order.parts.duplicate(true)
	var fractional_part: Dictionary = fractional_parts[0].duplicate(true)
	fractional_part["order"] = 1.5
	fractional_parts[0] = fractional_part
	fractional_order["parts"] = fractional_parts
	var overflow_id: Dictionary = original.to_dict()
	var overflow_id_parts: Array = overflow_id.parts.duplicate(true)
	var overflow_id_part: Dictionary = overflow_id_parts[0].duplicate(true)
	overflow_id_part["id"] = "p1000000001"
	overflow_id_parts[0] = overflow_id_part
	overflow_id["parts"] = overflow_id_parts
	var overflow_order: Dictionary = original.to_dict()
	var overflow_order_parts: Array = overflow_order.parts.duplicate(true)
	var overflow_order_part: Dictionary = overflow_order_parts[0].duplicate(true)
	overflow_order_part["order"] = 1000000001
	overflow_order_parts[0] = overflow_order_part
	overflow_order["parts"] = overflow_order_parts
	var huge_order: Dictionary = original.to_dict()
	var huge_order_parts: Array = huge_order.parts.duplicate(true)
	var huge_order_part: Dictionary = huge_order_parts[0].duplicate(true)
	huge_order_part["order"] = 1.0e308
	huge_order_parts[0] = huge_order_part
	huge_order["parts"] = huge_order_parts
	var huge_schema: Dictionary = original.to_dict()
	huge_schema["schema_version"] = 1.0e308
	var edge_case_imports: Array[Dictionary] = [
		FreeBuildTransfer.validate_import(JSON.stringify(fractional_schema), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(fractional_level), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(fractional_order), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(overflow_id), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(overflow_order), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(huge_order), free_level),
		FreeBuildTransfer.validate_import(JSON.stringify(huge_schema), free_level),
	]
	var all_edge_cases_rejected: bool = true
	for edge_case: Dictionary in edge_case_imports:
		all_edge_cases_rejected = all_edge_cases_rejected and not bool(edge_case.ok)
	if all_edge_cases_rejected:
		_pass_test("free_build_rejects_fractional_versions_and_unsafe_ids_orders")
	else:
		_fail_test(
			"free_build_rejects_fractional_versions_and_unsafe_ids_orders", str(edge_case_imports)
		)

	var bad_config: Dictionary = original.to_dict()
	var bad_parts: Array = bad_config.parts.duplicate(true)
	var bad_part: Dictionary = bad_parts[0].duplicate(true)
	bad_part["unexpected_config"] = 7
	bad_parts[0] = bad_part
	bad_config["parts"] = bad_parts
	var invalid_config: Dictionary = FreeBuildTransfer.validate_import(
		JSON.stringify(bad_config), free_level
	)
	if not bool(invalid_config.ok):
		_pass_test("free_build_rejects_unknown_part_configuration")
	else:
		_fail_test("free_build_rejects_unknown_part_configuration", "unexpected key accepted")

	var tmp_path: String = "/tmp/free_build_transfer_%d.json" % Time.get_ticks_usec()
	var store := Node.new()
	store.set_script(_save_store_script())
	root.add_child(store)
	store.set_save_path(tmp_path)
	var old_layout: Dictionary = {
		"schema_version": 1, "level_id": "free_build", "level_version": 1, "parts": []
	}
	var new_layout: Dictionary = original.to_dict()
	var first_saved: bool = store.save_draft("free_build", old_layout)
	store.simulate_write_failure = true
	var failed_saved: bool = store.save_draft("free_build", new_layout)
	var still_old: bool = store.get_draft("free_build") == old_layout
	store.queue_free()
	if first_saved and not failed_saved and still_old:
		_pass_test("free_build_failed_save_preserves_last_valid_draft")
	else:
		_fail_test(
			"free_build_failed_save_preserves_last_valid_draft", "transaction did not roll back"
		)
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(tmp_path + suffix):
			DirAccess.remove_absolute(tmp_path + suffix)

	var cleared_layout: LayoutData = LayoutData.empty_for_level(free_level)
	var clear_roundtrip: Dictionary = FreeBuildTransfer.validate_import(
		FreeBuildTransfer.export_layout(cleared_layout), free_level
	)
	if bool(clear_roundtrip.ok) and clear_roundtrip.layout.parts.is_empty():
		_pass_test("free_build_clear_payload_is_valid_empty_layout")
	else:
		_fail_test("free_build_clear_payload_is_valid_empty_layout", str(clear_roundtrip))

	var empty_free: LayoutData = LayoutData.empty_for_level(free_level)
	var world := RunWorld.new()
	root.add_child(world)
	world.build(free_level, empty_free)
	var monitor := GoalMonitor.new()
	monitor.setup(free_level, null, world)
	world.add_child(monitor)
	for _i: int in range(1805):
		await physics_frame
	if not monitor.finished and monitor.tick_count >= 1800:
		_pass_test("free_build_run_exceeds_1800_ticks_without_goal")
	else:
		_fail_test(
			"free_build_run_exceeds_1800_ticks_without_goal",
			"tick=%d finished=%s" % [monitor.tick_count, str(monitor.finished)]
		)
	monitor.setup(free_level, null, world)
	if monitor.tick_count == 0 and monitor.active:
		_pass_test("free_build_run_monitor_restart_resets_elapsed_ticks")
	else:
		_fail_test("free_build_run_monitor_restart_resets_elapsed_ticks", str(monitor.tick_count))
	world.queue_free()
	await physics_frame


func _test_spring_runtime_contacts(delivery: LevelData) -> void:
	var cases: Array[Dictionary] = [
		{"label": "angle_-30", "angle": -30.0, "speed": 120.0, "offset": 0.0, "back": false},
		{"label": "angle_-15", "angle": -15.0, "speed": 120.0, "offset": 0.0, "back": false},
		{"label": "angle_0", "angle": 0.0, "speed": 120.0, "offset": 0.0, "back": false},
		{"label": "angle_15", "angle": 15.0, "speed": 120.0, "offset": 0.0, "back": false},
		{"label": "angle_30", "angle": 30.0, "speed": 120.0, "offset": 0.0, "back": false},
		{"label": "slow_20", "angle": 0.0, "speed": 20.0, "offset": 0.0, "back": false},
		{
			"label": "steel_ball",
			"angle": 15.0,
			"speed": 120.0,
			"offset": 0.0,
			"back": false,
			"part_type": "steel_ball"
		},
		{
			"label": "target_ball",
			"angle": -15.0,
			"speed": 120.0,
			"offset": 0.0,
			"back": false,
			"part_type": "target_marble"
		},
		{"label": "edge_40", "angle": 0.0, "speed": 120.0, "offset": 40.0, "back": false},
		{"label": "outside_edge", "angle": 0.0, "speed": 120.0, "offset": 52.0, "back": false},
		{"label": "underside", "angle": 0.0, "speed": 120.0, "offset": 0.0, "back": true},
		{"label": "fast_600", "angle": 0.0, "speed": 600.0, "offset": 0.0, "back": false}
	]
	for probe: Dictionary in cases:
		var outcome: Dictionary = await _run_spring_contact_probe(delivery, probe)
		var should_hit: bool = str(probe["label"]) not in ["outside_edge", "underside"]
		var hit: bool = not (outcome["activations"] as Array).is_empty()
		var bounces_outward: bool = false
		var later_gap: float = float(outcome["gap_after_three_ticks"])
		if hit:
			var normal: Vector2 = outcome["normal"]
			var actual_velocity: Vector2 = outcome["after_contact_velocity"]
			bounces_outward = (
				actual_velocity.dot(normal) > 0.0 and later_gap > float(outcome["contact_gap"])
			)
		if hit == should_hit and (not hit or bounces_outward):
			var detail: String = str(probe["label"])
			if hit:
				detail += (
					" tick=%d in=%s expected=%s measured_next=%s n=%s gap=%0.2f->%0.2f"
					% [
						int(outcome["tick"]),
						str(outcome["incoming"]),
						str(outcome["expected_outgoing"]),
						str(outcome["outgoing"]),
						str(outcome["normal"]),
						float(outcome["contact_gap"]),
						later_gap
					]
				)
			_pass_test("spring_runtime_" + str(probe["label"]), detail)
		else:
			_fail_test(
				"spring_runtime_" + str(probe["label"]),
				(
					"expected hit=%s outward_bounce=%s result=%s"
					% [str(should_hit), str(bounces_outward), str(outcome)]
				)
			)
		if hit and int(outcome["activations"].size()) > 1:
			var activations: Array = outcome["activations"]
			var ticks_apart: int = int(activations[1]["tick"]) - int(activations[0]["tick"])
			if ticks_apart >= RunWorld.SPRING_COOLDOWN_TICKS:
				_pass_test(
					"spring_runtime_cooldown_" + str(probe["label"]),
					"natural return contact after %d ticks" % ticks_apart
				)
			else:
				_fail_test(
					"spring_runtime_cooldown_" + str(probe["label"]),
					"retriggered after only %d ticks" % ticks_apart
				)


func _probe_screenshot_approx(delivery: LevelData) -> void:
	for pad_angle: float in [15.0, -15.0]:
		var layout := LayoutData.empty_for_level(delivery)
		layout.parts = [
			{
				"id": "p1",
				"order": 1,
				"type": "ramp",
				"x": 440.0,
				"y": 350.0,
				"rot": 15.0,
				"flip": false
			},
			{
				"id": "p2",
				"order": 2,
				"type": "target_marble",
				"mark": "delivery_target",
				"x": 540.0,
				"y": 350.0,
				"rot": 0.0,
				"flip": false
			},
			{
				"id": "p3",
				"order": 3,
				"type": "ramp",
				"x": 660.0,
				"y": 400.0,
				"rot": 15.0,
				"flip": false
			},
			{
				"id": "p4",
				"order": 4,
				"type": "spring_pad",
				"x": 790.0,
				"y": 475.0,
				"rot": pad_angle,
				"flip": false
			}
		]
		var world := RunWorld.new()
		root.add_child(world)
		world.build(delivery, layout)
		for _step: int in range(180):
			await physics_frame
		var ball_position := Vector2.ZERO
		var ball_velocity := Vector2.ZERO
		for body: RigidBody2D in world.dynamic_bodies:
			if body.name == "p2":
				ball_position = body.position
				ball_velocity = body.linear_velocity
		var detail := (
			"angle=%s contacts=%d p=%s v=%s"
			% [
				str(pad_angle),
				world.spring_activation_log.size(),
				str(ball_position),
				str(ball_velocity)
			]
		)
		_pass_test("spring_custom_screen_approx_%s" % str(pad_angle), detail)
		world.queue_free()
		await physics_frame


func _run_spring_contact_probe(delivery: LevelData, probe: Dictionary) -> Dictionary:
	var angle: float = deg_to_rad(float(probe["angle"]))
	var normal: Vector2 = Vector2.UP.rotated(angle)
	var tangent := Vector2(-normal.y, normal.x)
	var pad_center := Vector2(540.0, 430.0)
	var body_type: String = str(probe.get("part_type", "marble"))
	var radius: float = float(PartDefs.get_def(body_type)["radius"])
	var face_center: Vector2 = pad_center + normal * (PartDefs.SPRING_PAD_HEIGHT * 0.5)
	var side: float = -1.0 if bool(probe["back"]) else 1.0
	var body_position: Vector2 = (
		face_center + normal * side * (radius + 72.0) + tangent * float(probe["offset"])
	)
	var layout := LayoutData.empty_for_level(delivery)
	layout.parts.append(
		{
			"id": "p1",
			"order": 1,
			"type": "spring_pad",
			"x": pad_center.x,
			"y": pad_center.y,
			"rot": float(probe["angle"]),
			"flip": false
		}
	)
	layout.parts.append(
		{
			"id": "p2",
			"order": 2,
			"type": body_type,
			"mark": "delivery_target" if body_type == "target_marble" else "",
			"x": body_position.x,
			"y": body_position.y,
			"rot": 0.0,
			"flip": false
		}
	)
	var world := RunWorld.new()
	root.add_child(world)
	world.build(delivery, layout)
	await process_frame
	var ball: RigidBody2D = world.dynamic_bodies[0]
	ball.linear_velocity = -normal * float(probe["speed"])
	var first_incoming := Vector2.ZERO
	var expected_outgoing := Vector2.ZERO
	var after_contact_velocity := Vector2.ZERO
	var first_tick: int = -1
	var contact_gap: float = 0.0
	var gap_after_three_ticks: float = -INF
	var frames_after_contact: int = -1
	for _step: int in range(90):
		await physics_frame
		if not world.spring_activation_log.is_empty():
			var activation: Dictionary = world.spring_activation_log[0]
			if first_tick < 0:
				first_tick = int(activation["tick"])
				first_incoming = activation["incoming"]
				expected_outgoing = activation["expected_outgoing"]
				contact_gap = (activation["point"] - face_center).dot(normal) - radius
				frames_after_contact = 0
			elif frames_after_contact >= 0 and frames_after_contact < 3:
				frames_after_contact += 1
				if frames_after_contact == 1:
					after_contact_velocity = ball.linear_velocity
				if frames_after_contact == 3:
					gap_after_three_ticks = (ball.position - face_center).dot(normal) - radius
	var result := {
		"activations": world.spring_activation_log.duplicate(true),
		"incoming": first_incoming,
		"expected_outgoing": expected_outgoing,
		"outgoing": after_contact_velocity,
		"after_contact_velocity": after_contact_velocity,
		"contact_gap": contact_gap,
		"gap_after_three_ticks": gap_after_three_ticks,
		"normal": normal,
		"tick": first_tick
	}
	world.queue_free()
	await physics_frame
	return result


func _test_special_delivery() -> void:
	var delivery: LevelData = LevelData.load_from_file("res://levels/special_delivery.json")
	if delivery == null:
		_fail_test("special_delivery_level_config", "level failed to load")
		return
	if delivery.goal_configuration_valid():
		_pass_test("special_delivery_goal_config")
	else:
		_fail_test("special_delivery_goal_config", str(delivery.goal))
	await _test_spring_runtime_contacts(delivery)
	await _probe_screenshot_approx(delivery)
	var delivery_no_guard: LevelData = LevelData.from_dict(
		_load_fixture_dict("res://levels/special_delivery.json")
	)
	delivery_no_guard.fixtures = delivery_no_guard.fixtures.filter(
		func(fixture: Dictionary) -> bool: return str(fixture.get("type", "")) != "delivery_guard"
	)
	if not delivery_no_guard.goal_configuration_valid():
		_pass_test("special_delivery_requires_visible_flight_guard")
	else:
		_fail_test(
			"special_delivery_requires_visible_flight_guard", "guardless level config accepted"
		)
	var bad_level: LevelData = LevelData.from_dict(
		_load_fixture_dict("res://levels/special_delivery.json")
	)
	bad_level.goal["max_speed"] = INF
	if not bad_level.goal_configuration_valid():
		_pass_test("special_delivery_rejects_nonfinite_config")
	else:
		_fail_test("special_delivery_rejects_nonfinite_config", str(bad_level.goal))

	if PartDefs.can_rotate("spring_pad") and not PartDefs.can_flip("spring_pad"):
		_pass_test("spring_pad_rotation_contract")
	else:
		_fail_test("spring_pad_rotation_contract", "spring should rotate, not mirror")
	var angle_contacts_valid := true
	for angle_deg: float in [-45.0, -30.0, -15.0, 0.0, 15.0, 30.0, 45.0]:
		var angle_normal: Vector2 = Vector2.UP.rotated(deg_to_rad(angle_deg))
		var angle_face := Vector2(200.0, 200.0)
		var angle_contact: Vector2 = angle_face + angle_normal * 10.0
		angle_contacts_valid = (
			angle_contacts_valid
			and RunWorld.spring_contact_eligible(
				angle_contact, -angle_normal * 80.0, angle_face, angle_normal, 38.0, 10.0, 25, 0
			)
		)
	if angle_contacts_valid:
		_pass_test("spring_pad_rotated_face_contacts")
	else:
		_fail_test("spring_pad_rotated_face_contacts", "valid face approach failed at a rotation")
	var normal := Vector2.UP.rotated(deg_to_rad(35.0))
	var face := Vector2(200.0, 200.0)
	var contact := face + normal * 10.0
	if RunWorld.spring_contact_eligible(contact, -normal * 120.0, face, normal, 38.0, 10.0, 25, 0):
		_pass_test("spring_pad_front_contact_activates")
	else:
		_fail_test("spring_pad_front_contact_activates", "valid approach did not activate")
	if not RunWorld.spring_contact_eligible(
		contact, normal * 120.0, face, normal, 38.0, 10.0, 25, 0
	):
		_pass_test("spring_pad_rejects_departing_body")
	else:
		_fail_test("spring_pad_rejects_departing_body", "wrong direction activated")
	var tangent := Vector2(-normal.y, normal.x)
	if not RunWorld.spring_contact_eligible(
		contact + tangent * 70.0, -normal * 120.0, face, normal, 38.0, 10.0, 25, 0
	):
		_pass_test("spring_pad_rejects_off_face_contact")
	else:
		_fail_test("spring_pad_rejects_off_face_contact", "off-face contact activated")
	if not RunWorld.spring_contact_eligible(
		contact, -normal * 120.0, face, normal, 38.0, 10.0, 25, 30
	):
		_pass_test("spring_pad_tick_cooldown")
	else:
		_fail_test("spring_pad_tick_cooldown", "cooldown was ignored")
	if RunWorld.spring_contact_eligible(contact, Vector2(INF, 0), face, normal, 38.0, 10.0, 25, 0):
		_fail_test("spring_pad_rejects_nonfinite_body", "non-finite velocity qualified")
	else:
		_pass_test("spring_pad_rejects_nonfinite_body")

	var sensor := Rect2(890.0, 512.0, 100.0, 116.0)
	var candidate := RigidBody2D.new()
	candidate.set_meta("part_type", "target_marble")
	candidate.set_meta("part_mark", "delivery_target")
	candidate.position = sensor.get_center()
	candidate.linear_velocity = Vector2.ZERO
	if GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_accepts_marked_target_below_speed")
	else:
		_fail_test("receiver_accepts_marked_target_below_speed", "candidate rejected")
	candidate.linear_velocity = Vector2(70.01, 0.0)
	if not GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_rejects_fast_pass_through")
	else:
		_fail_test("receiver_rejects_fast_pass_through", "fast body qualified")
	candidate.linear_velocity = Vector2.ZERO
	candidate.set_meta("part_mark", "wrong_identity")
	if not GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_rejects_wrong_mark")
	else:
		_fail_test("receiver_rejects_wrong_mark", "wrong mark qualified")
	candidate.set_meta("part_mark", "delivery_target")
	candidate.set_meta("part_type", "steel_ball")
	if not GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_rejects_steel_ball")
	else:
		_fail_test("receiver_rejects_steel_ball", "steel ball qualified")
	candidate.set_meta("part_type", "marble")
	if not GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_rejects_unmarked_marble")
	else:
		_fail_test("receiver_rejects_unmarked_marble", "plain marble qualified")
	candidate.set_meta("part_type", "target_marble")
	candidate.position = sensor.position - Vector2(2.0, 0.0)
	if not GoalMonitor.is_valid_receiver_candidate(candidate, "delivery_target", sensor, 70.0):
		_pass_test("receiver_rejects_outside_sensor")
	else:
		_fail_test("receiver_rejects_outside_sensor", "outside body qualified")
	candidate.free()
	if (
		GoalMonitor.next_dwell_count(12, false) == 0
		and GoalMonitor.next_dwell_count(12, true) == 13
	):
		_pass_test("receiver_dwell_resets_on_exit")
	else:
		_fail_test("receiver_dwell_resets_on_exit", "invalid step did not reset dwell")

	var solution_raw: String = _read_text("res://levels/fixtures/special_delivery_solution_a.json")
	var valid_solution: Dictionary = LayoutData.validate(solution_raw, delivery)
	if not valid_solution.ok:
		_fail_test("special_delivery_solution_validation", str(valid_solution))
		return
	var direct_drop: Dictionary = JSON.parse_string(solution_raw)
	direct_drop["parts"] = [
		{
			"id": "p1",
			"order": 1,
			"type": "target_marble",
			"mark": "delivery_target",
			"x": 970.0,
			"y": 500.0,
			"rot": 0.0,
			"flip": false
		}
	]
	var direct_drop_result: Dictionary = LayoutData.validate(direct_drop, delivery)
	if not direct_drop_result.ok and direct_drop_result.error_key == "err_target_start_zone":
		_pass_test("special_delivery_rejects_receiver_direct_drop")
	else:
		_fail_test("special_delivery_rejects_receiver_direct_drop", str(direct_drop_result))
	var outside_cradle: Dictionary = JSON.parse_string(solution_raw)
	outside_cradle["parts"][1]["x"] = 750.0
	var outside_result: Dictionary = LayoutData.validate(outside_cradle, delivery)
	if not outside_result.ok and outside_result.error_key == "err_target_start_zone":
		_pass_test("special_delivery_rejects_target_outside_cradle")
	else:
		_fail_test("special_delivery_rejects_target_outside_cradle", str(outside_result))

	var serialized: String = JSON.stringify(valid_solution.layout.to_dict())
	var roundtrip: Dictionary = LayoutData.validate(serialized, delivery)
	if roundtrip.ok and str(roundtrip.layout.parts[1].get("mark", "")) == "delivery_target":
		_pass_test("special_delivery_mark_save_roundtrip")
	else:
		_fail_test("special_delivery_mark_save_roundtrip", str(roundtrip))
	var draft_path: String = "/tmp/special_delivery_drafts_%d.json" % Time.get_ticks_usec()
	var draft_store := Node.new()
	draft_store.set_script(_save_store_script())
	root.add_child(draft_store)
	draft_store.set_save_path(draft_path)
	var doorbell_draft: Dictionary = {"schema_version": 1, "level_id": "doorbell", "parts": []}
	var delivery_draft: Dictionary = valid_solution.layout.to_dict()
	var separate_ok: bool = (
		draft_store.save_draft("doorbell", doorbell_draft)
		and draft_store.save_draft("special_delivery", delivery_draft)
	)
	draft_store.load_from_disk()
	if (
		separate_ok
		and str(draft_store.get_draft("special_delivery").get("level_id", "")) == "special_delivery"
		and str(draft_store.get_draft("doorbell").get("level_id", "")) == "doorbell"
	):
		_pass_test("special_delivery_per_level_draft_isolation")
	else:
		_fail_test("special_delivery_per_level_draft_isolation", "level drafts crossed")
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(draft_path + suffix):
			DirAccess.remove_absolute(draft_path + suffix)
	draft_store.queue_free()
	var legacy_path: String = "/tmp/special_delivery_legacy_%d.json" % Time.get_ticks_usec()
	var migration_store := Node.new()
	migration_store.set_script(_save_store_script())
	root.add_child(migration_store)
	migration_store.set_save_path(legacy_path)
	var legacy_layout: Dictionary = JSON.parse_string(solution_raw)
	legacy_layout["level_version"] = 1
	var archived_ok: bool = (
		migration_store.save_draft("special_delivery", legacy_layout)
		and migration_store.preserve_draft_copy("special_delivery", "special_delivery_legacy_v1")
	)
	migration_store.load_from_disk()
	var archived_draft: Dictionary = migration_store.get_draft("special_delivery_legacy_v1")
	if (
		archived_ok
		and int(archived_draft.get("level_version", 0)) == 1
		and migration_store.get_draft("special_delivery").size() > 0
	):
		_pass_test("special_delivery_legacy_draft_archived")
	else:
		_fail_test("special_delivery_legacy_draft_archived", str(archived_draft))
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(legacy_path + suffix):
			DirAccess.remove_absolute(legacy_path + suffix)
	var old_v2_layout: Dictionary = JSON.parse_string(solution_raw)
	old_v2_layout["level_version"] = 2
	var archived_v2_ok: bool = (
		migration_store.save_draft("special_delivery", old_v2_layout)
		and migration_store.preserve_draft_copy("special_delivery", "special_delivery_legacy_v2")
	)
	migration_store.load_from_disk()
	var archived_v2: Dictionary = migration_store.get_draft("special_delivery_legacy_v2")
	if archived_v2_ok and int(archived_v2.get("level_version", 0)) == 2:
		_pass_test("special_delivery_legacy_v2_draft_archived")
	else:
		_fail_test("special_delivery_legacy_v2_draft_archived", str(archived_v2))
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(legacy_path + suffix):
			DirAccess.remove_absolute(legacy_path + suffix)
	migration_store.queue_free()

	var bad_mark: Dictionary = JSON.parse_string(solution_raw)
	bad_mark["parts"][1]["mark"] = "imposter"
	if not LayoutData.validate(bad_mark, delivery).ok:
		_pass_test("special_delivery_rejects_forged_mark")
	else:
		_fail_test("special_delivery_rejects_forged_mark", "forged mark accepted")

	var result: Dictionary = await _run_simulation(valid_solution.layout, delivery)
	if bool(result["success"]):
		_pass_test(
			"sim_special_delivery_solution_a",
			"tick=%d springs=%d" % [int(result["tick"]), result["spring_activations"].size()]
		)
	else:
		_fail_test("sim_special_delivery_solution_a", str(result))
		return
	if result["spring_activations"].is_empty():
		_fail_test("sim_special_delivery_spring_contact", "reference success did not use spring")
		return
	_pass_test("sim_special_delivery_spring_contact", str(result["spring_activations"][0]))
	var transfer_nearmiss_raw: String = _read_text(
		"res://levels/fixtures/special_delivery_transfer_nearmiss.json"
	)
	var transfer_nearmiss_valid: Dictionary = LayoutData.validate(transfer_nearmiss_raw, delivery)
	if transfer_nearmiss_valid.ok:
		var transfer_nearmiss_result: Dictionary = await _run_simulation(
			transfer_nearmiss_valid.layout, delivery
		)
		if not bool(transfer_nearmiss_result["success"]):
			_pass_test(
				"sim_special_delivery_transfer_nearmiss",
				(
					"tick=%d spring_contacts=%d"
					% [
						int(transfer_nearmiss_result["tick"]),
						transfer_nearmiss_result["spring_activations"].size()
					]
				)
			)
		else:
			_fail_test("sim_special_delivery_transfer_nearmiss", str(transfer_nearmiss_result))
	else:
		_fail_test("special_delivery_transfer_nearmiss_validation", str(transfer_nearmiss_valid))
	var route_samples: Dictionary = result["route_samples"]
	if (
		float(route_samples.get("120", Vector2.ZERO).x) > 600.0
		and int(result["spring_activations"][0]["tick"]) == 141
		and float(route_samples.get("180", Vector2.ZERO).x) > 900.0
	):
		_pass_test(
			"special_delivery_route_stages",
			"transfer=%s spring=t141 clears-guard=%s" % [route_samples["120"], route_samples["180"]]
		)
	else:
		_fail_test("special_delivery_route_stages", str(route_samples))
	for removed_id: String in ["p1", "p3", "p4"]:
		var shortened: Dictionary = JSON.parse_string(solution_raw)
		shortened["parts"] = shortened["parts"].filter(
			func(part: Dictionary) -> bool: return str(part["id"]) != removed_id
		)
		var shortened_valid: Dictionary = LayoutData.validate(shortened, delivery)
		if shortened_valid.ok:
			var shortened_result: Dictionary = await _run_simulation(
				shortened_valid.layout, delivery
			)
			if not bool(shortened_result["success"]):
				_pass_test(
					"special_delivery_component_%s_removal_misses" % removed_id,
					"tick=%d" % int(shortened_result["tick"])
				)
			else:
				_fail_test(
					"special_delivery_component_%s_removal_misses" % removed_id,
					str(shortened_result)
				)
		else:
			_pass_test(
				"special_delivery_component_%s_removal_rejected" % removed_id,
				str(shortened_valid.error_key)
			)
	var baseline_hash: String = str(result["hash"])
	for run_idx: int in range(1, 20):
		var repeat: Dictionary = await _run_simulation(valid_solution.layout, delivery)
		if (
			not bool(repeat["success"])
			or int(repeat["tick"]) != int(result["tick"])
			or str(repeat["hash"]) != baseline_hash
		):
			_fail_test(
				"determinism_20x_special_delivery",
				"run %d diverged: %s" % [run_idx + 1, str(repeat)]
			)
			return
	_pass_test(
		"determinism_20x_special_delivery", "tick=%d hash=%s" % [int(result["tick"]), baseline_hash]
	)

	var bare_raw: String = _read_text("res://levels/fixtures/special_delivery_bare_drop.json")
	var bare_valid: Dictionary = LayoutData.validate(bare_raw, delivery)
	if not bare_valid.ok:
		_fail_test("special_delivery_bare_drop_fixture_validation", str(bare_valid))
	else:
		var bare_result: Dictionary = await _run_simulation(bare_valid.layout, delivery)
		if not bool(bare_result["success"]) and int(bare_result["tick"]) == delivery.time_cap_ticks:
			_pass_test(
				"sim_special_delivery_bare_drop_misses", "tick=%d" % int(bare_result["tick"])
			)
		else:
			_fail_test("sim_special_delivery_bare_drop_misses", str(bare_result))

	var no_spring_raw: String = _read_text("res://levels/fixtures/special_delivery_no_spring.json")
	var no_spring_valid: Dictionary = LayoutData.validate(no_spring_raw, delivery)
	if no_spring_valid.ok:
		var no_spring_result: Dictionary = await _run_simulation(no_spring_valid.layout, delivery)
		if not bool(no_spring_result["success"]):
			_pass_test(
				"sim_special_delivery_without_spring_misses",
				"tick=%d" % int(no_spring_result["tick"])
			)
		else:
			_fail_test("sim_special_delivery_without_spring_misses", str(no_spring_result))
	else:
		_fail_test("special_delivery_without_spring_validation", str(no_spring_valid))

	var shortcut_raw: String = _read_text(
		"res://levels/fixtures/special_delivery_single_spring_shortcut.json"
	)
	var shortcut_valid: Dictionary = LayoutData.validate(shortcut_raw, delivery)
	if not shortcut_valid.ok:
		_fail_test("special_delivery_single_spring_shortcut_validation", str(shortcut_valid))
	else:
		var shortcut_result: Dictionary = await _run_simulation(shortcut_valid.layout, delivery)
		if not bool(shortcut_result["success"]):
			_pass_test(
				"sim_special_delivery_single_spring_shortcut_misses",
				"tick=%d" % int(shortcut_result["tick"])
			)
		else:
			_fail_test("sim_special_delivery_single_spring_shortcut_misses", str(shortcut_result))

	var near_raw: String = _read_text("res://levels/fixtures/special_delivery_nearmiss_a.json")
	var near_valid: Dictionary = LayoutData.validate(near_raw, delivery)
	if not near_valid.ok:
		_fail_test("special_delivery_wrong_marble_nearmiss_validation", str(near_valid))
		return
	var near_result: Dictionary = await _run_simulation(near_valid.layout, delivery)
	if not bool(near_result["success"]):
		_pass_test(
			"sim_special_delivery_wrong_marble_nearmiss", "tick=%d" % int(near_result["tick"])
		)
	else:
		_fail_test("sim_special_delivery_wrong_marble_nearmiss", str(near_result))
