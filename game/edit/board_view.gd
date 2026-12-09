class_name BoardView
extends Node2D

var level: LevelData = null
var layout: LayoutData = null
var selected_id: String = ""
var ghost_part: Dictionary = {}
var ghost_legal: bool = true
var ghost_reason_key: String = ""
var hint_ghost_visible: bool = false
var debug_draw_enabled: bool = false
var is_running_mode: bool = false


func _process(_delta: float) -> void:
	if not is_running_mode:
		queue_redraw()


func _draw() -> void:
	if level == null or is_running_mode:
		return

	PartDrawer.draw_bench_backdrop(self, level, true, 0.0, false, Strings.t("fixture_keep_clear"))

	# Draw bell plunger at rest in Build mode
	var housing_x: float = 1150.0
	for fix: Dictionary in level.fixtures:
		if str(fix.get("type", "")) == "housing":
			housing_x = level.get_fixture_rect(fix).position.x
			break
	for fix: Dictionary in level.fixtures:
		if str(fix.get("type", "")) == "bell_button":
			var rx: float = float(fix.get("rest_x", 1134.0))
			var fy: float = float(fix.get("y", 650.0))
			PartDrawer.draw_bell_plunger(self, rx, rx, fy, false, housing_x)

	# Draw hint ghost outline if active
	if hint_ghost_visible and not level.hint_ghost.is_empty():
		_draw_hint_ghost(level.hint_ghost)

	# Draw placed parts in deterministic order
	if layout != null:
		var marble_idx: int = 0
		var ordered: Array[Dictionary] = layout.sorted_parts()
		for part: Dictionary in ordered:
			var ptype: String = str(part.get("type", ""))
			var pos := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
			var flip: bool = bool(part.get("flip", false))
			var rot_rad: float = 0.0
			if ptype == "ramp":
				rot_rad = deg_to_rad(PartDefs.effective_rot_deg(part))

			var idx: int = marble_idx
			if ptype == "marble":
				marble_idx += 1

			draw_set_transform(pos, rot_rad, Vector2.ONE)
			PartDrawer.draw_part_at_origin(self, ptype, flip, idx, 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			if str(part.get("id", "")) == selected_id:
				_draw_selection_ring(part)

	# Draw placement/move ghost
	if not ghost_part.is_empty():
		_draw_ghost(ghost_part, ghost_legal, ghost_reason_key)

	if debug_draw_enabled and layout != null:
		_draw_debug_footprints()


func _draw_hint_ghost(hg: Dictionary) -> void:
	var ptype: String = str(hg.get("type", ""))
	var pos := Vector2(float(hg.get("x", 0.0)), float(hg.get("y", 0.0)))
	var flip: bool = bool(hg.get("flip", false))
	var rot_rad: float = 0.0
	if ptype == "ramp":
		rot_rad = deg_to_rad(PartDefs.effective_rot_deg(hg))
	var tint := Color(1.0, 0.85, 0.35, 1.0)
	draw_set_transform(pos, rot_rad, Vector2.ONE)
	PartDrawer.draw_part_at_origin(self, ptype, flip, 0, 0.35, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	PartDrawer.draw_part_anchors(self, hg)


func _draw_selection_ring(part: Dictionary) -> void:
	var shapes: Array[Dictionary] = Footprint.get_part_shapes(part)
	var bb := Rect2()
	var first: bool = true
	for entry: Dictionary in shapes:
		var r: Rect2 = Footprint.shape_bounding_rect(entry)
		if first:
			bb = r
			first = false
		else:
			bb = bb.merge(r)
	var ring_col := Color(0.98, 0.80, 0.30, 0.95)
	draw_rect(bb.grow(7.0), ring_col, false, 2.5)
	PartDrawer.draw_part_anchors(self, part)


func _draw_ghost(part: Dictionary, legal: bool, reason_key: String) -> void:
	var ptype: String = str(part.get("type", ""))
	var pos := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
	var flip: bool = bool(part.get("flip", false))
	var rot_rad: float = 0.0
	if ptype == "ramp":
		rot_rad = deg_to_rad(PartDefs.effective_rot_deg(part))
	var tint := Color(0.45, 0.95, 0.55, 1.0) if legal else Color(0.98, 0.38, 0.35, 1.0)
	draw_set_transform(pos, rot_rad, Vector2.ONE)
	PartDrawer.draw_part_at_origin(self, ptype, flip, 0, 0.62, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	PartDrawer.draw_part_anchors(self, part)

	if not legal and not reason_key.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var text: String = Strings.t(reason_key)
			var text_pos: Vector2 = pos + Vector2(-80.0, -34.0)
			text_pos.x = clampf(text_pos.x, 12.0, level.board_size.x - 240.0)
			text_pos.y = clampf(text_pos.y, 48.0, level.board_size.y - 20.0)
			draw_rect(
				Rect2(text_pos - Vector2(6, 16), Vector2(230, 22)), Color(0.1, 0.06, 0.06, 0.85)
			)
			draw_string(
				font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.62, 0.58, 1.0)
			)


func _draw_debug_footprints() -> void:
	var col := Color(0.35, 0.85, 1.0, 0.8)
	for part: Dictionary in layout.parts:
		for entry: Dictionary in Footprint.get_part_shapes(part):
			var s: Shape2D = entry["shape"]
			var xf: Transform2D = entry["xform"]
			draw_set_transform_matrix(xf)
			if s is CircleShape2D:
				draw_arc(Vector2.ZERO, (s as CircleShape2D).radius, 0.0, TAU, 20, col, 1.5)
			elif s is RectangleShape2D:
				var sz: Vector2 = (s as RectangleShape2D).size
				draw_rect(Rect2(-sz * 0.5, sz), col, false, 1.5)
			elif s is ConvexPolygonShape2D:
				var pts: PackedVector2Array = (s as ConvexPolygonShape2D).points
				var closed := PackedVector2Array(pts)
				closed.append(pts[0])
				draw_polyline(closed, col, 1.5)
			draw_set_transform_matrix(Transform2D.IDENTITY)
