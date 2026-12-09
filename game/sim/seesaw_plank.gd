class_name SeesawPlank
extends RigidBody2D

const PIVOT_FRICTION_TORQUE: float = 82000.0


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var w: float = state.angular_velocity
	if absf(w) < 0.0001:
		return
	var decel: float = PIVOT_FRICTION_TORQUE * state.inverse_inertia * state.step
	if absf(w) <= decel:
		state.angular_velocity = 0.0
	else:
		state.angular_velocity = w - signf(w) * decel
