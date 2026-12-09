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


func _run_simulation(layout: LayoutData) -> Dictionary:
	await process_frame
	var world := RunWorld.new()
	root.add_child(world)
	world.build(_level, layout)

	var monitor := GoalMonitor.new()
	monitor.setup(_level, world.bell_button)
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
	while not monitor.finished and guard < 4000:
		await physics_frame
		guard += 1

	var final_hash: String = world.compute_state_hash()
	world.queue_free()
	await physics_frame
	await physics_frame
	result["hash"] = final_hash
	return result


func _run_all() -> void:
	_level = LevelData.load_from_file("res://levels/doorbell.json")
	if _level == null:
		_fail_test("load_level", "Could not load res://levels/doorbell.json")
		quit(1)
		return

	_test_validation()
	var baseline_a: Dictionary = await _run_fixture_by_path(
		"res://levels/fixtures/doorbell_solution_a.json"
	)
	await _test_fixtures()
	await _test_empty_layout()
	var det_a: Dictionary = await _test_determinism()
	await _test_cross_run_consistency(baseline_a, det_a)
	_test_save_store()

	if _failures.is_empty():
		print("ALL TESTS PASSED")
		quit(0)
	else:
		print("FAILED TESTS: %d" % _failures.size())
		quit(1)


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
	var script: GDScript = load("res://autoload/save_store.gd")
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
