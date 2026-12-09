class_name BellButton
extends RigidBody2D

const PLUNGER_SIZE := Vector2(16.0, 44.0)

var rest_x: float = 1134.0
var rest_y: float = 650.0
var housing_x: float = 1150.0
var travel_max: float = 16.0
var spring_k: float = 20.0
var spring_c: float = 2.0
var lit: bool = false
var trigger_travel_px: float = 8.0


func setup(
	p_rest_x: float,
	p_y: float,
	p_travel_max: float,
	p_trigger_px: float,
	p_housing_x: float = 0.0,
) -> void:
	rest_x = p_rest_x
	rest_y = p_y
	travel_max = p_travel_max
	trigger_travel_px = p_trigger_px
	housing_x = p_housing_x if p_housing_x > 0.0 else (p_rest_x + p_travel_max)
	position = Vector2(rest_x, rest_y)

	mass = 0.4
	gravity_scale = 0.0
	lock_rotation = true
	can_sleep = false
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	spring_k = 40.0 * mass
	spring_c = 4.0 * mass

	var mat := PhysicsMaterial.new()
	mat.friction = 0.2
	mat.bounce = 0.1
	physics_material_override = mat

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = PLUNGER_SIZE
	col.shape = rect
	add_child(col)


func travel() -> float:
	return position.x - rest_x


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var xf: Transform2D = state.transform
	var vel: Vector2 = state.linear_velocity
	xf.origin.y = rest_y
	vel.y = 0.0
	state.angular_velocity = 0.0

	if xf.origin.x < rest_x:
		xf.origin.x = rest_x
		if vel.x < 0.0:
			vel.x = 0.0
	elif xf.origin.x > rest_x + travel_max:
		xf.origin.x = rest_x + travel_max
		if vel.x > 0.0:
			vel.x = 0.0

	state.transform = xf
	state.linear_velocity = vel

	var dx: float = xf.origin.x - rest_x
	var force_x: float = -spring_k * dx - spring_c * vel.x
	if dx <= 0.0005 and absf(vel.x) < 0.01:
		force_x = 0.0
	state.apply_central_force(Vector2(force_x, 0.0))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var is_lit: bool = lit or travel() >= trigger_travel_px
	PartDrawer.draw_bell_plunger(
		self, rest_x - position.x, 0.0, 0.0, is_lit, housing_x - position.x
	)
