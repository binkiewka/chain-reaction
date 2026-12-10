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
signal clear_bench_requested
signal export_layout_requested
signal import_layout_requested
signal tray_part_pressed(part_type: String)
signal tray_part_drag_started(part_type: String, global_pos: Vector2)
signal tray_part_drag_ended(global_pos: Vector2)

const TOP_BAR_H: float = 82.0
const BOTTOM_TRAY_LANDSCAPE_H: float = 94.0
const BOTTOM_TRAY_PORTRAIT_H: float = 188.0

var top_bar: PanelContainer = null
var bottom_bar: PanelContainer = null
var toast_label: Label = null
var debug_panel: PanelContainer = null
var result_overlay: Control = null

var _edit_ctrl: EditController = null
var _level: LevelData = null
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
var _free_build_tools: Control = null
var _run_controls: Control = null
var _run_group: Control = null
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
var _selected_part_label: Label = null

var _debug_label: Label = null
var _det_btn: Button = null
var _det_result_label: Label = null
var _toast_timer: float = 0.0
var _toast_panel: PanelContainer = null


func setup(p_edit_ctrl: EditController, level: LevelData) -> void:
	_edit_ctrl = p_edit_ctrl
	_level = level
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
		bottom_bar.offset_top = -current_bottom_tray_height() - 8.0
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
	top_bar.anchor_left = 0.012
	top_bar.anchor_right = 0.988
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = TOP_BAR_H
	WorkbenchScreens.style_header_panel(top_bar)
	add_child(top_bar)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	top_bar.add_child(rows)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	rows.add_child(header)

	var brand := Label.new()
	brand.text = Strings.t("hud_brand")
	brand.add_theme_font_size_override("font_size", 17)
	brand.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 1.0))
	brand.custom_minimum_size = Vector2(142, 0)
	header.add_child(brand)
	var brand_divider := VSeparator.new()
	header.add_child(brand_divider)
	var level_index := Label.new()
	level_index.text = Strings.t(
		(
			"hud_level_index_delivery"
			if level.level_id == "special_delivery"
			else (
				"hud_level_index_chain"
				if level.level_id == "polite_chain"
				else (
					"hud_level_index_free" if level.level_id == "free_build" else "hud_level_index"
				)
			)
		)
	)
	level_index.add_theme_font_size_override("font_size", 11)
	level_index.add_theme_color_override("font_color", Color(0.73, 0.72, 0.66, 1.0))
	level_index.custom_minimum_size = Vector2(116, 0)
	header.add_child(level_index)

	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)

	var quiet_menu := _make_top_btn("hud_menu", func() -> void: menu_requested.emit())
	quiet_menu.custom_minimum_size = Vector2(58, 30)
	WorkbenchScreens.style_quiet_button(quiet_menu)
	header.add_child(quiet_menu)
	var settings_btn := _make_top_btn("hud_settings", func() -> void: settings_requested.emit())
	settings_btn.custom_minimum_size = Vector2(76, 30)
	WorkbenchScreens.style_quiet_button(settings_btn)
	header.add_child(settings_btn)
	if level.level_id == "free_build":
		_free_build_tools = HBoxContainer.new()
		_free_build_tools.add_theme_constant_override("separation", 4)
		header.add_child(_free_build_tools)
		var clear_btn := _make_top_btn("free_clear", func() -> void: clear_bench_requested.emit())
		var export_btn := _make_top_btn(
			"free_export", func() -> void: export_layout_requested.emit()
		)
		var import_btn := _make_top_btn(
			"free_import", func() -> void: import_layout_requested.emit()
		)
		for free_btn: Button in [clear_btn, export_btn, import_btn]:
			free_btn.custom_minimum_size = Vector2(62, 30)
			WorkbenchScreens.style_quiet_button(free_btn)
			_free_build_tools.add_child(free_btn)

	_build_controls = HBoxContainer.new()
	(_build_controls as HBoxContainer).add_theme_constant_override("separation", 4)
	header.add_child(_build_controls)
	_hint_btn = _make_top_btn("hud_hint", func() -> void: hint_requested.emit())
	_hint_btn.visible = level.level_id != "free_build"
	_undo_btn = _make_top_btn("hud_undo", func() -> void: _edit_ctrl.undo())
	_redo_btn = _make_top_btn("hud_redo", func() -> void: _edit_ctrl.redo())
	_snap_btn = _make_top_btn("hud_snap_gentle", func() -> void: _edit_ctrl.toggle_snap())
	for btn: Button in [_hint_btn, _undo_btn, _redo_btn, _snap_btn]:
		btn.custom_minimum_size = Vector2(62, 30)
		WorkbenchScreens.style_quiet_button(btn)
		_build_controls.add_child(btn)

	_run_group = HBoxContainer.new()
	_run_group.add_theme_constant_override("separation", 4)
	header.add_child(_run_group)
	_run_btn = _make_top_btn("hud_run_cta", func() -> void: run_requested.emit())
	_run_btn.custom_minimum_size = Vector2(110, 30)
	WorkbenchScreens.style_primary_button(_run_btn)
	_run_group.add_child(_run_btn)
	var run_hint := Label.new()
	run_hint.text = Strings.t("hud_run_shortcut")
	run_hint.add_theme_font_size_override("font_size", 10)
	run_hint.add_theme_color_override("font_color", Color(0.64, 0.65, 0.62, 1.0))
	_run_group.add_child(run_hint)

	_run_controls = HBoxContainer.new()
	(_run_controls as HBoxContainer).add_theme_constant_override("separation", 6)
	header.add_child(_run_controls)
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(level.time_cap_ticks)
	_progress_bar.custom_minimum_size = Vector2(112, 18)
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
	WorkbenchScreens.style_quiet_button(_pause_btn)
	WorkbenchScreens.style_quiet_button(_restart_btn)
	WorkbenchScreens.style_primary_button(_back_build_btn)
	for btn: Button in [_pause_btn, _restart_btn, _back_build_btn]:
		btn.custom_minimum_size = Vector2(72, 30)
		_run_controls.add_child(btn)

	var task_card := PanelContainer.new()
	WorkbenchScreens.style_task_card(task_card)
	task_card.custom_minimum_size = Vector2(0, 40)
	rows.add_child(task_card)
	var task_row := HBoxContainer.new()
	task_row.add_theme_constant_override("separation", 10)
	task_card.add_child(task_row)
	var task_kicker := Label.new()
	task_kicker.text = Strings.t("hud_task_heading")
	task_kicker.add_theme_font_size_override("font_size", 10)
	task_kicker.add_theme_color_override("font_color", Color(0.42, 0.34, 0.22, 1.0))
	task_row.add_child(task_kicker)
	var paper_divider := VSeparator.new()
	task_row.add_child(paper_divider)
	var task_stack := VBoxContainer.new()
	task_stack.add_theme_constant_override("separation", 0)
	task_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_row.add_child(task_stack)
	var task_title := Label.new()
	task_title.text = Strings.t(level.title_key)
	task_title.add_theme_font_size_override("font_size", 14)
	task_title.add_theme_color_override("font_color", Color(0.20, 0.18, 0.15, 1.0))
	task_stack.add_child(task_title)
	_task_label = Label.new()
	_task_label.text = Strings.t(level.task_key)
	_task_label.add_theme_font_size_override("font_size", 11)
	_task_label.add_theme_color_override("font_color", Color(0.34, 0.31, 0.26, 1.0))
	_task_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_task_label.clip_text = true
	task_stack.add_child(_task_label)


func _make_top_btn(key: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = Strings.t(key)
	btn.custom_minimum_size = Vector2(0, 30)
	btn.pressed.connect(cb)
	return btn


func _build_bottom_tray() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.anchor_left = 0.012
	bottom_bar.anchor_right = 0.988
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -BOTTOM_TRAY_LANDSCAPE_H - 8.0
	bottom_bar.offset_bottom = -8.0
	WorkbenchScreens.style_cabinet_panel(bottom_bar)
	add_child(bottom_bar)

	_tray_outer = VBoxContainer.new()
	_tray_outer.add_theme_constant_override("separation", 3)
	bottom_bar.add_child(_tray_outer)
	var shelf_header := HBoxContainer.new()
	_tray_outer.add_child(shelf_header)
	var shelf_label := Label.new()
	shelf_label.text = Strings.t("hud_parts_heading")
	shelf_label.add_theme_font_size_override("font_size", 10)
	shelf_label.add_theme_color_override("font_color", Color(0.86, 0.78, 0.62, 1.0))
	shelf_header.add_child(shelf_label)
	var shelf_rule := HSeparator.new()
	shelf_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_header.add_child(shelf_rule)

	var shelf_row := HBoxContainer.new()
	shelf_row.add_theme_constant_override("separation", 7)
	shelf_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray_outer.add_child(shelf_row)
	_tray_scroll = ScrollContainer.new()
	_tray_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf_row.add_child(_tray_scroll)
	var parts_box := HBoxContainer.new()
	parts_box.add_theme_constant_override("separation", 6)
	_tray_scroll.add_child(parts_box)
	for ptype: String in _visible_part_types():
		parts_box.add_child(_create_tray_slot(ptype))

	_tray_sep = VSeparator.new()
	shelf_row.add_child(_tray_sep)
	_actions_box = HBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 4)
	shelf_row.add_child(_actions_box)
	var inspector := PanelContainer.new()
	inspector.custom_minimum_size = Vector2(126, 58)
	WorkbenchScreens.style_inspector_panel(inspector)
	_actions_box.add_child(inspector)
	_selected_part_label = Label.new()
	_selected_part_label.text = Strings.t("hud_nothing_selected")
	_selected_part_label.custom_minimum_size = Vector2(112, 0)
	_selected_part_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_part_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_selected_part_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(_selected_part_label)
	_rot_ccw_btn = _make_action_btn(
		"tray_rotate_ccw", func() -> void: _edit_ctrl.rotate_selected(-1)
	)
	_rot_cw_btn = _make_action_btn("tray_rotate_cw", func() -> void: _edit_ctrl.rotate_selected(1))
	_flip_btn = _make_action_btn("tray_flip", func() -> void: _edit_ctrl.flip_selected())
	_move_btn = _make_action_btn("tray_move", func() -> void: _edit_ctrl.start_move_selected())
	_del_btn = _make_action_btn("tray_delete", func() -> void: _edit_ctrl.delete_selected())
	for btn: Button in [_rot_ccw_btn, _rot_cw_btn, _flip_btn, _move_btn, _del_btn]:
		btn.custom_minimum_size = Vector2(62, 48)
		btn.add_theme_font_size_override("font_size", 11)
		_actions_box.add_child(btn)


func _visible_part_types() -> Array[String]:
	var result: Array[String] = []
	for ptype: String in PartDefs.PART_TYPES:
		if _level != null and _level.level_id == "free_build" and ptype == "target_marble":
			continue
		result.append(ptype)
	return result


func _create_tray_slot(ptype: String) -> Button:
	var btn := _TrayButton.new()
	btn.part_type = ptype
	if ptype == "spring_pad":
		btn.tooltip_text = Strings.t("part_spring_pad_help")
	btn.custom_minimum_size = Vector2(72, 66)
	var slot_style := StyleBoxFlat.new()
	slot_style.bg_color = Color(0.10, 0.12, 0.13, 0.96)
	slot_style.border_color = Color(0.27, 0.31, 0.32, 1.0)
	slot_style.set_border_width_all(1)
	slot_style.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", slot_style)
	var slot_hover := slot_style.duplicate() as StyleBoxFlat
	slot_hover.bg_color = Color(0.15, 0.17, 0.17, 1.0)
	slot_hover.border_color = Color(0.72, 0.50, 0.24, 1.0)
	btn.add_theme_stylebox_override("hover", slot_hover)
	btn.add_theme_stylebox_override("pressed", slot_hover)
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
	icon.custom_minimum_size = Vector2(56, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = Strings.t("part_" + ptype)
	name_lbl.add_theme_font_size_override("font_size", 10)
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
	btn.custom_minimum_size = Vector2(52, 42)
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
	if _free_build_tools != null:
		_free_build_tools.visible = not running
	_run_group.visible = not running
	_run_controls.visible = running
	bottom_bar.visible = not running
	if running:
		_pause_btn.text = Strings.t("hud_resume") if paused else Strings.t("hud_pause")
		_back_build_btn.text = Strings.t(
			(
				"hud_stop"
				if _level != null and _level.level_id == "free_build"
				else "hud_back_to_build"
			)
		)


func update_run_progress(tick: int, time_cap: int) -> void:
	if _level != null and _level.level_id == "free_build":
		_progress_bar.visible = false
		_time_label.text = Strings.tf("hud_time_elapsed", [int(tick / 60)])
		return
	_progress_bar.visible = true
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
	if _level != null and _level.level_id == "free_build" and _task_label != null:
		_task_label.text = Strings.tf(
			"free_build_count", [_edit_ctrl.layout.parts.size(), LayoutData.FREE_BUILD_MAX_PARTS]
		)
	_undo_btn.disabled = not _edit_ctrl.can_undo()
	_redo_btn.disabled = not _edit_ctrl.can_redo()
	_snap_btn.text = Strings.t("hud_snap_gentle" if _edit_ctrl.snap_gentle else "hud_snap_fine")

	for ptype: String in _visible_part_types():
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
	_selected_part_label.text = (
		"%s\n%s" % [Strings.t("hud_selected"), Strings.t("part_" + sel_type)]
		if has_sel
		else Strings.t("hud_nothing_selected")
	)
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
	failure_kind: String = "",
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
	WorkbenchScreens.style_task_card(card)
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
	icon.is_delivery = _level != null and _level.level_id == "special_delivery"
	icon.is_chain = _level != null and _level.level_id == "polite_chain"
	icon.custom_minimum_size = Vector2(64, 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(icon)

	var result_keys: Dictionary = LevelResultRouter.text_keys(
		_level.level_id if _level != null else "doorbell", success, failure_kind
	)
	var title := Label.new()
	var title_key: String = str(result_keys.get("title", "result_timeout_title"))
	title.text = Strings.t(title_key)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.19, 0.17, 0.14, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := Label.new()
	var sub_key: String = str(result_keys.get("sub", "result_timeout_sub"))
	if bool(result_keys.get("timed", false)):
		sub.text = Strings.tf(sub_key, [float(ticks) / 60.0, ticks])
	else:
		sub.text = Strings.t(sub_key)
	sub.add_theme_color_override("font_color", Color(0.31, 0.29, 0.25, 1.0))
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
	var is_delivery: bool = false
	var is_chain: bool = false

	func _draw() -> void:
		if is_chain:
			var c: Vector2 = size * 0.5
			draw_rect(Rect2(c + Vector2(-34, 5), Vector2(68, 18)), Color(0.16, 0.19, 0.19))
			for i: int in range(3):
				draw_rect(
					Rect2(c + Vector2(-27 + i * 22, -25), Vector2(14, 34)), Color(0.69, 0.38, 0.18)
				)
				draw_line(
					c + Vector2(-23 + i * 22, -20),
					c + Vector2(-23 + i * 22, 1),
					Color(0.91, 0.68, 0.43),
					2
				)
			if is_success:
				draw_circle(c + Vector2(27, -24), 5, Color(0.91, 0.68, 0.24))
			else:
				draw_line(c + Vector2(-31, 30), c + Vector2(31, 30), Color(0.76, 0.27, 0.18), 3)
			return
		if is_delivery:
			var c: Vector2 = size * 0.5
			draw_rect(Rect2(c + Vector2(-35, -20), Vector2(70, 48)), Color(0.43, 0.48, 0.49), true)
			draw_rect(Rect2(c + Vector2(-29, -14), Vector2(58, 34)), Color(0.10, 0.14, 0.15), true)
			draw_line(c + Vector2(-35, -20), c + Vector2(35, -20), Color(0.91, 0.82, 0.59), 3)
			if is_success:
				draw_circle(c, 8, Color(0.93, 0.72, 0.23))
				draw_line(c + Vector2(-3, 0), c + Vector2(3, 0), Color(0.1, 0.1, 0.1), 2)
			else:
				draw_line(c + Vector2(-24, 20), c + Vector2(24, 20), Color(0.70, 0.27, 0.20), 3)
			return
		var center: Vector2 = size * 0.5
		var texture_name: String = "bell_dome_lit" if is_success else "bell_dome_idle"
		var tex: Texture2D = PartDrawer.ART[texture_name]
		draw_texture_rect(tex, Rect2(center - Vector2(38.0, 38.0), Vector2(76.0, 76.0)), false)
		if is_success:
			draw_arc(
				center + Vector2(0.0, -8.0),
				46.0,
				-0.85,
				-0.18,
				12,
				Color(0.69, 0.37, 0.10, 0.92),
				2.0
			)
			draw_arc(
				center + Vector2(0.0, -8.0), 46.0, 3.32, 4.0, 12, Color(0.69, 0.37, 0.10, 0.92), 2.0
			)
		else:
			draw_line(
				center + Vector2(-34.0, 34.0),
				center + Vector2(34.0, 34.0),
				Color(0.67, 0.24, 0.18, 0.9),
				3.0
			)
