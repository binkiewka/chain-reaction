class_name PartDrawer
extends RefCounted

const COL_MAT_TOP := Color(0.16, 0.145, 0.13, 1.0)
const COL_MAT_BOT := Color(0.11, 0.105, 0.10, 1.0)
const COL_AMBER_GLOW := Color(0.88, 0.58, 0.22, 0.08)
const COL_ALU_LIGHT := Color(0.76, 0.79, 0.82, 1.0)
const COL_ALU_DARK := Color(0.48, 0.52, 0.56, 1.0)
const COL_WOOD := Color(0.72, 0.55, 0.34, 1.0)
const COL_WOOD_DARK := Color(0.46, 0.33, 0.19, 1.0)
const COL_BRASS := Color(0.86, 0.68, 0.28, 1.0)
const COL_BRASS_DARK := Color(0.55, 0.41, 0.15, 1.0)


static func draw_bench_backdrop(
	canvas: CanvasItem,
	level: LevelData,
	is_edit: bool,
	bell_swing_rad: float = 0.0,
	bell_lit: bool = false,
	keep_clear_label: String = "",
) -> void:
	var w: float = level.board_size.x
	var h: float = level.board_size.y

	# Rubber mat base + subtle top-left amber task light gradient
	var steps: int = 12
	for i: int in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var col: Color = COL_MAT_TOP.lerp(COL_MAT_BOT, t0)
		canvas.draw_rect(Rect2(0.0, t0 * h, w, (t1 - t0) * h + 1.0), col)

	# Warm top-left amber pool (subtle)
	canvas.draw_circle(Vector2(180.0, 90.0), 420.0, COL_AMBER_GLOW)

	# Subtle rubber mat grid lines
	var grid_col := Color(1.0, 0.92, 0.80, 0.035)
	for gx: int in range(40, int(w), 40):
		canvas.draw_line(Vector2(float(gx), 32.0), Vector2(float(gx), h - 20.0), grid_col, 1.0)
	for gy: int in range(60, int(h - 20.0), 40):
		canvas.draw_line(Vector2(0.0, float(gy)), Vector2(w, float(gy)), grid_col, 1.0)

	# Translucent scratched acrylic side margin strips
	var acrylic_col := Color(0.70, 0.78, 0.86, 0.07)
	canvas.draw_rect(Rect2(0.0, 32.0, 12.0, h - 52.0), acrylic_col)
	canvas.draw_rect(Rect2(w - 12.0, 32.0, 12.0, h - 52.0), acrylic_col)
	var scratch_col := Color(0.9, 0.95, 1.0, 0.10)
	for sy: int in range(80, int(h - 60.0), 110):
		canvas.draw_line(Vector2(2.0, float(sy)), Vector2(10.0, float(sy + 14)), scratch_col, 1.0)
		canvas.draw_line(
			Vector2(w - 10.0, float(sy + 20)), Vector2(w - 2.0, float(sy + 32)), scratch_col, 1.0
		)

	# Build rect border in edit mode
	if is_edit:
		canvas.draw_rect(level.build_rect, Color(0.85, 0.65, 0.35, 0.18), false, 1.5)

	# Fixtures
	for fix: Dictionary in level.fixtures:
		var ftype: String = str(fix.get("type", ""))
		var frect: Rect2 = level.get_fixture_rect(fix)
		match ftype:
			"rail":
				_draw_measuring_rail(canvas, frect)
			"floor":
				canvas.draw_rect(frect, Color(0.24, 0.21, 0.18, 1.0))
				canvas.draw_line(
					frect.position,
					Vector2(frect.end.x, frect.position.y),
					Color(0.45, 0.40, 0.34, 1.0),
					2.0
				)
			"wall":
				canvas.draw_rect(frect, Color(0.28, 0.30, 0.33, 1.0))
			"housing":
				_draw_bell_housing(canvas, frect, bell_swing_rad, bell_lit)
			"no_build":
				if is_edit:
					_draw_no_build_zone(canvas, frect, keep_clear_label)


static func _draw_measuring_rail(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, COL_ALU_DARK)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.55)), COL_ALU_LIGHT)
	canvas.draw_line(
		Vector2(rect.position.x, rect.end.y - 1.0),
		Vector2(rect.end.x, rect.end.y - 1.0),
		Color(0.22, 0.24, 0.26, 1.0),
		2.0
	)
	var tick_col := Color(0.18, 0.20, 0.22, 0.75)
	var max_x: int = int(rect.end.x)
	for x: int in range(0, max_x, 20):
		var tick_len: float = 12.0 if (x % 100 == 0) else 6.0
		canvas.draw_line(
			Vector2(float(x), rect.end.y),
			Vector2(float(x), rect.end.y - tick_len),
			tick_col,
			1.5 if (x % 100 == 0) else 1.0
		)


static func _draw_bell_housing(
	canvas: CanvasItem,
	rect: Rect2,
	swing_rad: float,
	bell_lit: bool,
) -> void:
	# Metal bracket box
	canvas.draw_rect(rect, Color(0.28, 0.30, 0.34, 1.0))
	canvas.draw_rect(rect, Color(0.55, 0.58, 0.62, 1.0), false, 2.0)
	# Rivets
	canvas.draw_circle(rect.position + Vector2(10.0, 10.0), 3.0, COL_ALU_LIGHT)
	canvas.draw_circle(rect.position + Vector2(rect.size.x - 10.0, 10.0), 3.0, COL_ALU_LIGHT)

	# Brass bell dome mounted above housing
	var dome_pivot := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y - 4.0)
	var dome_center := dome_pivot + Vector2(sin(swing_rad) * 14.0, -24.0)
	if bell_lit:
		canvas.draw_circle(dome_center, 34.0, Color(1.0, 0.82, 0.30, 0.28))
	var dome_col: Color = Color(0.98, 0.80, 0.34, 1.0) if bell_lit else COL_BRASS
	canvas.draw_circle(dome_center, 22.0, dome_col)
	canvas.draw_arc(dome_center, 22.0, 0.0, TAU, 24, COL_BRASS_DARK, 2.0)
	canvas.draw_circle(dome_center + Vector2(-6.0, -7.0), 5.0, Color(1.0, 0.96, 0.82, 0.7))
	# Striker hammer
	canvas.draw_line(dome_pivot, dome_center + Vector2(-18.0, 8.0), COL_ALU_LIGHT, 3.0)
	canvas.draw_circle(dome_center + Vector2(-18.0, 8.0), 5.0, COL_BRASS_DARK)


static func _draw_no_build_zone(
	canvas: CanvasItem,
	rect: Rect2,
	keep_clear_label: String = "",
) -> void:
	canvas.draw_rect(rect, Color(0.85, 0.32, 0.24, 0.08))
	canvas.draw_rect(rect, Color(0.88, 0.42, 0.32, 0.45), false, 1.5)
	var hatch_col := Color(0.90, 0.44, 0.32, 0.22)
	var step: float = 18.0
	var x: float = rect.position.x - rect.size.y
	while x < rect.end.x:
		var p1 := Vector2(maxf(x, rect.position.x), rect.position.y)
		var p2 := Vector2(minf(x + rect.size.y, rect.end.x), rect.end.y)
		if p1.x < rect.position.x + 0.1 and x < rect.position.x:
			p1.y = rect.position.y + (rect.position.x - x)
		if p2.x > rect.end.x - 0.1 and x + rect.size.y > rect.end.x:
			p2.y = rect.position.y + (rect.end.x - x)
		if p1.y <= rect.end.y and p2.y >= rect.position.y:
			canvas.draw_line(p1, p2, hatch_col, 1.5)
		x += step

	var font: Font = ThemeDB.fallback_font
	if font != null and not keep_clear_label.is_empty():
		canvas.draw_string(
			font,
			rect.position + Vector2(10.0, 22.0),
			keep_clear_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.96, 0.64, 0.56, 0.85)
		)


static func draw_bell_plunger(
	canvas: CanvasItem,
	rest_x: float,
	current_x: float,
	y: float,
	lit: bool,
	housing_x: float = 1150.0,
) -> void:
	# Shaft extending into housing
	var shaft_w: float = maxf(4.0, housing_x + 2.0 - current_x)
	canvas.draw_rect(Rect2(current_x, y - 6.0, shaft_w, 12.0), COL_ALU_DARK)
	# Plunger cap (16x44 centred at current_x, y)
	var cap_rect := Rect2(current_x - 8.0, y - 22.0, 16.0, 44.0)
	if lit:
		canvas.draw_rect(cap_rect.grow(5.0), Color(1.0, 0.85, 0.30, 0.38))
	var cap_col: Color = Color(1.0, 0.84, 0.36, 1.0) if lit else COL_BRASS
	canvas.draw_rect(cap_rect, cap_col)
	canvas.draw_rect(cap_rect, COL_BRASS_DARK, false, 2.0)
	# Rest tick marker
	canvas.draw_line(
		Vector2(rest_x - 8.0, y - 28.0),
		Vector2(rest_x - 8.0, y - 23.0),
		Color(0.9, 0.8, 0.6, 0.6),
		1.5
	)


static func draw_contact_shadow(
	canvas: CanvasItem,
	pos: Vector2,
	radius: float,
	dist_to_surface: float,
) -> void:
	if dist_to_surface < 0.0 or dist_to_surface > 60.0:
		return
	var factor: float = 1.0 - (dist_to_surface / 60.0)
	var rx: float = radius * (0.95 * factor + 0.25)
	var ry: float = maxf(2.0, radius * 0.26 * factor)
	var offset := Vector2(3.0, radius + dist_to_surface - 1.0)
	var center: Vector2 = pos + offset
	var pts := PackedVector2Array()
	for i: int in range(16):
		var a: float = float(i) * TAU / 16.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	canvas.draw_colored_polygon(pts, Color(0.02, 0.02, 0.02, 0.42 * factor))


static func draw_part_at_origin(
	canvas: CanvasItem,
	part_type: String,
	flip: bool = false,
	marble_idx: int = 0,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	draw_part_transformed(canvas, part_type, Vector2.ZERO, 0.0, 1.0, flip, marble_idx, alpha, tint)


static func draw_part_transformed(
	canvas: CanvasItem,
	part_type: String,
	pos: Vector2,
	rot_rad: float = 0.0,
	scale_f: float = 1.0,
	flip: bool = false,
	marble_idx: int = 0,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var base_xf := Transform2D(rot_rad, pos).scaled_local(Vector2(scale_f, scale_f))
	canvas.draw_set_transform_matrix(base_xf)
	match part_type:
		"marble":
			draw_marble(canvas, PartDefs.MARBLE_RADIUS, marble_idx, alpha, tint)
		"steel_ball":
			draw_steel_ball(canvas, PartDefs.STEEL_RADIUS, alpha, tint)
		"spool":
			draw_spool(canvas, PartDefs.SPOOL_RADIUS, alpha, tint)
		"ramp":
			draw_ramp(canvas, PartDefs.RAMP_LENGTH, PartDefs.RAMP_THICKNESS, alpha, tint)
		"seesaw":
			draw_seesaw_stand(canvas, alpha, tint)
			var angle: float = PartDefs.seesaw_initial_angle_rad(flip)
			canvas.draw_set_transform_matrix(base_xf * Transform2D(angle, Vector2.ZERO))
			draw_seesaw_plank(canvas, flip, alpha, tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw_marble(
	canvas: CanvasItem,
	radius: float,
	marble_idx: int,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var base: Color = PartDefs.marble_color_for_index(marble_idx) * tint
	base.a *= alpha
	canvas.draw_circle(Vector2.ZERO, radius, base)
	# Inner glass swirl & bright translucent core
	var inner := Color(
		minf(base.r + 0.25, 1.0), minf(base.g + 0.25, 1.0), minf(base.b + 0.25, 1.0), 0.55 * alpha
	)
	canvas.draw_circle(Vector2(-radius * 0.15, -radius * 0.15), radius * 0.55, inner)
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.45 * alpha), 1.5)
	canvas.draw_circle(
		Vector2(-radius * 0.38, -radius * 0.38), radius * 0.26, Color(1.0, 1.0, 1.0, 0.85 * alpha)
	)


static func draw_steel_ball(
	canvas: CanvasItem,
	radius: float,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var body_col: Color = Color(0.42, 0.46, 0.51, alpha) * tint
	canvas.draw_circle(Vector2.ZERO, radius, body_col)
	var mid_col: Color = Color(0.62, 0.67, 0.72, alpha) * tint
	canvas.draw_circle(Vector2(-radius * 0.18, -radius * 0.18), radius * 0.68, mid_col)
	# Crisp metallic rim + sharp specular highlight
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.18, 0.20, 0.23, alpha), 2.0)
	canvas.draw_circle(
		Vector2(-radius * 0.35, -radius * 0.35), radius * 0.22, Color(0.96, 0.98, 1.0, 0.95 * alpha)
	)
	canvas.draw_arc(
		Vector2(0.0, 0.0), radius * 0.72, 0.3, 1.4, 8, Color(0.85, 0.90, 0.96, 0.45 * alpha), 1.5
	)


static func draw_spool(
	canvas: CanvasItem,
	radius: float,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var flange: Color = COL_WOOD * tint
	flange.a = alpha
	var rim: Color = COL_WOOD_DARK * tint
	rim.a = alpha
	var thread: Color = Color(0.82, 0.46, 0.26, alpha) * tint

	canvas.draw_circle(Vector2.ZERO, radius, flange)
	canvas.draw_circle(Vector2.ZERO, radius * 0.68, thread)
	canvas.draw_circle(Vector2.ZERO, radius * 0.28, rim)
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, rim, 2.0)
	# Radial marks so rolling rotation is unmistakable
	var mark_col := Color(0.25, 0.16, 0.08, alpha)
	for i: int in range(4):
		var a: float = float(i) * PI * 0.5
		var p1 := Vector2(cos(a), sin(a)) * (radius * 0.34)
		var p2 := Vector2(cos(a), sin(a)) * (radius * 0.92)
		canvas.draw_line(p1, p2, mark_col, 2.5)


static func draw_ramp(
	canvas: CanvasItem,
	length: float,
	thickness: float,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var rect := Rect2(-length * 0.5, -thickness * 0.5, length, thickness)
	var body: Color = COL_ALU_LIGHT * tint
	body.a = alpha
	var edge: Color = COL_ALU_DARK * tint
	edge.a = alpha
	canvas.draw_rect(rect, body)
	canvas.draw_rect(
		Rect2(rect.position.x, rect.position.y, length, 3.0), Color(0.92, 0.95, 0.98, alpha)
	)
	canvas.draw_rect(rect, edge, false, 1.5)
	# Rivets near ends
	canvas.draw_circle(Vector2(-length * 0.5 + 10.0, 0.0), 2.2, edge)
	canvas.draw_circle(Vector2(length * 0.5 - 10.0, 0.0), 2.2, edge)


static func draw_seesaw_stand(
	canvas: CanvasItem,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var metal: Color = COL_ALU_DARK * tint
	metal.a = alpha
	var light: Color = COL_ALU_LIGHT * tint
	light.a = alpha
	var base_rect := Rect2(
		-PartDefs.SEESAW_BASE_W * 0.5,
		PartDefs.SEESAW_STAND_H,
		PartDefs.SEESAW_BASE_W,
		PartDefs.SEESAW_BASE_H
	)
	canvas.draw_rect(base_rect, metal)
	canvas.draw_rect(base_rect, Color(0.2, 0.22, 0.24, alpha), false, 1.5)

	# Stop posts at +/- SEESAW_STOP_X
	var post_h: float = PartDefs.SEESAW_STAND_H - PartDefs.SEESAW_STOP_TOP_Y
	for side: float in [-1.0, 1.0]:
		var px: float = side * PartDefs.SEESAW_STOP_X - PartDefs.SEESAW_STOP_W * 0.5
		var pr := Rect2(px, PartDefs.SEESAW_STOP_TOP_Y, PartDefs.SEESAW_STOP_W, post_h)
		canvas.draw_rect(pr, metal)
		canvas.draw_rect(
			Rect2(px - 1.0, PartDefs.SEESAW_STOP_TOP_Y, PartDefs.SEESAW_STOP_W + 2.0, 4.0),
			Color(0.82, 0.36, 0.24, alpha)
		)

	# Fulcrum triangle
	var tri := PackedVector2Array(
		[
			Vector2(0.0, 0.0),
			Vector2(-PartDefs.SEESAW_STAND_W * 0.5, PartDefs.SEESAW_STAND_H),
			Vector2(PartDefs.SEESAW_STAND_W * 0.5, PartDefs.SEESAW_STAND_H),
		]
	)
	canvas.draw_colored_polygon(tri, light)
	canvas.draw_polyline(
		PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.22, 0.24, 0.26, alpha), 1.5
	)


static func draw_seesaw_plank(
	canvas: CanvasItem,
	flip: bool,
	alpha: float = 1.0,
	tint: Color = Color.WHITE,
) -> void:
	var rect := Rect2(
		-PartDefs.SEESAW_PLANK_LEN * 0.5,
		-PartDefs.SEESAW_PLANK_THICK * 0.5,
		PartDefs.SEESAW_PLANK_LEN,
		PartDefs.SEESAW_PLANK_THICK
	)
	var wood: Color = COL_WOOD * tint
	wood.a = alpha
	var wood_dark: Color = COL_WOOD_DARK * tint
	wood_dark.a = alpha
	canvas.draw_rect(rect, wood)
	canvas.draw_rect(rect, wood_dark, false, 1.5)

	# Low-end lip
	var lip_dir: float = 1.0 if flip else -1.0
	var lip_x: float = lip_dir * (PartDefs.SEESAW_PLANK_LEN * 0.5 - PartDefs.SEESAW_LIP_W * 0.5)
	var lip_rect := Rect2(
		lip_x - PartDefs.SEESAW_LIP_W * 0.5,
		-(PartDefs.SEESAW_PLANK_THICK * 0.5 + PartDefs.SEESAW_LIP_H),
		PartDefs.SEESAW_LIP_W,
		PartDefs.SEESAW_LIP_H
	)
	canvas.draw_rect(lip_rect, COL_BRASS * Color(1, 1, 1, alpha))
	canvas.draw_rect(lip_rect, COL_BRASS_DARK * Color(1, 1, 1, alpha), false, 1.5)

	# Pivot pin
	canvas.draw_circle(Vector2.ZERO, 4.5, COL_ALU_DARK * Color(1, 1, 1, alpha))
	canvas.draw_circle(Vector2.ZERO, 2.0, COL_ALU_LIGHT * Color(1, 1, 1, alpha))


static func draw_part_anchors(canvas: CanvasItem, part: Dictionary) -> void:
	var ptype: String = str(part.get("type", ""))
	var pos := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
	var anchor_col := Color(0.98, 0.82, 0.36, 0.9)
	if ptype == "seesaw":
		canvas.draw_circle(pos, 5.0, anchor_col)
		canvas.draw_line(pos + Vector2(-9.0, 0.0), pos + Vector2(9.0, 0.0), anchor_col, 1.5)
		canvas.draw_line(pos + Vector2(0.0, -9.0), pos + Vector2(0.0, 9.0), anchor_col, 1.5)
	elif ptype == "ramp":
		var angle: float = deg_to_rad(PartDefs.effective_rot_deg(part))
		var half: float = PartDefs.RAMP_LENGTH * 0.5
		var top_y: float = -PartDefs.RAMP_THICKNESS * 0.5
		var xf := Transform2D(angle, pos)
		var p1: Vector2 = xf * Vector2(-half, top_y)
		var p2: Vector2 = xf * Vector2(half, top_y)
		canvas.draw_circle(p1, 4.0, anchor_col)
		canvas.draw_circle(p2, 4.0, anchor_col)
