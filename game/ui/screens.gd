class_name WorkbenchScreens
extends RefCounted


static func build_theme(high_contrast: bool) -> Theme:
	var theme := Theme.new()

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.105, 0.115, 0.12, 0.97)
	normal.border_color = Color(0.28, 0.32, 0.34, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.18, 0.19, 1.0)
	hover.border_color = Color(0.76, 0.53, 0.24, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.075, 0.085, 0.09, 1.0)
	pressed.border_color = Color(0.95, 0.68, 0.28, 1.0)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.14, 0.13, 0.12, 0.7)
	disabled.border_color = Color(0.26, 0.24, 0.22, 0.7)

	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = (
		Color(1.0, 0.92, 0.25, 1.0) if high_contrast else Color(0.96, 0.74, 0.30, 1.0)
	)
	focus.set_border_width_all(4 if high_contrast else 2)
	focus.set_corner_radius_all(7)

	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", focus)

	theme.set_color("font_color", "Button", Color(0.95, 0.92, 0.87, 1.0))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.97, 0.90, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.52, 0.48, 0.8))
	theme.set_color("font_color", "Label", Color(0.94, 0.90, 0.84, 1.0))

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.075, 0.085, 0.09, 0.97)
	panel_sb.border_color = Color(0.24, 0.28, 0.30, 1.0)
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(5)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	return theme


static func style_header_panel(panel: PanelContainer) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.09, 0.088, 0.98)
	sb.border_color = Color(0.30, 0.31, 0.28, 1.0)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)


static func style_task_card(panel: PanelContainer) -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.82, 0.76, 0.63, 1.0)
	paper.border_color = Color(0.96, 0.88, 0.70, 1.0)
	paper.set_border_width_all(1)
	paper.border_width_left = 4
	paper.set_corner_radius_all(3)
	paper.content_margin_left = 11
	paper.content_margin_right = 12
	paper.content_margin_top = 2
	paper.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", paper)


static func style_cabinet_panel(panel: PanelContainer) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.13, 0.98)
	sb.border_color = Color(0.38, 0.36, 0.30, 1.0)
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)


static func style_inspector_panel(panel: PanelContainer) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.17, 0.14, 1.0)
	sb.border_color = Color(0.58, 0.48, 0.31, 1.0)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)


static func style_quiet_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.13, 0.13, 0.0)
	normal.border_color = Color(0.35, 0.35, 0.32, 0.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.26, 0.25, 0.21, 0.92)
	hover.border_color = Color(0.55, 0.50, 0.38, 1.0)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.34, 0.29, 0.20, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.10, 0.11, 0.11, 0.65)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)


static func style_primary_button(btn: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.81, 0.52, 0.20, 1.0)
	sb.border_color = Color(0.98, 0.78, 0.43, 1.0)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.91, 0.63, 0.28, 1.0)
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.66, 0.39, 0.13, 1.0)
	var disabled := sb.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.32, 0.28, 0.22, 1.0)
	disabled.border_color = Color(0.45, 0.40, 0.31, 1.0)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.94, 0.58, 1.0)
	focus.set_border_width_all(3)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var state_style: StyleBoxFlat = {
			"normal": sb, "hover": hover, "pressed": pressed, "disabled": disabled, "focus": focus
		}[state]
		btn.add_theme_stylebox_override(state, state_style)
	btn.add_theme_color_override("font_color", Color(0.12, 0.09, 0.045, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.10, 0.07, 0.03, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.74, 0.68, 0.54, 1.0))


static func create_landing_screen(callbacks: Dictionary) -> Control:
	var root := PanelContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = Strings.t("app_title")
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = Strings.t("app_subtitle")
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.88, 0.68, 0.34, 1.0))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var tag := Label.new()
	tag.text = Strings.t("app_tagline")
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	var play_btn := Button.new()
	play_btn.text = Strings.t("menu_play_doorbell")
	play_btn.custom_minimum_size = Vector2(0, 56)
	style_primary_button(play_btn)
	play_btn.pressed.connect(callbacks["play_doorbell"])
	vbox.add_child(play_btn)

	var select_btn := Button.new()
	select_btn.text = Strings.t("menu_puzzle_select")
	select_btn.custom_minimum_size = Vector2(0, 48)
	select_btn.pressed.connect(callbacks["puzzle_select"])
	vbox.add_child(select_btn)

	var free_btn := Button.new()
	free_btn.text = Strings.t("menu_free_build")
	free_btn.custom_minimum_size = Vector2(0, 48)
	free_btn.pressed.connect(callbacks["free_build"])
	vbox.add_child(free_btn)

	var settings_btn := Button.new()
	settings_btn.text = Strings.t("hud_settings")
	settings_btn.custom_minimum_size = Vector2(0, 44)
	settings_btn.pressed.connect(callbacks["settings"])
	vbox.add_child(settings_btn)

	return root


static func create_puzzle_select_screen(callbacks: Dictionary) -> Control:
	var root := PanelContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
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

	var hdr := Label.new()
	hdr.text = Strings.t("menu_puzzle_select")
	hdr.add_theme_font_size_override("font_size", 26)
	vbox.add_child(hdr)

	var prog: Dictionary = SaveStore.get_progress("doorbell")
	var doorbell_status: String = Strings.t("puzzle_status_open")
	if bool(prog.get("solved", false)):
		var best_t: int = int(prog.get("best_ticks", 0))
		doorbell_status = "%s (%.2fs)" % [Strings.t("puzzle_status_solved"), float(best_t) / 60.0]

	var b1 := Button.new()
	b1.text = "%s · %s" % [Strings.t("puzzle_doorbell_card"), doorbell_status]
	b1.custom_minimum_size = Vector2(0, 56)
	style_primary_button(b1)
	b1.pressed.connect(callbacks["play_doorbell"])
	vbox.add_child(b1)

	var delivery_progress: Dictionary = SaveStore.get_progress("special_delivery")
	var delivery_status: String = Strings.t("puzzle_status_ready")
	if bool(delivery_progress.get("solved", false)):
		delivery_status = Strings.t("puzzle_status_solved")
	var delivery := Button.new()
	delivery.text = "%s · %s" % [Strings.t("puzzle_delivery_card"), delivery_status]
	delivery.custom_minimum_size = Vector2(0, 56)
	style_primary_button(delivery)
	delivery.pressed.connect(callbacks["play_delivery"])
	vbox.add_child(delivery)
	var chain_progress: Dictionary = SaveStore.get_progress("polite_chain")
	var chain_status: String = Strings.t("puzzle_status_ready")
	if bool(chain_progress.get("solved", false)):
		chain_status = Strings.t("puzzle_status_solved")
	var chain := Button.new()
	chain.text = "%s · %s" % [Strings.t("puzzle_chain_card"), chain_status]
	chain.custom_minimum_size = Vector2(0, 56)
	style_primary_button(chain)
	chain.pressed.connect(callbacks["play_chain"])
	vbox.add_child(chain)
	var bl := Button.new()
	bl.text = Strings.t("puzzle_free_card")
	bl.custom_minimum_size = Vector2(0, 48)
	bl.pressed.connect(callbacks["free_build"])
	vbox.add_child(bl)

	var back_btn := Button.new()
	back_btn.text = Strings.t("menu_back")
	back_btn.custom_minimum_size = Vector2(0, 44)
	back_btn.pressed.connect(callbacks["back"])
	vbox.add_child(back_btn)

	return root


static func create_settings_modal(on_close: Callable) -> Control:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.04, 0.04, 0.72)
	backdrop.process_mode = Node.PROCESS_MODE_ALWAYS

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 0)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = Strings.t("settings_title")
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)

	var mute_chk := CheckButton.new()
	mute_chk.text = Strings.t("settings_mute")
	mute_chk.button_pressed = Settings.muted
	mute_chk.toggled.connect(
		func(on: bool) -> void:
			Settings.set_muted(on)
			SaveStore.save_settings()
	)
	vbox.add_child(mute_chk)

	var vol_lbl := Label.new()
	vol_lbl.text = Strings.t("settings_volume")
	vbox.add_child(vol_lbl)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = Settings.volume
	vol_slider.value_changed.connect(
		func(v: float) -> void:
			Settings.set_volume(v)
			SaveStore.save_settings()
	)
	vbox.add_child(vol_slider)

	var rm_chk := CheckButton.new()
	rm_chk.text = Strings.t("settings_reduced_motion")
	rm_chk.button_pressed = Settings.reduced_motion
	rm_chk.toggled.connect(
		func(on: bool) -> void:
			Settings.set_reduced_motion(on)
			SaveStore.save_settings()
	)
	vbox.add_child(rm_chk)

	var hc_chk := CheckButton.new()
	hc_chk.text = Strings.t("settings_high_contrast")
	hc_chk.button_pressed = Settings.high_contrast
	hc_chk.toggled.connect(
		func(on: bool) -> void:
			Settings.set_high_contrast(on)
			SaveStore.save_settings()
	)
	vbox.add_child(hc_chk)

	var close_btn := Button.new()
	close_btn.text = Strings.t("btn_close")
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.pressed.connect(on_close)
	vbox.add_child(close_btn)

	return backdrop
