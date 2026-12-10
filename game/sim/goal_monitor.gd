class_name GoalMonitor
extends Node

signal goal_succeeded(tick: int)
signal timed_out(tick: int)

var tick_count: int = 0
var dwell_count: int = 0
var finished: bool = false
var active: bool = false

var _bell: BellButton = null
var _world: RunWorld = null
var _receiver_dwell: int = 0
var _travel_px: float = 8.0
var _dwell_ticks: int = 2
var _time_cap_ticks: int = 1800


func setup(level: LevelData, bell: BellButton, world: RunWorld = null) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_bell = bell
	_world = world
	_receiver_dwell = 0
	_travel_px = float(level.goal.get("travel_px", 8.0))
	_dwell_ticks = int(level.goal.get("dwell_ticks", 2))
	_time_cap_ticks = level.time_cap_ticks
	tick_count = 0
	dwell_count = 0
	finished = false
	active = true


func _physics_process(_delta: float) -> void:
	if not active or finished:
		return
	if _world != null and str(_world.level.goal.get("type", "")) == "free_build":
		tick_count += 1
		return
	if _world != null and str(_world.level.goal.get("type", "")) == "switch_without_spill":
		var chain_state: Dictionary = _world.chain_goal_state()
		if bool(chain_state.get("spill", false)):
			finished = true
			active = false
			timed_out.emit(tick_count)
			return
		if bool(chain_state.get("switch", false)):
			finished = true
			active = false
			goal_succeeded.emit(tick_count)
			return
		tick_count += 1
		if tick_count >= _time_cap_ticks:
			finished = true
			active = false
			timed_out.emit(tick_count)
		return
	if _world != null and str(_world.level.goal.get("type", "button_press")) == "receiver_dwell":
		var valid_target: bool = false
		if _world != null and _world.receiver_sensor != null:
			var target_mark: String = str(_world.level.goal.get("target_mark", ""))
			var speed_limit: float = float(_world.level.goal.get("max_speed", 80.0))
			for candidate: Node2D in _world.receiver_sensor.get_overlapping_bodies():
				if (
					candidate is RigidBody2D
					and is_valid_receiver_candidate(
						candidate as RigidBody2D, target_mark, _world.receiver_rect, speed_limit
					)
				):
					valid_target = true
					break
		dwell_count = next_dwell_count(dwell_count, valid_target)
	else:
		if _bell != null and _bell.travel() >= _travel_px:
			dwell_count += 1
		else:
			dwell_count = 0

	if dwell_count >= _dwell_ticks:
		finished = true
		active = false
		goal_succeeded.emit(tick_count)
		return

	tick_count += 1
	if tick_count >= _time_cap_ticks:
		finished = true
		active = false
		timed_out.emit(tick_count)


static func is_valid_receiver_candidate(
	body: RigidBody2D, target_mark: String, sensor: Rect2, max_speed: float
) -> bool:
	if (
		body == null
		or target_mark.is_empty()
		or sensor.size.x <= 0.0
		or sensor.size.y <= 0.0
		or max_speed < 0.0
		or is_nan(max_speed)
		or is_inf(max_speed)
	):
		return false
	if (
		str(body.get_meta("part_type", "")) != "target_marble"
		or str(body.get_meta("part_mark", "")) != target_mark
	):
		return false
	var p: Vector2 = body.global_position
	var v: Vector2 = body.linear_velocity
	if (
		is_nan(p.x)
		or is_nan(p.y)
		or is_inf(p.x)
		or is_inf(p.y)
		or is_nan(v.x)
		or is_nan(v.y)
		or is_inf(v.x)
		or is_inf(v.y)
	):
		return false
	return sensor.has_point(p) and v.length() <= max_speed


static func next_dwell_count(current: int, qualifies: bool) -> int:
	return maxi(0, current) + 1 if qualifies else 0


static func resolve_chain_goal(switch_active: bool, spill_active: bool) -> String:
	if spill_active:
		return "spill"
	if switch_active:
		return "success"
	return "continue"
