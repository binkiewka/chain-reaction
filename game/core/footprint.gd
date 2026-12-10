class_name Footprint
extends RefCounted

const INSET_PX: float = 1.0


static func get_part_shapes(part: Dictionary) -> Array[Dictionary]:
	var ptype: String = str(part.get("type", ""))
	var pos: Vector2 = Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
	var flip: bool = bool(part.get("flip", false))
	var out: Array[Dictionary] = []

	match ptype:
		"marble", "target_marble", "steel_ball", "spool":
			var def: Dictionary = PartDefs.get_def(ptype)
			var r: float = maxf(1.0, float(def["radius"]) - INSET_PX)
			var circle := CircleShape2D.new()
			circle.radius = r
			out.append({"shape": circle, "xform": Transform2D(0.0, pos), "bounds_r": r})
		"ramp":
			var angle: float = deg_to_rad(PartDefs.effective_rot_deg(part))
			var rect := RectangleShape2D.new()
			rect.size = Vector2(
				PartDefs.RAMP_LENGTH - INSET_PX * 2.0, PartDefs.RAMP_THICKNESS - INSET_PX * 2.0
			)
			out.append({"shape": rect, "xform": Transform2D(angle, pos)})
		"domino", "motor_belt":
			var def: Dictionary = PartDefs.get_def(ptype)
			var size: Vector2 = def["size"]
			var rect := RectangleShape2D.new()
			rect.size = size - Vector2(INSET_PX * 2.0, INSET_PX * 2.0)
			out.append(
				{"shape": rect, "xform": Transform2D(deg_to_rad(float(part.get("rot", 0.0))), pos)}
			)
		"spring_pad":
			var angle: float = deg_to_rad(float(part.get("rot", 0.0)))
			var rect := RectangleShape2D.new()
			rect.size = Vector2(
				PartDefs.SPRING_PAD_WIDTH - INSET_PX * 2.0,
				PartDefs.SPRING_PAD_HEIGHT - INSET_PX * 2.0
			)
			out.append({"shape": rect, "xform": Transform2D(angle, pos)})
		"seesaw":
			# Stand triangle
			var tri := ConvexPolygonShape2D.new()
			tri.points = PackedVector2Array(
				[
					Vector2(0.0, INSET_PX),
					Vector2(-PartDefs.SEESAW_STAND_W * 0.5 + INSET_PX, PartDefs.SEESAW_STAND_H),
					Vector2(PartDefs.SEESAW_STAND_W * 0.5 - INSET_PX, PartDefs.SEESAW_STAND_H),
				]
			)
			out.append({"shape": tri, "xform": Transform2D(0.0, pos)})

			# Base bar
			var base := RectangleShape2D.new()
			base.size = Vector2(
				PartDefs.SEESAW_BASE_W - INSET_PX * 2.0, PartDefs.SEESAW_BASE_H - INSET_PX * 2.0
			)
			var base_pos := (
				pos + Vector2(0.0, PartDefs.SEESAW_STAND_H + PartDefs.SEESAW_BASE_H * 0.5)
			)
			out.append({"shape": base, "xform": Transform2D(0.0, base_pos)})

			# Plank at initial angle
			var plank_angle: float = PartDefs.seesaw_initial_angle_rad(flip)
			var plank := RectangleShape2D.new()
			plank.size = Vector2(
				PartDefs.SEESAW_PLANK_LEN - INSET_PX * 2.0,
				PartDefs.SEESAW_PLANK_THICK - INSET_PX * 2.0
			)
			out.append({"shape": plank, "xform": Transform2D(plank_angle, pos)})

			# Low-end lip
			var lip := RectangleShape2D.new()
			lip.size = Vector2(PartDefs.SEESAW_LIP_W - INSET_PX, PartDefs.SEESAW_LIP_H - INSET_PX)
			var lip_dir: float = 1.0 if flip else -1.0
			var lip_local := Vector2(
				lip_dir * (PartDefs.SEESAW_PLANK_LEN * 0.5 - PartDefs.SEESAW_LIP_W * 0.5),
				-(PartDefs.SEESAW_PLANK_THICK * 0.5 + PartDefs.SEESAW_LIP_H * 0.5)
			)
			var lip_xform := Transform2D(plank_angle, pos) * Transform2D(0.0, lip_local)
			out.append({"shape": lip, "xform": lip_xform})
	return out


static func shape_bounding_rect(entry: Dictionary) -> Rect2:
	var shape: Shape2D = entry["shape"]
	var xform: Transform2D = entry["xform"]
	if shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		return Rect2(xform.origin - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size * 0.5
		var pts: Array[Vector2] = [
			xform * Vector2(-half.x, -half.y),
			xform * Vector2(half.x, -half.y),
			xform * Vector2(half.x, half.y),
			xform * Vector2(-half.x, half.y),
		]
		return _points_rect(pts)
	if shape is ConvexPolygonShape2D:
		var poly: PackedVector2Array = (shape as ConvexPolygonShape2D).points
		var pts: Array[Vector2] = []
		for p: Vector2 in poly:
			pts.append(xform * p)
		return _points_rect(pts)
	return Rect2(xform.origin, Vector2.ZERO)


static func _points_rect(pts: Array[Vector2]) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var min_p: Vector2 = pts[0]
	var max_p: Vector2 = pts[0]
	for p: Vector2 in pts:
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
	return Rect2(min_p, max_p - min_p)


static func check_part(
	part: Dictionary,
	level: LevelData,
	other_parts: Array[Dictionary],
) -> String:
	var shapes: Array[Dictionary] = get_part_shapes(part)
	if shapes.is_empty():
		return "err_unknown_part"

	# 1. Build rect bounds
	for entry: Dictionary in shapes:
		var bb: Rect2 = shape_bounding_rect(entry)
		if not level.build_rect.encloses(bb):
			return "err_out_of_bounds"

	# The marked parcel has a visible, level-authored loading cradle.
	if str(part.get("type", "")) == "target_marble" and level.target_start_rect.size.x > 0.0:
		var target_bounds: Rect2 = shape_bounding_rect(shapes[0])
		if not level.target_start_rect.encloses(target_bounds):
			return "err_target_start_zone"

	# 2. Fixtures (no_build and solid fixtures)
	for fix: Dictionary in level.fixtures:
		var frect: Rect2 = level.get_fixture_rect(fix)
		if frect.size.x <= 0.0 or frect.size.y <= 0.0:
			continue
		var fix_shape := RectangleShape2D.new()
		fix_shape.size = frect.size
		var fix_xform := Transform2D(0.0, frect.position + frect.size * 0.5)
		var ftype: String = str(fix.get("type", ""))
		if (
			ftype == "receiver"
			and ["marble", "target_marble", "steel_ball"].has(str(part.get("type", "")))
		):
			var receiver: Rect2 = level.get_fixture_rect(fix)
			var radius: float = float(
				PartDefs.get_def(str(part.get("type", ""))).get("radius", 0.0)
			)
			var inner := Rect2(
				receiver.position + Vector2(9.0 + radius, radius),
				Vector2(receiver.size.x - 18.0 - 2.0 * radius, receiver.size.y - 9.0 - 2.0 * radius)
			)
			var center := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
			if inner.encloses(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
				continue
		for entry: Dictionary in shapes:
			var s: Shape2D = entry["shape"]
			var xf: Transform2D = entry["xform"]
			if s.collide(xf, fix_shape, fix_xform):
				if ftype == "no_build":
					return "err_no_build_zone"
				return "err_overlap_fixture"

	# 3. Other parts
	var self_id: String = str(part.get("id", ""))
	for other: Dictionary in other_parts:
		if self_id != "" and str(other.get("id", "")) == self_id:
			continue
		var other_shapes: Array[Dictionary] = get_part_shapes(other)
		for e1: Dictionary in shapes:
			var s1: Shape2D = e1["shape"]
			var xf1: Transform2D = e1["xform"]
			for e2: Dictionary in other_shapes:
				var s2: Shape2D = e2["shape"]
				var xf2: Transform2D = e2["xform"]
				if s1.collide(xf1, s2, xf2):
					return "err_overlap_part"

	return ""


static func hit_test_point(part: Dictionary, pt: Vector2) -> bool:
	var pt_shape := CircleShape2D.new()
	pt_shape.radius = 12.0
	var pt_xform := Transform2D(0.0, pt)
	for entry: Dictionary in get_part_shapes(part):
		var s: Shape2D = entry["shape"]
		var xf: Transform2D = entry["xform"]
		if s.collide(xf, pt_shape, pt_xform):
			return true
	return false
