class_name RunWorld
extends Node2D

const SPRING_IMPULSE_SPEED: float = 450.0
const SPRING_MIN_OUTWARD_SPEED: float = 220.0
const SPRING_COOLDOWN_TICKS: int = 18
const MOTOR_BELT_ACCEL: float = 70.0

var level: LevelData = null
var bell_button: BellButton = null
var dynamic_bodies: Array[RigidBody2D] = []
var debug_draw_enabled: bool = false
var reduced_motion: bool = false
var bell_lit: bool = false
var bell_swing_rad: float = 0.0
var receiver_rect: Rect2 = Rect2()
var receiver_sensor: Area2D = null
var chain_switch_rect: Rect2 = Rect2()
var spill_rect: Rect2 = Rect2()
var spring_activation_log: Array[Dictionary] = []
var motor_belt_activation_log: Array[Dictionary] = []
var _belt_logged_bodies: Dictionary = {}
var _swing_time: float = -1.0
var _ramp_segments: Array[Dictionary] = []
var _floor_y: float = 680.0
var _spring_pads: Array[Dictionary] = []
var _spring_cooldowns: Dictionary = {}
var _motor_belts: Array[Dictionary] = []
var _sim_tick: int = 0


func build(p_level: LevelData, layout: LayoutData) -> void:
	level = p_level
	process_mode = Node.PROCESS_MODE_PAUSABLE
	dynamic_bodies.clear()
	_ramp_segments.clear()
	_spring_pads.clear()
	_motor_belts.clear()
	_spring_cooldowns.clear()
	spring_activation_log.clear()
	motor_belt_activation_log.clear()
	_belt_logged_bodies.clear()
	_sim_tick = 0
	receiver_rect = Rect2()
	chain_switch_rect = Rect2()
	spill_rect = Rect2()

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
			"receiver":
				receiver_rect = Rect2(
					float(level.goal.get("sensor_x", 918.0)),
					float(level.goal.get("sensor_y", 122.0)),
					float(level.goal.get("sensor_w", 84.0)),
					float(level.goal.get("sensor_h", 48.0))
				)
				var cup: Rect2 = level.get_fixture_rect(fix)
				for wall_rect: Rect2 in [
					Rect2(cup.position, Vector2(9, cup.size.y)),
					Rect2(Vector2(cup.end.x - 9, cup.position.y), Vector2(9, cup.size.y)),
					Rect2(Vector2(cup.position.x, cup.end.y - 9), Vector2(cup.size.x, 9))
				]:
					var cup_body := StaticBody2D.new()
					cup_body.name = str(fix.get("id", "receiver"))
					cup_body.position = wall_rect.position + wall_rect.size * 0.5
					var cup_shape := CollisionShape2D.new()
					var cup_rect_shape := RectangleShape2D.new()
					cup_rect_shape.size = wall_rect.size
					cup_shape.shape = cup_rect_shape
					cup_body.add_child(cup_shape)
					add_child(cup_body)
				receiver_sensor = Area2D.new()
				receiver_sensor.name = "receiver_sensor"
				receiver_sensor.position = receiver_rect.position + receiver_rect.size * 0.5
				receiver_sensor.collision_layer = 0
				receiver_sensor.collision_mask = 1
				receiver_sensor.monitoring = true
				receiver_sensor.monitorable = false
				var sensor_shape := CollisionShape2D.new()
				var sensor_rect := RectangleShape2D.new()
				sensor_rect.size = receiver_rect.size
				sensor_shape.shape = sensor_rect
				receiver_sensor.add_child(sensor_shape)
				add_child(receiver_sensor)
			"rail", "floor", "wall", "housing", "delivery_guard", "chain_guard":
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
			"end_switch":
				chain_switch_rect = Rect2(
					float(level.goal.get("switch_x", 860.0)),
					float(level.goal.get("switch_y", 570.0)),
					float(level.goal.get("switch_w", 54.0)),
					float(level.goal.get("switch_h", 34.0))
				)
				var switch_base := StaticBody2D.new()
				switch_base.name = str(fix.get("id", "end_switch"))
				switch_base.position = level.get_fixture_rect(fix).get_center()
				var switch_shape := CollisionShape2D.new()
				var switch_rect_shape := RectangleShape2D.new()
				switch_rect_shape.size = level.get_fixture_rect(fix).size
				switch_shape.shape = switch_rect_shape
				switch_base.add_child(switch_shape)
				add_child(switch_base)
			"spill_tray":
				spill_rect = Rect2(
					float(level.goal.get("spill_x", 1040.0)),
					float(level.goal.get("spill_y", 600.0)),
					float(level.goal.get("spill_w", 140.0)),
					float(level.goal.get("spill_h", 75.0))
				)
				var tray := StaticBody2D.new()
				tray.name = str(fix.get("id", "spill_tray"))
				var tray_r: Rect2 = level.get_fixture_rect(fix)
				for wall_rect: Rect2 in [
					Rect2(tray_r.position, Vector2(8.0, tray_r.size.y)),
					Rect2(
						Vector2(tray_r.end.x - 8.0, tray_r.position.y), Vector2(8.0, tray_r.size.y)
					),
					Rect2(
						Vector2(tray_r.position.x, tray_r.end.y - 8.0), Vector2(tray_r.size.x, 8.0)
					)
				]:
					var tray_cs := CollisionShape2D.new()
					var tray_shape := RectangleShape2D.new()
					tray_shape.size = wall_rect.size
					tray_cs.shape = tray_shape
					tray_cs.position = wall_rect.get_center() - tray_r.get_center()
					tray.add_child(tray_cs)
				add_child(tray)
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
			"domino":
				var domino_def: Dictionary = PartDefs.get_def(ptype)
				var domino := RigidBody2D.new()
				domino.name = str(part.get("id", "domino"))
				domino.position = pos
				domino.rotation = deg_to_rad(float(part.get("rot", 0.0)))
				domino.mass = float(domino_def["mass"])
				domino.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
				domino.linear_damp = float(domino_def["linear_damp"])
				var domino_mat := PhysicsMaterial.new()
				domino_mat.friction = float(domino_def["friction"])
				domino_mat.bounce = float(domino_def["bounce"])
				domino.physics_material_override = domino_mat
				var domino_cs := CollisionShape2D.new()
				var domino_rect := RectangleShape2D.new()
				domino_rect.size = PartDefs.DOMINO_SIZE
				domino_cs.shape = domino_rect
				domino.add_child(domino_cs)
				var domino_vis := _PartVisual.new()
				domino_vis.part_type = "domino"
				domino.add_child(domino_vis)
				domino.z_index = 5
				add_child(domino)
				dynamic_bodies.append(domino)
			"motor_belt":
				var belt := StaticBody2D.new()
				belt.name = str(part.get("id", "motor_belt"))
				belt.position = pos
				belt.rotation = deg_to_rad(float(part.get("rot", 0.0)))
				var belt_shape := CollisionShape2D.new()
				var belt_rect := RectangleShape2D.new()
				belt_rect.size = PartDefs.MOTOR_BELT_SIZE
				belt_shape.shape = belt_rect
				belt.add_child(belt_shape)
				var belt_vis := _PartVisual.new()
				belt_vis.part_type = "motor_belt"
				belt_vis.flip = flip
				belt.add_child(belt_vis)
				belt.z_index = 3
				add_child(belt)
				_motor_belts.append({"body": belt, "direction": -1.0 if flip else 1.0})
			"marble", "target_marble", "steel_ball", "spool":
				var def: Dictionary = PartDefs.get_def(ptype)
				var body := RigidBody2D.new()
				body.name = str(part.get("id", ptype))
				body.position = pos
				body.set_meta("part_type", ptype)
				body.set_meta("part_mark", str(part.get("mark", "")))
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
				if ptype in ["marble", "target_marble"]:
					marble_idx += 1
				body.add_child(vis)
				body.z_index = 5
				add_child(body)
				dynamic_bodies.append(body)

			"spring_pad":
				var angle: float = deg_to_rad(float(part.get("rot", 0.0)))
				var pad := StaticBody2D.new()
				pad.name = str(part.get("id", "spring_pad"))
				pad.position = pos
				pad.rotation = angle
				var pad_shape := CollisionShape2D.new()
				var pad_rect := RectangleShape2D.new()
				pad_rect.size = Vector2(PartDefs.SPRING_PAD_WIDTH, PartDefs.SPRING_PAD_HEIGHT)
				pad_shape.shape = pad_rect
				pad.add_child(pad_shape)
				var pad_vis := _PartVisual.new()
				pad_vis.part_type = "spring_pad"
				pad.add_child(pad_vis)
				pad.z_index = 3
				add_child(pad)
				_spring_pads.append(
					{
						"body": pad,
						"normal": Vector2.UP.rotated(angle),
						"half_width": PartDefs.SPRING_PAD_WIDTH * 0.5
					}
				)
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


func _physics_process(_delta: float) -> void:
	_sim_tick += 1
	for belt_info: Dictionary in _motor_belts:
		var belt_body: StaticBody2D = belt_info["body"]
		var angle: float = belt_body.rotation
		var tangent: Vector2 = motor_belt_tangent(angle, bool(belt_info["direction"] < 0.0))
		var normal: Vector2 = Vector2.UP.rotated(angle)
		var face_center: Vector2 = belt_body.position + normal * PartDefs.MOTOR_BELT_SIZE.y * 0.5
		for candidate: RigidBody2D in dynamic_bodies:
			if motor_belt_supports(
				candidate.position,
				candidate.linear_velocity,
				face_center,
				normal,
				tangent,
				PartDefs.MOTOR_BELT_SIZE.x * 0.5,
				_body_support_radius(candidate, normal)
			):
				candidate.apply_central_force(tangent * candidate.mass * MOTOR_BELT_ACCEL)
				var log_key: int = candidate.get_instance_id()
				if not _belt_logged_bodies.has(log_key):
					_belt_logged_bodies[log_key] = true
					motor_belt_activation_log.append(
						{
							"tick": _sim_tick,
							"body_id": candidate.name,
							"direction": tangent,
							"velocity": candidate.linear_velocity
						}
					)

	for pad_info: Dictionary in _spring_pads:
		var pad_body: StaticBody2D = pad_info["body"]
		var normal: Vector2 = pad_info["normal"]
		var tangent: Vector2 = Vector2(-normal.y, normal.x)
		var face_center: Vector2 = pad_body.position + normal * (PartDefs.SPRING_PAD_HEIGHT * 0.5)
		for body: RigidBody2D in dynamic_bodies:
			var radius: float = _body_radius(body)
			var key: int = body.get_instance_id()
			if spring_contact_eligible(
				body.position,
				body.linear_velocity,
				face_center,
				normal,
				float(pad_info["half_width"]),
				radius,
				_sim_tick,
				int(_spring_cooldowns.get(key, -1))
			):
				var incoming: Vector2 = body.linear_velocity
				# Preserve the established kick unless a fast impact would otherwise
				# keep the body moving into the pad instead of away from its face.
				var normal_speed: float = incoming.dot(normal)
				var impulse_speed: float = maxf(
					SPRING_IMPULSE_SPEED, SPRING_MIN_OUTWARD_SPEED - normal_speed
				)
				var applied_impulse: Vector2 = normal * impulse_speed * body.mass
				body.apply_central_impulse(applied_impulse)
				var expected_outgoing: Vector2 = incoming + applied_impulse / body.mass
				_spring_cooldowns[key] = _sim_tick + SPRING_COOLDOWN_TICKS
				spring_activation_log.append(
					{
						"tick": _sim_tick,
						"body_id": body.name,
						"point": body.position,
						"incoming": incoming,
						"normal": normal,
						"impulse": applied_impulse,
						"expected_outgoing": expected_outgoing
					}
				)


static func motor_belt_tangent(angle: float, flipped: bool) -> Vector2:
	return Vector2.RIGHT.rotated(angle) * (-1.0 if flipped else 1.0)


static func motor_belt_supports(
	body_pos: Vector2,
	velocity: Vector2,
	face_center: Vector2,
	normal: Vector2,
	tangent: Vector2,
	half_width: float,
	radius: float
) -> bool:
	for v: float in [
		body_pos.x,
		body_pos.y,
		velocity.x,
		velocity.y,
		face_center.x,
		face_center.y,
		half_width,
		radius
	]:
		if is_nan(v) or is_inf(v):
			return false
	if (
		half_width <= 0.0
		or radius <= 0.0
		or normal.length_squared() < 0.5
		or tangent.length_squared() < 0.5
	):
		return false
	var n := normal.normalized()
	var t := tangent.normalized()
	var offset := body_pos - face_center
	var gap := offset.dot(n) - radius
	return (
		absf(gap) <= 5.0
		and absf(offset.dot(t)) <= half_width + radius
		and absf(velocity.dot(n)) < 180.0
	)


static func spring_contact_eligible(
	body_pos: Vector2,
	velocity: Vector2,
	face_center: Vector2,
	normal: Vector2,
	half_width: float,
	radius: float,
	tick: int,
	ready_tick: int
) -> bool:
	if radius <= 0.0 or half_width <= 0.0 or normal.length_squared() < 0.5 or tick < ready_tick:
		return false
	for value: float in [
		body_pos.x,
		body_pos.y,
		velocity.x,
		velocity.y,
		face_center.x,
		face_center.y,
		radius,
		half_width
	]:
		if is_nan(value) or is_inf(value):
			return false
	var n: Vector2 = normal.normalized()
	var tangent: Vector2 = Vector2(-n.y, n.x)
	var offset: Vector2 = body_pos - face_center
	return (
		absf(offset.dot(tangent)) <= half_width + radius * 0.35
		and offset.dot(n) >= radius - 3.0
		and offset.dot(n) <= radius + 5.0
		and velocity.dot(n) < -12.0
	)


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
		var support: Dictionary = _nearest_support(body.position, r, body)
		if support.is_empty():
			continue
		PartDrawer.draw_contact_shadow(
			self, r, support["point"], support["normal"], support["distance"]
		)


func chain_goal_state() -> Dictionary:
	var activated := false
	var spilled := false
	for body: RigidBody2D in dynamic_bodies:
		if (
			chain_switch_rect.size.x > 0.0
			and chain_switch_rect.size.y > 0.0
			and _body_overlaps_rect(body, chain_switch_rect)
			and body.linear_velocity.length_squared() > 25.0
		):
			activated = true
		if (
			spill_rect.size.x > 0.0
			and spill_rect.size.y > 0.0
			and _body_overlaps_rect(body, spill_rect)
		):
			spilled = true
	return {"switch": activated, "spill": spilled}


func _body_overlaps_rect(body: RigidBody2D, area: Rect2) -> bool:
	return body_shape_overlaps_rect(body, area)


static func body_shape_overlaps_rect(body: RigidBody2D, area: Rect2) -> bool:
	if body == null or area.size.x <= 0.0 or area.size.y <= 0.0:
		return false
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var collision := child as CollisionShape2D
			var shape: Shape2D = collision.shape
			var shape_xf: Transform2D = body.transform * collision.transform
			if shape is CircleShape2D:
				var closest: Vector2 = Vector2(
					clampf(shape_xf.origin.x, area.position.x, area.end.x),
					clampf(shape_xf.origin.y, area.position.y, area.end.y)
				)
				var radius: float = (shape as CircleShape2D).radius
				return shape_xf.origin.distance_squared_to(closest) <= radius * radius
			if shape is RectangleShape2D:
				var half: Vector2 = (shape as RectangleShape2D).size * 0.5
				var center_delta: Vector2 = shape_xf.origin - area.get_center()
				var x_axis: Vector2 = shape_xf.x.normalized()
				var y_axis: Vector2 = shape_xf.y.normalized()
				var area_half: Vector2 = area.size * 0.5
				var axes: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, x_axis, y_axis]
				for axis: Vector2 in axes:
					var distance: float = absf(center_delta.dot(axis))
					var body_radius: float = (
						half.x * absf(x_axis.dot(axis)) + half.y * absf(y_axis.dot(axis))
					)
					var area_radius: float = (
						area_half.x * absf(Vector2.RIGHT.dot(axis))
						+ area_half.y * absf(Vector2.DOWN.dot(axis))
					)
					if distance > body_radius + area_radius:
						return false
				return true
	return false


func _body_support_radius(body: RigidBody2D, normal: Vector2) -> float:
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var shape: Shape2D = (child as CollisionShape2D).shape
			if shape is CircleShape2D:
				return (shape as CircleShape2D).radius
			if shape is RectangleShape2D:
				var rect_size: Vector2 = (shape as RectangleShape2D).size
				var x_axis: Vector2 = Vector2.RIGHT.rotated(body.rotation)
				var y_axis: Vector2 = Vector2.DOWN.rotated(body.rotation)
				return (
					absf(x_axis.dot(normal)) * rect_size.x * 0.5
					+ absf(y_axis.dot(normal)) * rect_size.y * 0.5
				)
	return 0.0


func _body_radius(body: RigidBody2D) -> float:
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var cs: CollisionShape2D = child
			if cs.shape is CircleShape2D:
				return (cs.shape as CircleShape2D).radius
			if cs.shape is RectangleShape2D:
				return ((cs.shape as RectangleShape2D).size * 0.5).length()
	return 0.0


func _nearest_support(pos: Vector2, radius: float, exclude_body: RigidBody2D = null) -> Dictionary:
	var best: Dictionary = {}
	var floor_support: Dictionary = _segment_support(
		pos,
		radius,
		Vector2(pos.x - 10000.0, _floor_y),
		Vector2(pos.x + 10000.0, _floor_y),
		Vector2.UP,
		"floor"
	)
	best = floor_support

	for seg: Dictionary in _ramp_segments:
		var support: Dictionary = _segment_support(
			pos, radius, seg["a"], seg["b"], Vector2.ZERO, "ramp"
		)
		best = _prefer_support(best, support)

	# Use actual transformed top face of each moving seesaw plank collision shape.
	for body: RigidBody2D in dynamic_bodies:
		if body == exclude_body or not body.name.ends_with("_plank"):
			continue
		for child: Node in body.get_children():
			if child is CollisionShape2D and child.shape is RectangleShape2D:
				var cs: CollisionShape2D = child
				var half: Vector2 = (cs.shape as RectangleShape2D).size * 0.5
				var xf: Transform2D = body.transform * cs.transform
				var a: Vector2 = xf * Vector2(-half.x, -half.y)
				var b: Vector2 = xf * Vector2(half.x, -half.y)
				var n: Vector2 = (xf.basis_xform(Vector2.UP)).normalized()
				var support: Dictionary = _segment_support(pos, radius, a, b, n, "seesaw")
				best = _prefer_support(best, support)
	return best


static func _segment_support(
	pos: Vector2,
	radius: float,
	a: Vector2,
	b: Vector2,
	preferred_normal: Vector2,
	kind: String = "segment"
) -> Dictionary:
	var edge: Vector2 = b - a
	var length_sq: float = edge.length_squared()
	if length_sq <= 0.0001:
		return {}
	var raw_t: float = (pos - a).dot(edge) / length_sq
	var point: Vector2 = a + edge * clampf(raw_t, 0.0, 1.0)
	var face_normal: Vector2 = preferred_normal
	if face_normal.length_squared() < 0.5:
		face_normal = Vector2(edge.y, -edge.x).normalized()
		if face_normal.y > 0.0:
			face_normal = -face_normal
	else:
		face_normal = face_normal.normalized()
	var signed_gap: float
	var normal: Vector2
	if raw_t < 0.0 or raw_t > 1.0:
		# End contacts use radial distance, but only on the outward hemisphere.
		var radial: Vector2 = pos - point
		if radial.length_squared() < 0.0001 or radial.dot(face_normal) < -0.001:
			return {}
		normal = radial.normalized()
		signed_gap = radial.length() - radius
	else:
		normal = face_normal
		signed_gap = (pos - point).dot(normal) - radius
	if signed_gap < -2.0 or signed_gap > 60.0:
		return {}
	return {"point": point, "normal": normal, "distance": maxf(0.0, signed_gap), "kind": kind}


static func _prefer_support(current: Dictionary, candidate: Dictionary) -> Dictionary:
	if candidate.is_empty():
		return current
	if current.is_empty() or float(candidate["distance"]) < float(current["distance"]):
		return candidate
	return current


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
			"marble", "target_marble", "steel_ball", "spool", "ramp", "spring_pad", "domino", "motor_belt":
				PartDrawer.draw_part_transformed(
					self, part_type, Vector2.ZERO, 0.0, 1.0, flip, marble_idx, 1.0
				)
			"seesaw_stand":
				PartDrawer.draw_seesaw_stand(self, 1.0)
			"seesaw_plank":
				PartDrawer.draw_seesaw_plank(self, flip, 1.0)
