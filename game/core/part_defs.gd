class_name PartDefs
extends RefCounted

const PART_TYPES: Array[String] = [
	"marble",
	"steel_ball",
	"ramp",
	"seesaw",
	"spool",
	"spring_pad",
	"target_marble",
	"domino",
	"motor_belt",
]

const MARBLE_RADIUS: float = 11.0
const STEEL_RADIUS: float = 13.0
const SPOOL_RADIUS: float = 20.0
const RAMP_LENGTH: float = 220.0
const RAMP_THICKNESS: float = 12.0
const SPRING_PAD_WIDTH: float = 76.0
const SPRING_PAD_HEIGHT: float = 18.0
const DOMINO_SIZE: Vector2 = Vector2(24.0, 100.0)
const MOTOR_BELT_SIZE: Vector2 = Vector2(176.0, 22.0)

const SEESAW_PLANK_LEN: float = 240.0
const SEESAW_PLANK_THICK: float = 10.0
const SEESAW_STAND_H: float = 60.0
const SEESAW_STAND_W: float = 50.0
const SEESAW_BASE_W: float = 250.0
const SEESAW_BASE_H: float = 8.0
const SEESAW_STOP_X: float = 112.0
const SEESAW_STOP_W: float = 8.0
const SEESAW_STOP_TOP_Y: float = 34.0
const SEESAW_TILT_DEG: float = 15.0
const SEESAW_LIP_W: float = 6.0
const SEESAW_LIP_H: float = 16.0

const MARBLE_COLORS: Array[Color] = [
	Color(0.92, 0.62, 0.20, 0.88),
	Color(0.22, 0.72, 0.68, 0.88),
	Color(0.84, 0.34, 0.44, 0.88),
	Color(0.28, 0.52, 0.86, 0.88),
]


static func is_known_type(part_type: String) -> bool:
	return PART_TYPES.has(part_type)


static func get_def(part_type: String) -> Dictionary:
	match part_type:
		"marble":
			return {
				"type": "marble",
				"name_key": "part_marble",
				"body": "dynamic_circle",
				"radius": MARBLE_RADIUS,
				"mass": 1.0,
				"friction": 0.35,
				"bounce": 0.15,
				"linear_damp": 0.05,
				"can_rotate": false,
				"can_flip": false,
			}
		"target_marble":
			var target: Dictionary = get_def("marble")
			target["type"] = "target_marble"
			target["name_key"] = "part_target_marble"
			return target
		"steel_ball":
			return {
				"type": "steel_ball",
				"name_key": "part_steel_ball",
				"body": "dynamic_circle",
				"radius": STEEL_RADIUS,
				"mass": 4.0,
				"friction": 0.25,
				"bounce": 0.05,
				"linear_damp": 0.05,
				"can_rotate": false,
				"can_flip": false,
			}
		"spool":
			return {
				"type": "spool",
				"name_key": "part_spool",
				"body": "dynamic_circle",
				"radius": SPOOL_RADIUS,
				"mass": 0.8,
				"friction": 0.9,
				"bounce": 0.05,
				"linear_damp": 0.05,
				"can_rotate": false,
				"can_flip": false,
			}
		"ramp":
			return {
				"type": "ramp",
				"name_key": "part_ramp",
				"body": "static_rect",
				"size": Vector2(RAMP_LENGTH, RAMP_THICKNESS),
				"friction": 0.6,
				"bounce": 0.0,
				"can_rotate": true,
				"can_flip": true,
			}
		"spring_pad":
			return {
				"type": "spring_pad",
				"name_key": "part_spring_pad",
				"body": "spring_pad",
				"size": Vector2(SPRING_PAD_WIDTH, SPRING_PAD_HEIGHT),
				"friction": 0.7,
				"bounce": 0.0,
				"can_rotate": true,
				"can_flip": false,
			}
		"domino":
			return {
				"type": "domino",
				"name_key": "part_domino",
				"body": "dynamic_rect",
				"size": DOMINO_SIZE,
				"mass": 0.72,
				"friction": 0.82,
				"bounce": 0.02,
				"linear_damp": 0.03,
				"can_rotate": true,
				"can_flip": false,
			}
		"motor_belt":
			return {
				"type": "motor_belt",
				"name_key": "part_motor_belt",
				"body": "motor_belt",
				"size": MOTOR_BELT_SIZE,
				"friction": 0.95,
				"bounce": 0.0,
				"can_rotate": true,
				"can_flip": true,
			}
		"seesaw":
			return {
				"type": "seesaw",
				"name_key": "part_seesaw",
				"body": "seesaw",
				"mass": 2.0,
				"friction": 0.7,
				"bounce": 0.0,
				"can_rotate": false,
				"can_flip": true,
			}
		_:
			return {}


static func can_rotate(part_type: String) -> bool:
	var def: Dictionary = get_def(part_type)
	return bool(def.get("can_rotate", false))


static func can_flip(part_type: String) -> bool:
	var def: Dictionary = get_def(part_type)
	return bool(def.get("can_flip", false))


static func effective_rot_deg(part: Dictionary) -> float:
	var rot: float = float(part.get("rot", 0.0))
	var flip: bool = bool(part.get("flip", false))
	var ptype: String = str(part.get("type", ""))
	if ptype == "ramp" and flip:
		return -rot
	return rot


static func seesaw_initial_angle_rad(flip: bool) -> float:
	var deg: float = SEESAW_TILT_DEG if flip else -SEESAW_TILT_DEG
	return deg_to_rad(deg)


static func marble_color_for_index(idx: int) -> Color:
	return MARBLE_COLORS[posmod(idx, MARBLE_COLORS.size())]
