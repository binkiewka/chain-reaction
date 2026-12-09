class_name GoalMonitor
extends Node

signal goal_succeeded(tick: int)
signal timed_out(tick: int)

var tick_count: int = 0
var dwell_count: int = 0
var finished: bool = false
var active: bool = false

var _bell: BellButton = null
var _travel_px: float = 8.0
var _dwell_ticks: int = 2
var _time_cap_ticks: int = 1800


func setup(level: LevelData, bell: BellButton) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_bell = bell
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
