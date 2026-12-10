extends Control

enum Screen { LANDING, PUZZLE_SELECT, GAME }
enum SimState { BUILD, RUNNING, PAUSED, RESULT_SUCCESS, RESULT_TIMEOUT }

var _screen: Screen = Screen.LANDING
var _sim_state: SimState = SimState.BUILD

var _level: LevelData = null
var _board_clip: Control = null
var _board_root: Node2D = null
var _board_view: BoardView = null
var _sim_viewport: SubViewport = null
var _sim_display: TextureRect = null
var _edit_ctrl: EditController = null
var _hud: WorkbenchHud = null

var _run_world: RunWorld = null
var _goal_monitor: GoalMonitor = null
var _run_snapshot: LayoutData = null

var _screen_node: Control = null
var _settings_modal: Control = null

var _hint_ghost_shown: bool = false
var _hint_index: int = 0
var _timeouts_since_hint: int = 0
var _det_running: bool = false
var _pending_exit_run: bool = false
var _last_ui_tick: int = -1
var _last_ui_state: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	_apply_theme()

	Settings.changed.connect(_on_settings_changed)
	SaveStore.warning_raised.connect(_on_save_warning)
	get_viewport().size_changed.connect(_layout_board)

	_level = LevelData.load_from_file("res://levels/doorbell.json")

	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if _has_capture_arg(user_args):
		call_deferred("_run_capture_mode", user_args)
	else:
		_show_landing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _screen == Screen.GAME and _sim_state == SimState.RUNNING:
			_set_paused(true)


func _setup_input_map() -> void:
	_bind_key("ui_run", KEY_SPACE)
	_bind_key("ui_run", KEY_ENTER)
	_bind_key("ui_back_to_build", KEY_ESCAPE)
	_bind_key("ui_pause", KEY_P)
	_bind_key("ui_rotate_cw", KEY_E)
	_bind_key("ui_rotate_ccw", KEY_Q)
	_bind_key("ui_r_key", KEY_R)
	_bind_key("ui_flip", KEY_F)
	_bind_key("ui_delete", KEY_DELETE)
	_bind_key("ui_delete", KEY_BACKSPACE)
	_bind_key("ui_snap_toggle", KEY_G)
	_bind_key("ui_hint", KEY_H)
	_bind_key("ui_debug", KEY_F3)

	var z_undo := InputEventKey.new()
	z_undo.keycode = KEY_Z
	z_undo.ctrl_pressed = true
	_ensure_action("ui_undo", z_undo)

	var z_redo := InputEventKey.new()
	z_redo.keycode = KEY_Z
	z_redo.ctrl_pressed = true
	z_redo.shift_pressed = true
	_ensure_action("ui_redo", z_redo)

	var y_redo := InputEventKey.new()
	y_redo.keycode = KEY_Y
	y_redo.ctrl_pressed = true
	_ensure_action("ui_redo", y_redo)


func _bind_key(action: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	_ensure_action(action, ev)


func _ensure_action(action: String, ev: InputEventKey) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_add_event(action, ev)


func _apply_theme() -> void:
	theme = WorkbenchScreens.build_theme(Settings.high_contrast)


func _on_settings_changed() -> void:
	_apply_theme()
	if _run_world != null:
		_run_world.reduced_motion = Settings.reduced_motion


func _on_save_warning(msg_key: String) -> void:
	if _hud != null:
		_hud.show_toast(Strings.t(msg_key), 4.0)


func _clear_screen() -> void:
	_close_settings()
	if _screen_node != null:
		_screen_node.queue_free()
		_screen_node = null
	if _hud != null:
		_hud.queue_free()
		_hud = null
	if _board_clip != null:
		_board_clip.queue_free()
		_board_clip = null
	_free_run_world()
	_board_root = null
	_board_view = null
	_sim_viewport = null
	_sim_display = null
	_edit_ctrl = null
	get_tree().paused = false


func _show_landing() -> void:
	_clear_screen()
	_screen = Screen.LANDING
	var callbacks: Dictionary = {
		"play_doorbell": _start_doorbell,
		"puzzle_select": _show_puzzle_select,
		"free_build": _start_free_build,
		"settings": _open_settings,
	}
	_screen_node = WorkbenchScreens.create_landing_screen(callbacks)
	add_child(_screen_node)
	if not SaveStore.last_warning_key.is_empty():
		_on_save_warning(SaveStore.last_warning_key)


func _show_puzzle_select() -> void:
	_clear_screen()
	_screen = Screen.PUZZLE_SELECT
	var callbacks: Dictionary = {
		"play_doorbell": _start_doorbell,
		"play_delivery": _start_special_delivery,
		"play_chain": _start_polite_chain,
		"free_build": _start_free_build,
		"back": _show_landing,
	}
	_screen_node = WorkbenchScreens.create_puzzle_select_screen(callbacks)
	add_child(_screen_node)


func _open_settings() -> void:
	if _settings_modal != null:
		return
	_settings_modal = WorkbenchScreens.create_settings_modal(_close_settings)
	_settings_modal.z_index = 100
	add_child(_settings_modal)


func _close_settings() -> void:
	if _settings_modal != null:
		_settings_modal.queue_free()
		_settings_modal = null


func _start_doorbell(load_draft: bool = true) -> void:
	_start_level("doorbell", load_draft)


func _start_special_delivery(load_draft: bool = true) -> void:
	_start_level("special_delivery", load_draft)


func _start_polite_chain(load_draft: bool = true) -> void:
	_start_level("polite_chain", load_draft)


func _start_free_build(load_draft: bool = true) -> void:
	_start_level("free_build", load_draft)


func _start_level(level_id: String, load_draft: bool = true) -> void:
	_level = LevelData.load_from_file("res://levels/%s.json" % level_id)
	if _level == null:
		_show_puzzle_select()
		return
	_clear_screen()
	_screen = Screen.GAME
	_sim_state = SimState.BUILD
	_hint_ghost_shown = false
	_hint_index = 0
	_timeouts_since_hint = 0

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.075, 0.07, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_node = bg
	add_child(bg)

	_board_clip = Control.new()
	_board_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_board_clip.gui_input.connect(_on_board_gui_input)
	add_child(_board_clip)

	_board_root = Node2D.new()
	_board_clip.add_child(_board_root)

	_board_view = BoardView.new()
	_board_root.add_child(_board_view)

	_sim_display = TextureRect.new()
	_sim_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sim_display.stretch_mode = TextureRect.STRETCH_SCALE
	_sim_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sim_display.visible = false
	_board_clip.add_child(_sim_display)

	_edit_ctrl = EditController.new()
	_edit_ctrl.setup(_level, _board_view)

	var legacy_draft_notice: bool = false
	if load_draft:
		var draft: Dictionary = SaveStore.get_draft(_level.level_id)
		if not draft.is_empty():
			var candidate_draft: Dictionary = draft.duplicate(true)
			var draft_level_version: int = int(draft.get("level_version", 0))
			var legacy_level_revision: bool = (
				["special_delivery", "polite_chain"].has(_level.level_id)
				and draft_level_version > 0
				and draft_level_version < _level.level_version
			)
			if legacy_level_revision:
				candidate_draft["level_version"] = _level.level_version
			var vres: Dictionary = LayoutData.validate(candidate_draft, _level)
			if vres["ok"]:
				_edit_ctrl.load_layout(vres["layout"])
			elif legacy_level_revision:
				legacy_draft_notice = SaveStore.preserve_draft_copy(
					_level.level_id, "%s_legacy_v%d" % [_level.level_id, draft_level_version]
				)

	_hud = WorkbenchHud.new()
	_hud.setup(_edit_ctrl, _level)
	add_child(_hud)

	_edit_ctrl.layout_committed.connect(_on_layout_committed)
	_edit_ctrl.selection_changed.connect(func(_p: Dictionary) -> void: _hud.refresh_edit_state())
	_edit_ctrl.mode_changed.connect(_on_edit_mode_changed)
	_edit_ctrl.snap_changed.connect(func(_g: bool) -> void: _hud.refresh_edit_state())
	_edit_ctrl.status_toast.connect(func(k: String) -> void: _hud.show_toast(Strings.t(k)))

	_hud.menu_requested.connect(_show_landing)
	_hud.hint_requested.connect(_on_hint_requested)
	_hud.settings_requested.connect(_open_settings)
	_hud.run_requested.connect(_start_run)
	_hud.pause_toggled.connect(func() -> void: _set_paused(_sim_state == SimState.RUNNING))
	_hud.restart_requested.connect(_restart_run)
	_hud.back_to_build_requested.connect(_back_to_build)
	_hud.next_puzzle_requested.connect(_show_puzzle_select)
	_hud.determinism_test_requested.connect(_run_determinism_check)
	_hud.clear_bench_requested.connect(_confirm_clear_bench)
	_hud.export_layout_requested.connect(_show_export_dialog)
	_hud.import_layout_requested.connect(_show_import_dialog)
	_hud.tray_part_pressed.connect(_edit_ctrl.toggle_placing)
	_hud.tray_part_drag_started.connect(_on_tray_drag_started)
	_hud.tray_part_drag_ended.connect(_on_tray_drag_ended)

	_layout_board()
	if legacy_draft_notice:
		_hud.show_toast(Strings.t("notice_delivery_legacy_draft"), 8.0)
	elif not SaveStore.last_warning_key.is_empty():
		_hud.show_toast(Strings.t(SaveStore.last_warning_key), 4.0)


func _layout_board() -> void:
	if _board_root == null or _level == null or _hud == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	_hud.update_responsive_layout(vp)
	var top_h: float = WorkbenchHud.TOP_BAR_H
	var bot_h: float = _hud.current_bottom_tray_height()
	var avail_w: float = maxf(100.0, vp.x)
	var avail_h: float = maxf(100.0, vp.y - top_h - bot_h)
	var scale_f: float = minf(avail_w / _level.board_size.x, avail_h / _level.board_size.y)
	var board_px: Vector2 = _level.board_size * scale_f
	var origin := Vector2((avail_w - board_px.x) * 0.5, top_h + (avail_h - board_px.y) * 0.5)
	_board_root.position = origin
	_board_root.scale = Vector2(scale_f, scale_f)
	if _sim_display != null:
		_sim_display.position = origin
		_sim_display.size = board_px


func _screen_to_board(global_pos: Vector2) -> Vector2:
	return _board_root.get_global_transform_with_canvas().affine_inverse() * global_pos


func _on_board_gui_input(event: InputEvent) -> void:
	if _screen != Screen.GAME or _sim_state != SimState.BUILD or _edit_ctrl == null:
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		var m_ev: InputEventMouse = event
		var bpos: Vector2 = _screen_to_board(m_ev.global_position)
		_edit_ctrl.handle_board_input(event, bpos)


func _on_tray_drag_started(part_type: String, global_pos: Vector2) -> void:
	if _sim_state != SimState.BUILD or _edit_ctrl == null:
		return
	_edit_ctrl.begin_tray_drag(part_type, _screen_to_board(global_pos))


func _on_tray_drag_ended(global_pos: Vector2) -> void:
	if _sim_state != SimState.BUILD or _edit_ctrl == null:
		return
	_edit_ctrl.end_tray_drag(_screen_to_board(global_pos))


func _confirm_clear_bench() -> void:
	if (
		_sim_state != SimState.BUILD
		or _level == null
		or _level.level_id != "free_build"
		or _edit_ctrl == null
	):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = Strings.t("free_clear_title")
	dialog.dialog_text = Strings.t("free_clear_confirm")
	dialog.ok_button_text = Strings.t("free_clear_confirm_button")
	dialog.cancel_button_text = Strings.t("btn_cancel")
	dialog.confirmed.connect(
		func() -> void:
			_edit_ctrl.clear_layout()
			dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(460, 180))


func _show_export_dialog() -> void:
	if (
		_sim_state != SimState.BUILD
		or _level == null
		or _level.level_id != "free_build"
		or _edit_ctrl == null
	):
		return
	var dialog := AcceptDialog.new()
	dialog.title = Strings.t("free_export_title")
	dialog.ok_button_text = Strings.t("btn_close")
	dialog.min_size = Vector2i(720, 520)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	dialog.add_child(content)
	var hint := Label.new()
	hint.text = Strings.t("free_export_instructions")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	var text_edit := TextEdit.new()
	text_edit.custom_minimum_size = Vector2(680, 390)
	text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_edit.editable = false
	text_edit.text = FreeBuildTransfer.export_layout(_edit_ctrl.layout)
	content.add_child(text_edit)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 560))
	text_edit.grab_focus()
	text_edit.select_all()


func _show_import_dialog(initial_text: String = "") -> void:
	if (
		_sim_state != SimState.BUILD
		or _level == null
		or _level.level_id != "free_build"
		or _edit_ctrl == null
	):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = Strings.t("free_import_title")
	dialog.dialog_text = Strings.t("free_import_instructions")
	dialog.ok_button_text = Strings.t("free_import_button")
	dialog.cancel_button_text = Strings.t("btn_cancel")
	dialog.min_size = Vector2i(720, 520)
	var text_edit := TextEdit.new()
	text_edit.custom_minimum_size = Vector2(680, 390)
	text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_edit.text = initial_text
	dialog.add_child(text_edit)
	dialog.confirmed.connect(
		func() -> void:
			_import_free_build_text(text_edit.text)
			dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 560))
	text_edit.grab_focus()


func _import_free_build_text(raw: String) -> bool:
	if (
		_sim_state != SimState.BUILD
		or _level == null
		or _level.level_id != "free_build"
		or _edit_ctrl == null
	):
		return false
	var result: Dictionary = FreeBuildTransfer.validate_import(raw, _level)
	if not bool(result.get("ok", false)):
		_hud.show_toast(Strings.t(str(result.get("error_key", "err_invalid_json"))), 5.0)
		return false
	var candidate: LayoutData = result.layout
	if not SaveStore.save_draft(_level.level_id, candidate.to_dict()):
		return false
	_edit_ctrl.load_layout(candidate)
	_hud.refresh_edit_state()
	_hud.show_toast(Strings.t("free_import_success"), 3.0)
	return true


func _on_layout_committed(layout: LayoutData) -> void:
	_hud.refresh_edit_state()
	SaveStore.save_draft(_level.level_id, layout.to_dict())


func _on_edit_mode_changed(placing: String, moving: String) -> void:
	_hud.refresh_edit_state()
	if not placing.is_empty():
		_hud.show_toast(Strings.t("tray_placing_hint"), 2.5)
	elif not moving.is_empty():
		_hud.show_toast(Strings.t("tray_moving_hint"), 2.5)


func _unhandled_input(event: InputEvent) -> void:
	if _screen != Screen.GAME or _settings_modal != null:
		return
	if event.is_action_pressed("ui_debug"):
		_toggle_debug()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_back_to_build"):
		if _sim_state == SimState.BUILD:
			_edit_ctrl.cancel_mode()
		else:
			_back_to_build()
		get_viewport().set_input_as_handled()
		return

	if _sim_state == SimState.BUILD:
		if event.is_action_pressed("ui_run"):
			_start_run()
		elif event.is_action_pressed("ui_rotate_cw"):
			_edit_ctrl.rotate_selected(1)
		elif event.is_action_pressed("ui_rotate_ccw"):
			_edit_ctrl.rotate_selected(-1)
		elif event.is_action_pressed("ui_r_key"):
			var kev: InputEventKey = event as InputEventKey
			if kev != null and kev.shift_pressed:
				_edit_ctrl.rotate_selected(-1)
			else:
				_edit_ctrl.rotate_selected(1)
		elif event.is_action_pressed("ui_flip"):
			_edit_ctrl.flip_selected()
		elif event.is_action_pressed("ui_delete"):
			_edit_ctrl.delete_selected()
		elif event.is_action_pressed("ui_undo"):
			_edit_ctrl.undo()
		elif event.is_action_pressed("ui_redo"):
			_edit_ctrl.redo()
		elif event.is_action_pressed("ui_snap_toggle"):
			_edit_ctrl.toggle_snap()
		elif event.is_action_pressed("ui_hint"):
			_on_hint_requested()
		else:
			return
		get_viewport().set_input_as_handled()
	else:
		if event.is_action_pressed("ui_pause"):
			if _sim_state == SimState.RUNNING or _sim_state == SimState.PAUSED:
				_set_paused(_sim_state == SimState.RUNNING)
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_r_key"):
			_restart_run()
			get_viewport().set_input_as_handled()


func _toggle_debug() -> void:
	_hud.debug_panel.visible = not _hud.debug_panel.visible
	var dbg: bool = _hud.debug_panel.visible
	if _board_view != null:
		_board_view.debug_draw_enabled = dbg
		_board_view.queue_redraw()
	if _run_world != null:
		_run_world.debug_draw_enabled = dbg
		_run_world.queue_redraw()


func _on_hint_requested() -> void:
	if not _hint_ghost_shown and not _level.hint_ghost.is_empty():
		_hint_ghost_shown = true
		_board_view.hint_ghost_visible = true
		_board_view.queue_redraw()
		_hud.show_toast(Strings.t(str(_level.hint_ghost.get("text_key", "hint_ghost"))), 4.5)
		return

	if _hint_index < _timeouts_since_hint and _hint_index < _level.hints.size():
		var hkey: String = _level.hints[_hint_index]
		_hint_index += 1
		_hud.show_toast(Strings.t(hkey), 4.5)
	elif _hint_index >= _level.hints.size():
		_hud.show_toast(Strings.t("hint_all_shown"), 3.0)
	else:
		_hud.show_toast(Strings.t("hint_none_unlocked"), 3.0)


func _start_run() -> void:
	if _sim_state != SimState.BUILD or _det_running:
		return
	_edit_ctrl.cancel_mode()
	_edit_ctrl.enabled = false
	_run_snapshot = _edit_ctrl.layout.duplicate_layout()
	_board_view.is_running_mode = true
	_board_view.visible = false
	if _sim_display != null:
		_sim_display.visible = true
	_hud.clear_result_overlay()
	_spawn_run_world()


func _create_sim_viewport() -> SubViewport:
	var sv := SubViewport.new()
	sv.size = Vector2i(int(_level.board_size.x), int(_level.board_size.y))
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.process_mode = Node.PROCESS_MODE_ALWAYS
	_board_clip.add_child(sv)
	PhysicsServer2D.space_set_active(sv.find_world_2d().space, true)
	return sv


func _spawn_run_world() -> void:
	_free_run_world()
	get_tree().paused = false
	_sim_state = SimState.RUNNING
	_hud.set_run_mode(true, false)
	_hud.update_run_progress(0, _level.time_cap_ticks)

	await get_tree().process_frame
	if _screen != Screen.GAME or _sim_state != SimState.RUNNING:
		return

	_sim_viewport = _create_sim_viewport()
	if _sim_display != null:
		_sim_display.texture = _sim_viewport.get_texture()
	_run_world = RunWorld.new()
	_run_world.reduced_motion = Settings.reduced_motion
	_run_world.debug_draw_enabled = _hud.debug_panel.visible
	_sim_viewport.add_child(_run_world)
	_run_world.build(_level, _run_snapshot)

	_goal_monitor = GoalMonitor.new()
	_goal_monitor.setup(_level, _run_world.bell_button, _run_world)
	_run_world.add_child(_goal_monitor)
	_goal_monitor.goal_succeeded.connect(_on_goal_succeeded)
	_goal_monitor.timed_out.connect(_on_goal_timed_out)


func _free_run_world() -> void:
	if _goal_monitor != null:
		_goal_monitor.active = false
		_goal_monitor = null
	if _run_world != null:
		_run_world.queue_free()
		_run_world = null
	if _sim_display != null:
		_sim_display.texture = null
	if _sim_viewport != null:
		_sim_viewport.queue_free()
		_sim_viewport = null


func _restart_run() -> void:
	if _sim_state == SimState.BUILD or _run_snapshot == null or _pending_exit_run:
		return
	_pending_exit_run = true
	_hud.clear_result_overlay()
	_free_run_world()
	get_tree().paused = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	_pending_exit_run = false
	if _screen == Screen.GAME:
		_spawn_run_world()


func _back_to_build() -> void:
	if _sim_state == SimState.BUILD:
		return
	_hud.clear_result_overlay()
	_free_run_world()
	get_tree().paused = false
	_sim_state = SimState.BUILD
	_edit_ctrl.enabled = true
	_board_view.is_running_mode = false
	_board_view.visible = true
	_board_view.queue_redraw()
	if _sim_display != null:
		_sim_display.visible = false
	_hud.set_run_mode(false, false)
	_hud.refresh_edit_state()


func _set_paused(paused: bool) -> void:
	if _sim_state != SimState.RUNNING and _sim_state != SimState.PAUSED:
		return
	get_tree().paused = paused
	_sim_state = SimState.PAUSED if paused else SimState.RUNNING
	_hud.set_run_mode(true, paused)


func _on_goal_succeeded(tick: int) -> void:
	if _sim_state != SimState.RUNNING:
		return
	_sim_state = SimState.RESULT_SUCCESS
	if _run_world != null and _run_world.bell_button != null:
		_run_world.trigger_bell_ring()
		Sfx.play("bell")
	else:
		Sfx.play("click")
	SaveStore.record_solve(_level.level_id, tick)
	_hud.show_result_overlay(
		true, tick, false, _back_to_build, _restart_run, _next_puzzle, Callable()
	)


func _next_puzzle() -> void:
	if _level.level_id == "doorbell":
		_start_special_delivery()
	elif _level.level_id == "special_delivery":
		_start_polite_chain()
	elif _level.level_id == "polite_chain":
		_start_free_build()
	else:
		_show_puzzle_select()


func _on_goal_timed_out(tick: int) -> void:
	if _sim_state != SimState.RUNNING:
		return
	_sim_state = SimState.RESULT_TIMEOUT
	_timeouts_since_hint += 1
	Sfx.play("fail")
	var can_hint: bool = _hint_index < _level.hints.size()
	_hud.show_result_overlay(
		false,
		tick,
		can_hint,
		_back_to_build,
		_restart_run,
		Callable(),
		func() -> void:
			_back_to_build()
			_on_hint_requested(),
		(
			"spill"
			if (
				_level.level_id == "polite_chain"
				and _run_world != null
				and bool(_run_world.chain_goal_state().get("spill", false))
			)
			else "timeout"
		)
	)


func _process(_delta: float) -> void:
	if _screen != Screen.GAME or _hud == null:
		return
	var current_tick: int = -1 if _goal_monitor == null else _goal_monitor.tick_count
	var current_state: int = int(_sim_state)
	if current_tick == _last_ui_tick and current_state == _last_ui_state:
		return
	_last_ui_tick = current_tick
	_last_ui_state = current_state
	if _goal_monitor != null and _run_world != null:
		_hud.update_run_progress(_goal_monitor.tick_count, _level.time_cap_ticks)
		var travel_px: float = 0.0
		if _run_world.bell_button != null:
			travel_px = _run_world.bell_button.travel()
		_hud.update_debug_info(_state_name(), _goal_monitor.tick_count, travel_px)
	else:
		_hud.update_debug_info(_state_name(), 0, 0.0)


func _state_name() -> String:
	match _sim_state:
		SimState.BUILD:
			return "BUILD"
		SimState.RUNNING:
			return "RUNNING"
		SimState.PAUSED:
			return "PAUSED"
		SimState.RESULT_SUCCESS:
			return "SUCCESS"
		SimState.RESULT_TIMEOUT:
			return "TIMEOUT"
	return "?"


func _run_determinism_check() -> void:
	if _det_running or _screen != Screen.GAME:
		return
	_det_running = true
	_hud.set_determinism_text(Strings.t("debug_det_running"))
	var snap: LayoutData = _edit_ctrl.layout.duplicate_layout()
	if _sim_state != SimState.BUILD:
		_back_to_build()
	_edit_ctrl.enabled = false

	var results: Array[String] = []
	var hashes: Array[String] = []
	for i: int in range(20):
		await get_tree().process_frame
		var sv: SubViewport = _create_sim_viewport()
		var w := RunWorld.new()
		w.reduced_motion = true
		sv.add_child(w)
		w.build(_level, snap)
		var m := GoalMonitor.new()
		m.setup(_level, w.bell_button, w)
		w.add_child(m)
		var done_info: Dictionary = {"tick": -1, "ok": false}
		m.goal_succeeded.connect(
			func(t: int) -> void:
				done_info["tick"] = t
				done_info["ok"] = true
		)
		m.timed_out.connect(
			func(t: int) -> void:
				done_info["tick"] = t
				done_info["ok"] = false
		)
		while not m.finished:
			await get_tree().physics_frame
		results.append(("✓%d" if done_info["ok"] else "✗%d") % int(done_info["tick"]))
		hashes.append(w.compute_state_hash())
		w.queue_free()
		sv.queue_free()
		await get_tree().physics_frame
		await get_tree().physics_frame

	_edit_ctrl.enabled = true
	_det_running = false
	var all_same: bool = true
	for h: String in hashes:
		if h != hashes[0] or results[hashes.find(h)] != results[0]:
			all_same = false
			break
	var summary: String = "%s (%s)" % [results[0], "identical x20" if all_same else "DIVERGED"]
	_hud.set_determinism_text(Strings.tf("debug_det_result", [summary]))


func _has_capture_arg(args: PackedStringArray) -> bool:
	for a: String in args:
		if a.begins_with("--capture="):
			return true
	return false


func _run_capture_mode(args: PackedStringArray) -> void:
	var mode: String = "build"
	var out_path: String = "/tmp/workbench_capture.png"
	var capture_level: String = "doorbell"
	for arg: String in args:
		if arg.begins_with("--capture="):
			mode = arg.trim_prefix("--capture=")
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--level="):
			capture_level = arg.trim_prefix("--level=")

	_start_level(capture_level, false)
	var fixture_name: String = "doorbell_solution_a.json"
	if capture_level == "special_delivery":
		fixture_name = "special_delivery_solution_a.json"
	elif capture_level == "polite_chain":
		fixture_name = "polite_chain_solution_a.json"
	elif capture_level == "free_build":
		fixture_name = "free_build_showcase.json" if mode in ["populated", "run"] else ""
	if mode == "failure" and capture_level == "special_delivery":
		fixture_name = "special_delivery_nearmiss_a.json"
	elif mode == "failure" and capture_level == "polite_chain":
		fixture_name = "polite_chain_nearmiss_a.json"
	if not fixture_name.is_empty():
		var raw: String = FileAccess.get_file_as_string("res://levels/fixtures/%s" % fixture_name)
		var vres: Dictionary = LayoutData.validate(raw, _level)
		if vres["ok"]:
			_edit_ctrl.load_layout(vres["layout"])
		else:
			push_error("Capture fixture failed layout validation: %s" % str(vres))
			get_tree().quit(2)
			return

	for _i: int in range(3):
		await get_tree().process_frame

	if mode == "clear_confirm":
		_confirm_clear_bench()
		await get_tree().process_frame
	elif mode == "import_error":
		_import_free_build_text("{invalid json")
		for _i: int in range(4):
			await get_tree().process_frame
	elif mode in ["build", "populated"]:
		if not _edit_ctrl.layout.parts.is_empty():
			_edit_ctrl.selected_id = str(_edit_ctrl.layout.parts[0]["id"])
			_board_view.selected_id = _edit_ctrl.selected_id
			_board_view.queue_redraw()
			_hud.refresh_edit_state()
		for _i: int in range(2):
			await get_tree().process_frame
	elif mode in ["success", "failure", "run"]:
		Settings.muted = true
		_start_run()
		var frames: int = 0
		if mode == "run":
			var motion_capture_ticks: int = (
				1865
				if capture_level == "free_build"
				else (195 if capture_level == "polite_chain" else 170)
			)
			while frames < motion_capture_ticks and _sim_state == SimState.RUNNING:
				await get_tree().physics_frame
				frames += 1
		else:
			while _sim_state == SimState.RUNNING and frames < 2400:
				await get_tree().physics_frame
				frames += 1
			if frames >= 2400 and _sim_state == SimState.RUNNING:
				push_error("Capture did not reach a result state")
				get_tree().quit(3)
				return
		for _i: int in range(6):
			await get_tree().process_frame
	else:
		push_error("Unknown capture mode: %s" % mode)
		get_tree().quit(2)
		return

	get_viewport().get_texture().get_image().save_png(out_path)
	get_tree().quit(0)
