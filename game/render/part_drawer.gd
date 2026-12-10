class_name PartDrawer
extends RefCounted

const ART := {
	"marble_amber": preload("res://assets/art/marble_amber.webp"),
	"marble_teal": preload("res://assets/art/marble_teal.webp"),
	"marble_rose": preload("res://assets/art/marble_rose.webp"),
	"marble_cobalt": preload("res://assets/art/marble_cobalt.webp"),
	"steel_ball": preload("res://assets/art/steel_ball.webp"),
	"spool": preload("res://assets/art/spool.webp"),
	"domino": preload("res://assets/art/polite_chain/domino.webp"),
	"motor_belt": preload("res://assets/art/polite_chain/motor_belt.webp"),
	"ramp": preload("res://assets/art/ramp.webp"),
	"seesaw_stand": preload("res://assets/art/seesaw_stand.webp"),
	"seesaw_plank": preload("res://assets/art/seesaw_plank.webp"),
	"seesaw_plank_flipped": preload("res://assets/art/seesaw_plank_flipped.webp"),
	"bell_dome_idle": preload("res://assets/art/bell_dome_idle.webp"),
	"bell_dome_lit": preload("res://assets/art/bell_dome_lit.webp"),
	"bell_plunger_idle": preload("res://assets/art/bell_plunger_idle.webp"),
	"bell_plunger_lit": preload("res://assets/art/bell_plunger_lit.webp"),
}
const ART_BACKDROP: Texture2D = preload("res://assets/art/bench_backdrop.webp")
const ART_BACKDROP_DELIVERY: Texture2D = preload("res://assets/art/special_delivery/backdrop.webp")
const DELIVERY_ART := {
	"spring_pad": preload("res://assets/art/special_delivery/spring_pad.webp"),
	"target_marble": preload("res://assets/art/special_delivery/target_marble.webp"),
	"delivery_cup": preload("res://assets/art/special_delivery/delivery_cup.webp"),
}
const DELIVERY_META := {
	"spring_pad": [152, 38, 76, 19],
	"target_marble": [44, 44, 22, 22],
	"delivery_cup": [240, 184, 120, 92]
}
const ART_META: Dictionary = {
	"marble_amber": [64, 64, 32, 32],
	"marble_teal": [64, 64, 32, 32],
	"marble_rose": [64, 64, 32, 32],
	"marble_cobalt": [64, 64, 32, 32],
	"steel_ball": [64, 64, 32, 32],
	"spool": [96, 96, 48, 48],
	"ramp": [464, 48, 232, 24],
	"seesaw_stand": [540, 180, 270, 20],
	"seesaw_plank": [512, 80, 256, 52],
	"seesaw_plank_flipped": [512, 80, 256, 52],
	"bell_plunger_idle": [96, 112, 32, 56],
	"bell_plunger_lit": [96, 112, 32, 56],
	"bell_dome_idle": [160, 160, 80, 128],
	"bell_dome_lit": [160, 160, 80, 128],
	"domino": [48, 200, 24, 100],
	"motor_belt": [352, 44, 176, 22]
}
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
	delivery_cradle_label: String = "",
) -> void:
	var w: float = level.board_size.x
	var h: float = level.board_size.y

	canvas.draw_texture_rect(
		(
			ART_BACKDROP_DELIVERY
			if level.level_id in ["special_delivery", "polite_chain", "free_build"]
			else ART_BACKDROP
		),
		Rect2(0.0, 0.0, w, h),
		false
	)
	if is_edit:
		canvas.draw_rect(level.build_rect, Color(0.85, 0.65, 0.35, 0.18), false, 1.5)
		if level.target_start_rect.size.x > 0.0:
			_draw_delivery_start_zone(canvas, level.target_start_rect, delivery_cradle_label)

	# Fixtures
	for fix: Dictionary in level.fixtures:
		var ftype: String = str(fix.get("type", ""))
		var frect: Rect2 = level.get_fixture_rect(fix)
		match ftype:
			"rail":
				pass
			"floor", "wall":
				pass
			"housing":
				_draw_housing_art(canvas, frect, bell_swing_rad, bell_lit)
			"receiver":
				canvas.draw_texture_rect(DELIVERY_ART["delivery_cup"], frect, false)
			"delivery_guard":
				_draw_delivery_guard(canvas, frect)
			"chain_guard":
				_draw_chain_guard(canvas, frect)
			"end_switch":
				_draw_chain_switch(canvas, frect)
			"spill_tray":
				_draw_spill_tray(canvas, frect)
			"no_build":
				if is_edit:
					_draw_no_build_zone(canvas, frect, keep_clear_label)


static func _draw_delivery_guard(canvas: CanvasItem, rect: Rect2) -> void:
	# Visible solid flight baffle; footprint matches the fixed collider rectangle.
	canvas.draw_rect(rect, Color(0.22, 0.26, 0.29, 1.0))
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 5.0)), Color(0.82, 0.68, 0.40, 1.0))
	canvas.draw_line(
		Vector2(rect.position.x + 4.0, rect.position.y + 10.0),
		Vector2(rect.position.x + 4.0, rect.end.y - 8.0),
		Color(0.56, 0.61, 0.64, 0.85),
		1.5
	)
	for y: float in [rect.position.y + 14.0, rect.end.y - 14.0]:
		canvas.draw_circle(Vector2(rect.get_center().x, y), 3.0, COL_BRASS)


static func _draw_delivery_start_zone(canvas: CanvasItem, rect: Rect2, label: String) -> void:
	canvas.draw_rect(rect, Color(0.92, 0.66, 0.28, 0.055))
	canvas.draw_rect(rect, Color(0.96, 0.72, 0.34, 0.72), false, 2.0)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		canvas.draw_string(
			font,
			rect.position + Vector2(10.0, 20.0),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(1.0, 0.82, 0.53, 0.92)
		)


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


static func _draw_housing_art(canvas: CanvasItem, rect: Rect2, swing_rad: float, lit: bool) -> void:
	canvas.draw_rect(rect, Color(0.55, 0.58, 0.62, 1.0), false, 2.0)
	var pivot: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y - 4.0)
	canvas.draw_set_transform(pivot, swing_rad, Vector2.ONE)
	_draw_art(canvas, "bell_dome_lit" if lit else "bell_dome_idle", 1.0, Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
	housing_x: float = 1150.0
) -> void:
	var shaft_w: float = maxf(4.0, housing_x + 2.0 - current_x)
	canvas.draw_rect(Rect2(current_x, y - 6.0, shaft_w, 12.0), COL_ALU_DARK)
	canvas.draw_line(
		Vector2(rest_x - 8.0, y - 28.0),
		Vector2(rest_x - 8.0, y - 23.0),
		Color(0.9, 0.8, 0.6, 0.6),
		1.5
	)
	canvas.draw_set_transform(Vector2(current_x, y), 0.0, Vector2.ONE)
	_draw_art(canvas, "bell_plunger_lit" if lit else "bell_plunger_idle", 1.0, Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_contact_shadow(
	canvas: CanvasItem,
	radius: float,
	surface_point: Vector2,
	surface_normal: Vector2,
	dist_to_surface: float,
) -> void:
	if dist_to_surface < 0.0 or dist_to_surface > 60.0:
		return
	var factor: float = 1.0 - (dist_to_surface / 60.0)
	var rx: float = radius * (0.95 * factor + 0.25)
	var ry: float = maxf(1.5, radius * 0.22 * factor)
	var normal: Vector2 = surface_normal.normalized()
	var tangent: Vector2 = Vector2(-normal.y, normal.x)
	# Project the actor center onto its supporting surface, then keep the shadow
	# tangent-aligned so ramp and moving-plank shadows follow their contact face.
	var center: Vector2 = surface_point
	var outer_pts := PackedVector2Array()
	for i: int in range(32):
		var a: float = float(i) * TAU / 32.0
		outer_pts.append(center + tangent * (cos(a) * rx * 1.22) + normal * (sin(a) * ry * 1.35))
	canvas.draw_colored_polygon(outer_pts, Color(0.015, 0.02, 0.025, 0.12 * factor))
	var core_pts := PackedVector2Array()
	for i: int in range(32):
		var a: float = float(i) * TAU / 32.0
		core_pts.append(center + tangent * (cos(a) * rx) + normal * (sin(a) * ry))
	canvas.draw_colored_polygon(core_pts, Color(0.01, 0.015, 0.02, 0.32 * factor))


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
	var art_name: String = ""
	match part_type:
		"target_marble":
			art_name = "target_marble"
		"marble":
			art_name = ["marble_amber", "marble_teal", "marble_rose", "marble_cobalt"][posmod(
				marble_idx, 4
			)]
		"steel_ball", "spool", "ramp", "domino", "motor_belt":
			art_name = part_type
		"spring_pad":
			art_name = "spring_pad"
		"seesaw":
			_draw_art(canvas, "seesaw_stand", alpha, tint)
			canvas.draw_set_transform_matrix(
				base_xf * Transform2D(PartDefs.seesaw_initial_angle_rad(flip), Vector2.ZERO)
			)
			_draw_art(canvas, "seesaw_plank_flipped" if flip else "seesaw_plank", alpha, tint)
	if not art_name.is_empty():
		if DELIVERY_ART.has(art_name):
			_draw_delivery_art(canvas, art_name, alpha, tint)
			if part_type == "spring_pad":
				_draw_spring_direction(canvas, alpha, tint)
		else:
			_draw_art(canvas, art_name, alpha, tint)
		if part_type == "target_marble":
			_draw_target_mark(canvas, alpha)
		elif part_type == "motor_belt":
			_draw_motor_belt_arrows(canvas, flip, alpha)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	return


static func _draw_motor_belt_arrows(canvas: CanvasItem, flip: bool, alpha: float) -> void:
	var dir: float = -1.0 if flip else 1.0
	for x: float in [-46.0, 0.0, 46.0]:
		var start := Vector2(x - dir * 8.0, 0.0)
		var tip := Vector2(x + dir * 8.0, 0.0)
		canvas.draw_line(start, tip, Color(0.96, 0.66, 0.24, alpha), 2.2)
		canvas.draw_line(tip, tip - Vector2(dir * 5.0, 4.0), Color(0.96, 0.66, 0.24, alpha), 2.0)
		canvas.draw_line(tip, tip - Vector2(dir * 5.0, -4.0), Color(0.96, 0.66, 0.24, alpha), 2.0)


static func _draw_chain_guard(canvas: CanvasItem, rect: Rect2) -> void:
	# Protective steel shroud around the end switch; drawn rect equals its static collider.
	canvas.draw_rect(rect, Color(0.18, 0.22, 0.24, 1.0))
	canvas.draw_rect(
		Rect2(rect.position, Vector2(rect.size.x, minf(3.0, rect.size.y))),
		Color(0.82, 0.66, 0.38, 1.0)
	)
	if rect.size.x >= 30.0:
		for x: float in [rect.position.x + 8.0, rect.end.x - 8.0]:
			canvas.draw_circle(Vector2(x, rect.get_center().y), 2.5, COL_BRASS)
	else:
		canvas.draw_line(
			Vector2(rect.get_center().x, rect.position.y + 4.0),
			Vector2(rect.get_center().x, rect.end.y - 4.0),
			Color(0.55, 0.61, 0.63, 0.9),
			1.5
		)


static func _draw_chain_switch(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color(0.12, 0.15, 0.15, 1.0))
	canvas.draw_rect(
		Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)),
		Color(0.42, 0.46, 0.43, 1.0)
	)
	canvas.draw_rect(
		Rect2(rect.position + Vector2(8, 7), Vector2(rect.size.x - 16, 7)),
		Color(0.88, 0.58, 0.20, 1.0)
	)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		canvas.draw_string(
			font,
			rect.position + Vector2(8, rect.size.y - 8),
			"END",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Color(0.12, 0.12, 0.10, 1.0)
		)


static func _draw_spill_tray(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color(0.23, 0.11, 0.08, 0.68))
	canvas.draw_rect(rect, Color(0.75, 0.29, 0.16, 0.9), false, 4.0)
	canvas.draw_line(
		rect.position + Vector2(8, 8), rect.end - Vector2(8, 8), Color(0.89, 0.46, 0.29, 0.5), 2.0
	)
	canvas.draw_line(
		Vector2(rect.end.x - 8, rect.position.y + 8),
		Vector2(rect.position.x + 8, rect.end.y - 8),
		Color(0.89, 0.46, 0.29, 0.5),
		2.0
	)


static func _draw_spring_pad(canvas: CanvasItem, alpha: float, tint: Color) -> void:
	var body := Color(0.29, 0.34, 0.36, alpha) * tint
	var face := Color(0.92, 0.56, 0.19, alpha) * tint
	canvas.draw_rect(Rect2(-38, -9, 76, 18), body)
	canvas.draw_rect(Rect2(-34, -6, 68, 5), face)
	canvas.draw_rect(Rect2(-38, -9, 76, 18), Color(0.07, 0.09, 0.10, alpha), false, 2)
	for x: float in [-23.0, -8.0, 8.0, 23.0]:
		canvas.draw_line(Vector2(x, 5), Vector2(x, -2), Color(0.96, 0.80, 0.51, alpha), 2.0)
	canvas.draw_line(Vector2(-29, -8), Vector2(29, -8), Color(0.88, 0.93, 0.94, alpha * 0.8), 1.4)
	# The launch face is the upper edge; this arrow shares the physics normal (local UP).
	var arrow := Color(1.0, 0.86, 0.48, alpha * 0.96)
	canvas.draw_line(Vector2(0, -3), Vector2(0, -18), arrow, 2.4)
	canvas.draw_line(Vector2(0, -18), Vector2(-5, -12), arrow, 2.0)
	canvas.draw_line(Vector2(0, -18), Vector2(5, -12), arrow, 2.0)


static func _draw_spring_direction(canvas: CanvasItem, alpha: float, tint: Color) -> void:
	# Draw over the dedicated sprite so tray, ghost, placed, and running parts share the same face cue.
	var outline := Color(0.08, 0.10, 0.11, alpha)
	var arrow := Color(1.0, 0.76, 0.28, alpha) * tint
	canvas.draw_line(Vector2(0, -5), Vector2(0, -22), outline, 5.0)
	canvas.draw_line(Vector2(0, -22), Vector2(-6, -15), outline, 5.0)
	canvas.draw_line(Vector2(0, -22), Vector2(6, -15), outline, 5.0)
	canvas.draw_line(Vector2(0, -5), Vector2(0, -22), arrow, 2.5)
	canvas.draw_line(Vector2(0, -22), Vector2(-6, -15), arrow, 2.5)
	canvas.draw_line(Vector2(0, -22), Vector2(6, -15), arrow, 2.5)


static func _draw_target_mark(canvas: CanvasItem, alpha: float) -> void:
	var badge := Color(0.92, 0.76, 0.30, alpha)
	canvas.draw_circle(Vector2(5.0, 5.0), 5.8, Color(0.07, 0.12, 0.13, alpha))
	canvas.draw_circle(Vector2(5.0, 5.0), 4.5, badge)
	canvas.draw_line(Vector2(2.2, 5.0), Vector2(7.8, 5.0), Color(0.16, 0.13, 0.08, alpha), 1.2)
	canvas.draw_line(Vector2(5.0, 2.2), Vector2(5.0, 7.8), Color(0.16, 0.13, 0.08, alpha), 1.2)


static func _draw_receiver_art(canvas: CanvasItem, rect: Rect2) -> void:
	var metal := Color(0.47, 0.52, 0.55, 1.0)
	var inner := Color(0.12, 0.16, 0.17, 1.0)
	canvas.draw_rect(rect, Color(0.025, 0.035, 0.04, 0.35))
	canvas.draw_rect(Rect2(rect.position, Vector2(9, rect.size.y)), metal)
	canvas.draw_rect(
		Rect2(Vector2(rect.end.x - 9, rect.position.y), Vector2(9, rect.size.y)), metal
	)
	canvas.draw_rect(
		Rect2(Vector2(rect.position.x, rect.end.y - 9), Vector2(rect.size.x, 9)), metal
	)
	canvas.draw_rect(Rect2(rect.position + Vector2(9, 8), rect.size - Vector2(18, 17)), inner)
	canvas.draw_line(
		rect.position + Vector2(2, 2),
		Vector2(rect.end.x - 2, rect.position.y + 2),
		Color(0.88, 0.91, 0.91, 0.85),
		2
	)
	for x: float in [rect.position.x + 15, rect.end.x - 15]:
		canvas.draw_circle(Vector2(x, rect.position.y + 14), 2.5, Color(0.85, 0.69, 0.38, 1))


static func _draw_delivery_art(canvas: CanvasItem, name: String, alpha: float, tint: Color) -> void:
	var meta: Array = DELIVERY_META[name]
	var sprite_size: Vector2 = Vector2(float(meta[0]), float(meta[1])) / 2.0
	var pivot: Vector2 = Vector2(float(meta[2]), float(meta[3])) / 2.0
	var modulation: Color = tint
	modulation.a *= alpha
	canvas.draw_texture_rect(DELIVERY_ART[name], Rect2(-pivot, sprite_size), false, modulation)


static func _draw_art(canvas: CanvasItem, name: String, alpha: float, tint: Color) -> void:
	var tex: Texture2D = ART[name]
	var meta: Array = ART_META[name]
	var size: Vector2 = Vector2(float(meta[0]), float(meta[1])) / 2.0
	var pivot: Vector2 = Vector2(float(meta[2]), float(meta[3])) / 2.0
	var modulation: Color = tint
	modulation.a *= alpha
	canvas.draw_texture_rect(tex, Rect2(-pivot, size), false, modulation)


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
	canvas: CanvasItem, alpha: float = 1.0, tint: Color = Color.WHITE
) -> void:
	_draw_art(canvas, "seesaw_stand", alpha, tint)


static func draw_seesaw_plank(
	canvas: CanvasItem, flip: bool, alpha: float = 1.0, tint: Color = Color.WHITE
) -> void:
	_draw_art(canvas, "seesaw_plank_flipped" if flip else "seesaw_plank", alpha, tint)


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
