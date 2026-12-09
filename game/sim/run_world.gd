class_name RunWorld
extends Node2D

var level: LevelData = null
var bell_button: BellButton = null
var dynamic_bodies: Array[RigidBody2D] = []
var debug_draw_enabled: bool = false
var reduced_motion: bool = false
var bell_lit: bool = false
var bell_swing_rad: float = 0.0
var _swing_time: float = -1.0
var _ramp_segments: Array[Dictionary] = []
var _floor_y: float = 680.0


func build(p_level: LevelData, layout: LayoutData) -> void:
	level = p_level
	process_mode = Node.PROCESS_MODE_PAUSABLE
	dynamic_bodies.clear()
	_ramp_segments.clear()

	_build_fixtures()
	_build_parts(layout)


func _build_fixtures() -> void:
	var housing_x: float = 1150.0
	for fix: Dictionary in level.fixtures:
		if str(fix.get("type", "")) == "housing":
			housing_x = level.get_fixture_rect(fix).position.x
			break

	for fix: Dictionary in level.fixtures:
		var ftype: String = str(fix.get("type", ""))
		match ftype:
			"rail", "floor", "wall", "housing":
				var rect: Rect2 = level.get_fixture_rect(fix)
				if ftype == "floor":
					_floor_y = rect.position.y
				var sb := StaticBody2D.new()
				sb.name = str(fix.get("id", ftype))
				sb.position = rect.position + rect.size * 0.5
				var mat := PhysicsMaterial.new()
				mat.friction = 0.55
				mat.bounce = 0.05
				sb.physics_material_override = mat
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				rs.size = rect.size
				cs.shape = rs
				sb.add_child(cs)
				add_child(sb)
			"bell_button":
				var rx: float = float(fix.get("rest_x", 1134.0))
				var y: float = float(fix.get("y", 650.0))
				var tmax: float = float(fix.get("travel_max", 16.0))
				var trig: float = float(level.goal.get("travel_px", 8.0))
				bell_button = BellButton.new()
				bell_button.name = str(fix.get("id", "bell"))
				bell_button.z_index = 4
				bell_button.setup(rx, y, tmax, trig, housing_x)
				add_child(bell_button)


func _build_parts(layout: LayoutData) -> void:
	var ordered: Array[Dictionary] = layout.sorted_parts()
	var marble_idx: int = 0
	for part: Dictionary in ordered:
		var ptype: String = str(part.get("type", ""))
		var pos := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
		var flip: bool = bool(part.get("flip", false))

		match ptype:
			"marble", "steel_ball", "spool":
				var def: Dictionary = PartDefs.get_def(ptype)
				var body := RigidBody2D.new()
				body.name = str(part.get("id", ptype))
				body.position = pos
				body.mass = float(def["mass"])
				body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
				body.linear_damp = float(def["linear_damp"])
				body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
				body.angular_damp = 0.05
				body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
				body.can_sleep = true

				var mat := PhysicsMaterial.new()
				mat.friction = float(def["friction"])
				mat.bounce = float(def["bounce"])
				body.physics_material_override = mat

				var cs := CollisionShape2D.new()
				var circle := CircleShape2D.new()
				circle.radius = float(def["radius"])
				cs.shape = circle
				body.add_child(cs)

				var vis := _PartVisual.new()
				vis.part_type = ptype
				vis.marble_idx = marble_idx
				if ptype == "marble":
					marble_idx += 1
				body.add_child(vis)
				body.z_index = 5
				add_child(body)
				dynamic_bodies.append(body)

			"ramp":
				var angle: float = deg_to_rad(PartDefs.effective_rot_deg(part))
				var sb := StaticBody2D.new()
				sb.name = str(part.get("id", "ramp"))
				sb.position = pos
				sb.rotation = angle
				var def: Dictionary = PartDefs.get_def("ramp")
				var mat := PhysicsMaterial.new()
				mat.friction = float(def["friction"])
				mat.bounce = float(def["bounce"])
				sb.physics_material_override = mat

				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				rs.size = def["size"]
				cs.shape = rs
				sb.add_child(cs)

				var vis := _PartVisual.new()
				vis.part_type = "ramp"
				sb.add_child(vis)
				sb.z_index = 3
				add_child(sb)

				var half: float = PartDefs.RAMP_LENGTH * 0.5
				var xf := Transform2D(angle, pos)
				(
					_ramp_segments
					. append(
						{
							"a": xf * Vector2(-half, -PartDefs.RAMP_THICKNESS * 0.5),
							"b": xf * Vector2(half, -PartDefs.RAMP_THICKNESS * 0.5),
						}
					)
				)

			"seesaw":
				_build_seesaw(part, pos, flip)


func _build_seesaw(part: Dictionary, pos: Vector2, flip: bool) -> void:
	var pid: String = str(part.get("id", "seesaw"))
	var def: Dictionary = PartDefs.get_def("seesaw")

	# Stand body (triangle + base on layer 1)
	var stand := StaticBody2D.new()
	stand.name = pid + "_stand"
	stand.position = pos
	stand.collision_layer = 1
	stand.collision_mask = 0
	var stand_mat := PhysicsMaterial.new()
	stand_mat.friction = 0.7
	stand_mat.bounce = 0.0
	stand.physics_material_override = stand_mat

	var tri_cs := CollisionShape2D.new()
	var tri := ConvexPolygonShape2D.new()
	tri.points = PackedVector2Array(
		[
			Vector2(0.0, 0.0),
			Vector2(-PartDefs.SEESAW_STAND_W * 0.5, PartDefs.SEESAW_STAND_H),
			Vector2(PartDefs.SEESAW_STAND_W * 0.5, PartDefs.SEESAW_STAND_H),
		]
	)
	tri_cs.shape = tri
	stand.add_child(tri_cs)

	var base_cs := CollisionShape2D.new()
	var base_rect := RectangleShape2D.new()
	base_rect.size = Vector2(PartDefs.SEESAW_BASE_W, PartDefs.SEESAW_BASE_H)
	base_cs.shape = base_rect
	base_cs.position = Vector2(0.0, PartDefs.SEESAW_STAND_H + PartDefs.SEESAW_BASE_H * 0.5)
	stand.add_child(base_cs)

	var stand_vis := _PartVisual.new()
	stand_vis.part_type = "seesaw_stand"
	stand.add_child(stand_vis)
	stand.z_index = 3
	add_child(stand)

	# Separate stop posts body (layer 2) so PinJoint2D disable_collision doesn't bypass stops
	var stops := StaticBody2D.new()
	stops.name = pid + "_stops"
	stops.position = pos
	stops.collision_layer = 2
	stops.collision_mask = 0
	var stops_mat := PhysicsMaterial.new()
	stops_mat.friction = 0.7
	stops_mat.bounce = 0.0
	stops.physics_material_override = stops_mat

	var post_h: float = PartDefs.SEESAW_STAND_H - PartDefs.SEESAW_STOP_TOP_Y
	for side: float in [-1.0, 1.0]:
		var p_cs := CollisionShape2D.new()
		var p_rect := RectangleShape2D.new()
		p_rect.size = Vector2(PartDefs.SEESAW_STOP_W, post_h)
		p_cs.shape = p_rect
		p_cs.position = Vector2(
			side * PartDefs.SEESAW_STOP_X, PartDefs.SEESAW_STOP_TOP_Y + post_h * 0.5
		)
		stops.add_child(p_cs)
	add_child(stops)

	# Plank body (layer 1, collides with layer 1 + layer 2)
	var plank := SeesawPlank.new()
	plank.name = pid + "_plank"
	plank.position = pos
	plank.rotation = PartDefs.seesaw_initial_angle_rad(flip)
	plank.mass = float(def["mass"])
	plank.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	plank.angular_damp = 0.15
	plank.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	plank.collision_layer = 1
	plank.collision_mask = 3
	var plank_mat := PhysicsMaterial.new()
	plank_mat.friction = float(def["friction"])
	plank_mat.bounce = float(def["bounce"])
	plank.physics_material_override = plank_mat

	var plank_cs := CollisionShape2D.new()
	var plank_rect := RectangleShape2D.new()
	plank_rect.size = Vector2(PartDefs.SEESAW_PLANK_LEN, PartDefs.SEESAW_PLANK_THICK)
	plank_cs.shape = plank_rect
	plank.add_child(plank_cs)

	var lip_cs := CollisionShape2D.new()
	var lip_rect := RectangleShape2D.new()
	lip_rect.size = Vector2(PartDefs.SEESAW_LIP_W, PartDefs.SEESAW_LIP_H)
	lip_cs.shape = lip_rect
	var lip_dir: float = 1.0 if flip else -1.0
	lip_cs.position = Vector2(
		lip_dir * (PartDefs.SEESAW_PLANK_LEN * 0.5 - PartDefs.SEESAW_LIP_W * 0.5),
		-(PartDefs.SEESAW_PLANK_THICK * 0.5 + PartDefs.SEESAW_LIP_H * 0.5)
	)
	plank.add_child(lip_cs)

	var plank_vis := _PartVisual.new()
	plank_vis.part_type = "seesaw_plank"
	plank_vis.flip = flip
	plank.add_child(plank_vis)
	plank.z_index = 4
	add_child(plank)
	dynamic_bodies.append(plank)

	var joint := PinJoint2D.new()
	joint.name = pid + "_joint"
	joint.position = pos
	joint.node_a = NodePath("../" + stand.name)
	joint.node_b = NodePath("../" + plank.name)
	joint.disable_collision = true
	add_child(joint)


func trigger_bell_ring() -> void:
	bell_lit = true
	if bell_button != null:
		bell_button.lit = true
	if not reduced_motion:
		_swing_time = 0.0


func compute_state_hash() -> String:
	var parts_str: PackedStringArray = []
	for body: RigidBody2D in dynamic_bodies:
		var px: int = roundi(body.position.x * 100.0)
		var py: int = roundi(body.position.y * 100.0)
		var pr: int = roundi(body.rotation * 100.0)
		parts_str.append("%s:%d,%d,%d" % [body.name, px, py, pr])
	if bell_button != null:
		var bx: int = roundi(bell_button.position.x * 100.0)
		parts_str.append("bell:%d" % bx)
	return "|".join(parts_str).sha256_text().substr(0, 16)


func _process(delta: float) -> void:
	if _swing_time >= 0.0 and not reduced_motion:
		_swing_time += delta
		if _swing_time < 1.6:
			bell_swing_rad = sin(_swing_time * 22.0) * 0.35 * exp(-_swing_time * 2.5)
		else:
			bell_swing_rad = 0.0
			_swing_time = -1.0
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var is_lit: bool = (
		bell_lit or (bell_button != null and bell_button.travel() >= bell_button.trigger_travel_px)
	)
	PartDrawer.draw_bench_backdrop(self, level, false, bell_swing_rad, is_lit)
	_draw_contact_shadows()
	if debug_draw_enabled:
		_draw_debug_colliders()


func _draw_contact_shadows() -> void:
	for body: RigidBody2D in dynamic_bodies:
		var r: float = _body_radius(body)
		if r <= 0.0:
			continue
		var dist: float = _surface_distance_below(body.position, r)
		PartDrawer.draw_contact_shadow(self, body.position, r, dist)


func _body_radius(body: RigidBody2D) -> float:
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var cs: CollisionShape2D = child
			if cs.shape is CircleShape2D:
				return (cs.shape as CircleShape2D).radius
	return 0.0


func _surface_distance_below(pos: Vector2, radius: float) -> float:
	var best: float = _floor_y - (pos.y + radius)
	for seg: Dictionary in _ramp_segments:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var min_x: float = minf(a.x, b.x)
		var max_x: float = maxf(a.x, b.x)
		if pos.x >= min_x and pos.x <= max_x and absf(b.x - a.x) > 0.1:
			var t: float = (pos.x - a.x) / (b.x - a.x)
			var sy: float = lerpf(a.y, b.y, t)
			var d: float = sy - (pos.y + radius)
			if d >= -2.0 and d < best:
				best = maxf(0.0, d)
	return best


func _draw_debug_colliders() -> void:
	var col := Color(0.25, 0.95, 0.45, 0.85)
	for child: Node in get_children():
		if child is PhysicsBody2D:
			var pb: PhysicsBody2D = child
			for sub: Node in pb.get_children():
				if sub is CollisionShape2D:
					var cs: CollisionShape2D = sub
					var xf: Transform2D = pb.transform * cs.transform
					draw_set_transform_matrix(xf)
					if cs.shape is CircleShape2D:
						draw_arc(
							Vector2.ZERO, (cs.shape as CircleShape2D).radius, 0.0, TAU, 20, col, 1.5
						)
					elif cs.shape is RectangleShape2D:
						var sz: Vector2 = (cs.shape as RectangleShape2D).size
						draw_rect(Rect2(-sz * 0.5, sz), col, false, 1.5)
					elif cs.shape is ConvexPolygonShape2D:
						var pts: PackedVector2Array = (cs.shape as ConvexPolygonShape2D).points
						var closed := PackedVector2Array(pts)
						closed.append(pts[0])
						draw_polyline(closed, col, 1.5)
					draw_set_transform_matrix(Transform2D.IDENTITY)


class _PartVisual:
	extends Node2D

	var part_type: String = ""
	var flip: bool = false
	var marble_idx: int = 0

	func _draw() -> void:
		match part_type:
			"marble", "steel_ball", "spool", "ramp":
				PartDrawer.draw_part_transformed(
					self, part_type, Vector2.ZERO, 0.0, 1.0, flip, marble_idx, 1.0
				)
			"seesaw_stand":
				PartDrawer.draw_seesaw_stand(self, 1.0)
			"seesaw_plank":
				PartDrawer.draw_seesaw_plank(self, flip, 1.0)
