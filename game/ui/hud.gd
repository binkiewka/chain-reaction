class_name WorkbenchHud
extends Control

signal menu_requested
signal hint_requested
signal settings_requested
signal run_requested
signal pause_toggled
signal restart_requested
signal back_to_build_requested
signal next_puzzle_requested
signal determinism_test_requested
signal tray_part_pressed(part_type: String)
signal tray_part_drag_started(part_type: String, global_pos: Vector2)
signal tray_part_drag_ended(global_pos: Vector2)

const TOP_BAR_H: float = 58.0
const BOTTOM_TRAY_LANDSCAPE_H: float = 122.0
const BOTTOM_TRAY_PORTRAIT_H: float = 188.0

var top_bar: PanelContainer = null
var bottom_bar: PanelContainer = null
var toast_label: Label = null
var debug_panel: PanelContainer = null
var result_overlay: Control = null

var _edit_ctrl: EditController = null
var _task_label: Label = null
var _undo_btn: Button = null
var _redo_btn: Button = null
var _snap_btn: Button = null
var _hint_btn: Button = null
var _run_btn: Button = null
var _pause_btn: Button = null
var _restart_btn: Button = null
var _back_build_btn: Button = null
var _progress_bar: ProgressBar = null
var _time_label: Label = null
var _build_controls: Control = null
var _run_controls: Control = null
var _tray_outer: BoxContainer = null
var _tray_sep: Control = null
var _tray_scroll: ScrollContainer = null
var _actions_box: HBoxContainer = null
var _is_portrait: bool = false

var _part_buttons: Dictionary = {}
var _part_counts: Dictionary = {}
var _rot_ccw_btn: Button = null
var _rot_cw_btn: Button = null
var _flip_btn: Button = null
var _move_btn: Button = null
var _del_btn: Button = null

var _debug_label: Label = null
var _det_btn: Button = null
var _det_result_label: Label = null
var _toast_timer: float = 0.0
var _toast_panel: PanelContainer = null


func setup(p_edit_ctrl: EditController, level: LevelData) -> void:
	_edit_ctrl = p_edit_ctrl
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 50

	_build_top_bar(level)
	_build_bottom_tray()
	_build_toast()
	_build_debug_panel()
	set_run_mode(false, false)
	refresh_edit_state()


func current_bottom_tray_height() -> float:
	return BOTTOM_TRAY_PORTRAIT_H if _is_portrait else BOTTOM_TRAY_LANDSCAPE_H


func update_responsive_layout(vp_size: Vector2) -> void:
	var portrait: bool = vp_size.x < 920.0
	_is_portrait = portrait
	if bottom_bar != null:
		bottom_bar.offset_top = -current_bottom_tray_height()
	if _tray_outer != null:
		_tray_outer.vertical = portrait
	if _tray_sep != null:
		_tray_sep.visible = not portrait
	if _task_label != null:
		_task_label.visible = vp_size.x >= 820.0
	if _actions_box != null:
		_actions_box.alignment = (
			BoxContainer.ALIGNMENT_CENTER if portrait else BoxContainer.ALIGNMENT_END
		)


func _build_top_bar(level: LevelData) -> void:
	top_bar = PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = TOP_BAR_H
	add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	top_bar.add_child(hbox)

	var menu_btn := Button.new()
	menu_btn.text = Strings.t("hud_menu")
	menu_btn.custom_minimum_size = Vector2(68, 42)
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	hbox.add_child(menu_btn)

	_task_label = Label.new()
	_task_label.text = "%s — %s" % [Strings.t(level.title_key), Strings.t(level.task_key)]
	_task_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_task_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_task_label.clip_text = true
	hbox.add_child(_task_label)

	_build_controls = HBoxContainer.new()
	(_build_controls as HBoxContainer).add_theme_constant_override("separation", 6)
	hbox.add_child(_build_controls)

	_hint_btn = _make_top_btn("hud_hint", func() -> void: hint_requested.emit())
	_undo_btn = _make_top_btn("hud_undo", func() -> void: _edit_ctrl.undo())
	_redo_btn = _make_top_btn("hud_redo", func() -> void: _edit_ctrl.redo())
	_snap_btn = _make_top_btn("hud_snap_gentle", func() -> void: _edit_ctrl.toggle_snap())
	var set_btn: Button = _make_top_btn("hud_settings", func() -> void: settings_requested.emit())
	_run_btn = _make_top_btn("hud_run", func() -> void: run_requested.emit())
	_run_btn.custom_minimum_size = Vector2(96, 42)
	WorkbenchScreens.style_primary_button(_run_btn)

	for b: Control in [_hint_btn, _undo_btn, _redo_btn, _snap_btn, set_btn, _run_btn]:
		_build_controls.add_child(b)

	_run_controls = HBoxContainer.new()
	(_run_controls as HBoxContainer).add_theme_constant_override("separation", 8)
	hbox.add_child(_run_controls)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(level.time_cap_ticks)
	_progress_bar.custom_minimum_size = Vector2(120, 22)
	_progress_bar.show_percentage = false
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_run_controls.add_child(_progress_bar)

	_time_label = Label.new()
	_time_label.text = Strings.tf("hud_time_left", [30])
	_time_label.custom_minimum_size = Vector2(38, 0)
	_run_controls.add_child(_time_label)

	_pause_btn = _make_top_btn("hud_pause", func() -> void: pause_toggled.emit())
	_restart_btn = _make_top_btn("hud_restart", func() -> void: restart_requested.emit())
	_back_build_btn = _make_top_btn(
		"hud_back_to_build", func() -> void: back_to_build_requested.emit()
	)
	WorkbenchScreens.style_primary_button(_back_build_btn)
	for b: Control in [_pause_btn, _restart_btn, _back_build_btn]:
		_run_controls.add_child(b)


func _make_top_btn(key: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = Strings.t(key)
	btn.custom_minimum_size = Vector2(0, 42)
	btn.pressed.connect(cb)
	return btn


func _build_bottom_tray() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -BOTTOM_TRAY_LANDSCAPE_H
	add_child(bottom_bar)

	_tray_outer = BoxContainer.new()
	_tray_outer.add_theme_constant_override("separation", 8)
	bottom_bar.add_child(_tray_outer)

	_tray_scroll = ScrollContainer.new()
	_tray_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray_outer.add_child(_tray_scroll)

	var parts_box := HBoxContainer.new()
	parts_box.add_theme_constant_override("separation", 8)
	_tray_scroll.add_child(parts_box)

	for ptype: String in PartDefs.PART_TYPES:
		var slot := _create_tray_slot(ptype)
		parts_box.add_child(slot)

	_tray_sep = VSeparator.new()
	_tray_outer.add_child(_tray_sep)

	_actions_box = HBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 6)
	_tray_outer.add_child(_actions_box)

	_rot_ccw_btn = _make_action_btn(
		"tray_rotate_ccw", func() -> void: _edit_ctrl.rotate_selected(-1)
	)
	_rot_cw_btn = _make_action_btn("tray_rotate_cw", func() -> void: _edit_ctrl.rotate_selected(1))
	_flip_btn = _make_action_btn("tray_flip", func() -> void: _edit_ctrl.flip_selected())
	_move_btn = _make_action_btn("tray_move", func() -> void: _edit_ctrl.start_move_selected())
	_del_btn = _make_action_btn("tray_delete", func() -> void: _edit_ctrl.delete_selected())

	for btn: Button in [_rot_ccw_btn, _rot_cw_btn, _flip_btn, _move_btn, _del_btn]:
		_actions_box.add_child(btn)


func _create_tray_slot(ptype: String) -> Button:
	var btn := _TrayButton.new()
	btn.part_type = ptype
	btn.custom_minimum_size = Vector2(96, 98)
	btn.pressed.connect(func() -> void: tray_part_pressed.emit(ptype))
	btn.drag_started.connect(func(gpos: Vector2) -> void: tray_part_drag_started.emit(ptype, gpos))
	btn.drag_ended.connect(func(gpos: Vector2) -> void: tray_part_drag_ended.emit(gpos))

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(vbox)

	var icon := _PartIcon.new()
	icon.part_type = ptype
	icon.custom_minimum_size = Vector2(72, 46)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = Strings.t("part_" + ptype)
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	var cnt_lbl := Label.new()
	cnt_lbl.add_theme_font_size_override("font_size", 13)
	cnt_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.36, 1.0))
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(cnt_lbl)

	_part_buttons[ptype] = btn
	_part_counts[ptype] = cnt_lbl
	return btn


func _make_action_btn(key: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = Strings.t(key)
	btn.custom_minimum_size = Vector2(68, 64)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(cb)
	return btn


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = TOP_BAR_H + 8
	_toast_panel.offset_bottom = TOP_BAR_H + 46
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_panel)

	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(toast_label)


func _build_debug_panel() -> void:
	debug_panel = PanelContainer.new()
	debug_panel.anchor_left = 0.0
	debug_panel.anchor_top = 0.0
	debug_panel.offset_left = 10
	debug_panel.offset_top = TOP_BAR_H + 10
	debug_panel.visible = false
	add_child(debug_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	debug_panel.add_child(vbox)

	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_debug_label)

	_det_btn = Button.new()
	_det_btn.text = Strings.t("debug_det_btn")
	_det_btn.pressed.connect(func() -> void: determinism_test_requested.emit())
	vbox.add_child(_det_btn)

	_det_result_label = Label.new()
	_det_result_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_det_result_label)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func show_toast(text: String, duration: float = 3.2) -> void:
	toast_label.text = text
	_toast_panel.visible = true
	_toast_timer = duration


func set_run_mode(running: bool, paused: bool) -> void:
	_build_controls.visible = not running
	_run_controls.visible = running
	bottom_bar.visible = not running
	if running:
		_pause_btn.text = Strings.t("hud_resume") if paused else Strings.t("hud_pause")


func update_run_progress(tick: int, time_cap: int) -> void:
	_progress_bar.max_value = float(time_cap)
	_progress_bar.value = float(tick)
	var rem_s: int = ceili(maxf(0.0, float(time_cap - tick)) / 60.0)
	_time_label.text = Strings.tf("hud_time_left", [rem_s])


func update_debug_info(state_name: String, tick: int, travel_px: float) -> void:
	if debug_panel.visible:
		_debug_label.text = Strings.tf("debug_header", [state_name, tick, travel_px])


func set_determinism_text(text: String) -> void:
	_det_result_label.text = text


func refresh_edit_state() -> void:
	if _edit_ctrl == null:
		return
	_undo_btn.disabled = not _edit_ctrl.can_undo()
	_redo_btn.disabled = not _edit_ctrl.can_redo()
	_snap_btn.text = Strings.t("hud_snap_gentle" if _edit_ctrl.snap_gentle else "hud_snap_fine")

	for ptype: String in PartDefs.PART_TYPES:
		var rem: int = _edit_ctrl.remaining_count(ptype)
		var btn: Button = _part_buttons[ptype]
		var lbl: Label = _part_counts[ptype]
		lbl.text = Strings.tf("tray_count", [rem])
		btn.disabled = rem <= 0
		btn.modulate = (
			Color(1.0, 0.92, 0.65, 1.0) if _edit_ctrl.placing_type == ptype else Color.WHITE
		)

	var sel: Dictionary = _edit_ctrl.get_selected_part()
	var has_sel: bool = not sel.is_empty()
	var sel_type: String = str(sel.get("type", ""))
	_rot_ccw_btn.disabled = not has_sel or not PartDefs.can_rotate(sel_type)
	_rot_cw_btn.disabled = not has_sel or not PartDefs.can_rotate(sel_type)
	_flip_btn.disabled = not has_sel or not PartDefs.can_flip(sel_type)
	_move_btn.disabled = not has_sel
	_del_btn.disabled = not has_sel


func show_result_overlay(
	success: bool,
	ticks: int,
	hint_available: bool,
	on_tinker: Callable,
	on_retry: Callable,
	on_next: Callable,
	on_hint: Callable,
) -> void:
	clear_result_overlay()
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.03, 0.03, 0.65)
	backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	backdrop.z_index = 60
	add_child(backdrop)
	result_overlay = backdrop

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(380, 0)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var icon := _ResultIcon.new()
	icon.is_success = success
	icon.custom_minimum_size = Vector2(64, 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(icon)

	var title := Label.new()
	title.text = Strings.t("result_success_title" if success else "result_timeout_title")
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := Label.new()
	if success:
		sub.text = Strings.tf("result_success_sub", [float(ticks) / 60.0, ticks])
	else:
		sub.text = Strings.t("result_timeout_sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	if success:
		var b_next := Button.new()
		b_next.text = Strings.t("btn_next_puzzle")
		b_next.custom_minimum_size = Vector2(0, 48)
		WorkbenchScreens.style_primary_button(b_next)
		b_next.pressed.connect(on_next)
		vbox.add_child(b_next)

		var b_tinker := Button.new()
		b_tinker.text = Strings.t("btn_tinker_more")
		b_tinker.custom_minimum_size = Vector2(0, 44)
		b_tinker.pressed.connect(on_tinker)
		vbox.add_child(b_tinker)

		var b_retry := Button.new()
		b_retry.text = Strings.t("btn_try_again")
		b_retry.custom_minimum_size = Vector2(0, 44)
		b_retry.pressed.connect(on_retry)
		vbox.add_child(b_retry)
	else:
		var b_back := Button.new()
		b_back.text = Strings.t("hud_back_to_build")
		b_back.custom_minimum_size = Vector2(0, 48)
		WorkbenchScreens.style_primary_button(b_back)
		b_back.pressed.connect(on_tinker)
		vbox.add_child(b_back)

		var b_retry := Button.new()
		b_retry.text = Strings.t("btn_try_again")
		b_retry.custom_minimum_size = Vector2(0, 44)
		b_retry.pressed.connect(on_retry)
		vbox.add_child(b_retry)

		if hint_available:
			var b_hint := Button.new()
			b_hint.text = Strings.t("hud_hint")
			b_hint.custom_minimum_size = Vector2(0, 44)
			b_hint.pressed.connect(on_hint)
			vbox.add_child(b_hint)


func clear_result_overlay() -> void:
	if result_overlay != null:
		result_overlay.queue_free()
		result_overlay = null


class _PartIcon:
	extends Control

	var part_type: String = ""

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var scale_f: float = 0.25 if (part_type == "ramp" or part_type == "seesaw") else 1.0
		if part_type == "seesaw":
			c.y -= 6.0
		PartDrawer.draw_part_transformed(self, part_type, c, 0.0, scale_f, false, 0, 1.0)


class _TrayButton:
	extends Button

	signal drag_started(global_pos: Vector2)
	signal drag_ended(global_pos: Vector2)

	var part_type: String = ""
	var _down: bool = false
	var _down_pos: Vector2 = Vector2.ZERO
	var _dragging: bool = false

	func _gui_input(event: InputEvent) -> void:
		if disabled:
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_down = true
					_down_pos = mb.global_position
					_dragging = false
				elif _down:
					_down = false
					if _dragging:
						_dragging = false
						drag_ended.emit(mb.global_position)
						accept_event()
		elif event is InputEventMouseMotion and _down:
			var mm: InputEventMouseMotion = event
			if not _dragging and mm.global_position.distance_to(_down_pos) > 14.0:
				_dragging = true
				drag_started.emit(mm.global_position)


class _ResultIcon:
	extends Control

	var is_success: bool = true

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		if is_success:
			draw_circle(c, r, Color(0.22, 0.68, 0.36, 1.0))
			draw_arc(c, r, 0.0, TAU, 28, Color(0.75, 0.98, 0.80, 1.0), 2.5)
			var pts := PackedVector2Array(
				[
					c + Vector2(-r * 0.45, 0.0),
					c + Vector2(-r * 0.12, r * 0.36),
					c + Vector2(r * 0.48, -r * 0.34),
				]
			)
			draw_polyline(pts, Color.WHITE, 5.0)
		else:
			draw_circle(c, r, Color(0.72, 0.24, 0.22, 1.0))
			draw_arc(c, r, 0.0, TAU, 28, Color(0.98, 0.72, 0.68, 1.0), 2.5)
			var d: float = r * 0.38
			draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Color.WHITE, 5.0)
			draw_line(c + Vector2(d, -d), c + Vector2(-d, d), Color.WHITE, 5.0)
