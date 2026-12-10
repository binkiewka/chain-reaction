class_name EditController
extends RefCounted

signal layout_committed(layout: LayoutData)
signal selection_changed(part: Dictionary)
signal mode_changed(placing_type: String, moving_id: String)
signal snap_changed(gentle: bool)
signal status_toast(message_key: String)

const MAX_UNDO: int = 100

var level: LevelData = null
var layout: LayoutData = null
var board_view: BoardView = null

var selected_id: String = ""
var placing_type: String = ""
var moving_id: String = ""
var snap_gentle: bool = true
var enabled: bool = true

var _undo_stack: Array[LayoutData] = []
var _redo_stack: Array[LayoutData] = []
var _dragging_id: String = ""
var _drag_from_tray: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_offset: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _last_pointer_board: Vector2 = Vector2(400.0, 300.0)


func setup(p_level: LevelData, p_board_view: BoardView) -> void:
	level = p_level
	board_view = p_board_view
	layout = LayoutData.empty_for_level(level)
	_sync_view()


func load_layout(p_layout: LayoutData) -> void:
	layout = p_layout.duplicate_layout()
	selected_id = ""
	placing_type = ""
	moving_id = ""
	_dragging_id = ""
	_drag_from_tray = false
	_undo_stack.clear()
	_redo_stack.clear()
	_sync_view()
	selection_changed.emit({})
	mode_changed.emit("", "")


func can_undo() -> bool:
	return not _undo_stack.is_empty()


func can_redo() -> bool:
	return not _redo_stack.is_empty()


func clear_layout() -> void:
	if not enabled or layout == null or layout.parts.is_empty():
		return
	_push_undo()
	layout.parts.clear()
	selected_id = ""
	placing_type = ""
	moving_id = ""
	_commit()
	selection_changed.emit({})
	mode_changed.emit("", "")


func remaining_count(part_type: String) -> int:
	if level == null or layout == null:
		return 0
	var cap: int = int(level.inventory.get(part_type, 0))
	return maxi(0, cap - layout.count_by_type(part_type))


func get_selected_part() -> Dictionary:
	if selected_id.is_empty() or layout == null:
		return {}
	for p: Dictionary in layout.parts:
		if str(p.get("id", "")) == selected_id:
			return p.duplicate(true)
	return {}


func toggle_snap() -> void:
	snap_gentle = not snap_gentle
	snap_changed.emit(snap_gentle)
	_refresh_active_ghost()


func _snap_position(pos: Vector2) -> Vector2:
	var step: float = 10.0 if snap_gentle else 1.0
	return Vector2(snappedf(pos.x, step), snappedf(pos.y, step))


func toggle_placing(part_type: String) -> void:
	if not enabled:
		return
	if placing_type == part_type:
		cancel_mode()
		return
	if remaining_count(part_type) <= 0:
		status_toast.emit("err_no_inventory")
		Sfx.play("fail")
		return
	moving_id = ""
	_dragging_id = ""
	_drag_from_tray = false
	placing_type = part_type
	_update_ghost_for_type(placing_type, _last_pointer_board)
	mode_changed.emit(placing_type, moving_id)


func begin_tray_drag(part_type: String, board_pos: Vector2) -> void:
	if not enabled:
		return
	if remaining_count(part_type) <= 0:
		status_toast.emit("err_no_inventory")
		Sfx.play("fail")
		return
	moving_id = ""
	_dragging_id = ""
	placing_type = part_type
	_drag_from_tray = true
	_last_pointer_board = board_pos
	_update_ghost_for_type(placing_type, board_pos)
	mode_changed.emit(placing_type, moving_id)


func end_tray_drag(board_pos: Vector2) -> void:
	if not _drag_from_tray or placing_type.is_empty():
		return
	_drag_from_tray = false
	_last_pointer_board = board_pos
	_try_place_at(board_pos)


func start_move_selected() -> void:
	if not enabled or selected_id.is_empty():
		return
	placing_type = ""
	_drag_from_tray = false
	moving_id = selected_id
	var sel: Dictionary = get_selected_part()
	if not sel.is_empty():
		_last_pointer_board = Vector2(float(sel["x"]), float(sel["y"]))
		_update_ghost_for_existing(sel, _last_pointer_board)
	mode_changed.emit(placing_type, moving_id)


func cancel_mode() -> void:
	placing_type = ""
	moving_id = ""
	_dragging_id = ""
	_drag_from_tray = false
	if board_view != null:
		board_view.ghost_part = {}
		board_view.ghost_reason_key = ""
	mode_changed.emit("", "")
	_sync_view()


func rotate_selected(sign_dir: int) -> void:
	if not enabled or selected_id.is_empty():
		return
	var idx: int = _find_part_index(selected_id)
	if idx < 0:
		return
	var part: Dictionary = layout.parts[idx].duplicate(true)
	var ptype: String = str(part["type"])
	if not PartDefs.can_rotate(ptype):
		return
	var step: float = 15.0 if snap_gentle else 1.0
	var new_rot: float = wrapf(float(part["rot"]) + float(sign_dir) * step, -180.0, 180.0)
	if snap_gentle:
		new_rot = snappedf(new_rot, 15.0)
	part["rot"] = new_rot
	var err: String = Footprint.check_part(part, level, layout.parts)
	if err != "":
		status_toast.emit(err)
		Sfx.play("fail")
		return
	_push_undo()
	layout.parts[idx] = part
	_commit()
	Sfx.play("click")


func flip_selected() -> void:
	if not enabled or selected_id.is_empty():
		return
	var idx: int = _find_part_index(selected_id)
	if idx < 0:
		return
	var part: Dictionary = layout.parts[idx].duplicate(true)
	var ptype: String = str(part["type"])
	if not PartDefs.can_flip(ptype):
		return
	part["flip"] = not bool(part["flip"])
	var err: String = Footprint.check_part(part, level, layout.parts)
	if err != "":
		status_toast.emit(err)
		Sfx.play("fail")
		return
	_push_undo()
	layout.parts[idx] = part
	_commit()
	Sfx.play("click")


func delete_selected() -> void:
	if not enabled or selected_id.is_empty():
		return
	var idx: int = _find_part_index(selected_id)
	if idx < 0:
		return
	_push_undo()
	layout.parts.remove_at(idx)
	selected_id = ""
	moving_id = ""
	_commit()
	selection_changed.emit({})
	mode_changed.emit(placing_type, moving_id)
	Sfx.play("click")


func undo() -> void:
	if not enabled or _undo_stack.is_empty():
		return
	_redo_stack.append(layout.duplicate_layout())
	layout = _undo_stack.pop_back()
	_validate_selection_after_history()
	cancel_mode()
	layout_committed.emit(layout)
	Sfx.play("click")


func redo() -> void:
	if not enabled or _redo_stack.is_empty():
		return
	_undo_stack.append(layout.duplicate_layout())
	layout = _redo_stack.pop_back()
	_validate_selection_after_history()
	cancel_mode()
	layout_committed.emit(layout)
	Sfx.play("click")


func handle_board_input(event: InputEvent, board_pos: Vector2) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion:
		_on_pointer_motion(board_pos)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		_on_pointer_button(mb.pressed, mb.button_index, board_pos)


func _on_pointer_motion(board_pos: Vector2) -> void:
	_last_pointer_board = board_pos
	if not placing_type.is_empty():
		_update_ghost_for_type(placing_type, board_pos)
	elif not moving_id.is_empty():
		var sel: Dictionary = get_selected_part()
		if not sel.is_empty():
			_update_ghost_for_existing(sel, board_pos)
	elif not _dragging_id.is_empty():
		var idx: int = _find_part_index(_dragging_id)
		if idx >= 0:
			var target: Vector2 = board_pos + _drag_offset
			if target.distance_to(_drag_start_pos) > 3.0:
				_drag_moved = true
			_update_ghost_for_existing(layout.parts[idx], target)


func _on_pointer_button(pressed: bool, button_index: int, board_pos: Vector2) -> void:
	if button_index != MOUSE_BUTTON_LEFT:
		return
	_last_pointer_board = board_pos

	if pressed:
		if not placing_type.is_empty():
			_try_place_at(board_pos)
			return
		if not moving_id.is_empty():
			_try_move_to(moving_id, board_pos)
			return

		# Hit-test existing parts (reverse order so top-most wins)
		var ordered: Array[Dictionary] = layout.sorted_parts()
		var hit_part: Dictionary = {}
		for i: int in range(ordered.size() - 1, -1, -1):
			if Footprint.hit_test_point(ordered[i], board_pos):
				hit_part = ordered[i]
				break

		if not hit_part.is_empty():
			selected_id = str(hit_part["id"])
			_dragging_id = selected_id
			_drag_start_pos = Vector2(float(hit_part["x"]), float(hit_part["y"]))
			_drag_offset = _drag_start_pos - board_pos
			_drag_moved = false
			_sync_view()
			selection_changed.emit(get_selected_part())
		else:
			selected_id = ""
			_dragging_id = ""
			_sync_view()
			selection_changed.emit({})
	else:
		if not _dragging_id.is_empty():
			var did: String = _dragging_id
			_dragging_id = ""
			if _drag_moved:
				var target: Vector2 = board_pos + _drag_offset
				_try_move_to(did, target)
			else:
				if board_view != null:
					board_view.ghost_part = {}
					board_view.ghost_reason_key = ""
			_sync_view()


func _try_place_at(board_pos: Vector2) -> void:
	if (
		level != null
		and level.level_id == "free_build"
		and layout.parts.size() >= LayoutData.FREE_BUILD_MAX_PARTS
	):
		status_toast.emit("err_free_build_cap")
		cancel_mode()
		return
	if remaining_count(placing_type) <= 0:
		status_toast.emit("err_no_inventory")
		cancel_mode()
		return
	var snapped: Vector2 = _snap_position(board_pos)
	var ids: Dictionary = layout.next_id_and_order()
	var candidate: Dictionary = {
		"id": ids["id"],
		"order": ids["order"],
		"type": placing_type,
		"x": snapped.x,
		"y": snapped.y,
		"rot": _default_rot_for_type(placing_type),
		"flip": false,
	}
	if placing_type == "target_marble":
		candidate["mark"] = str(level.goal.get("target_mark", "delivery_target"))
	var err: String = Footprint.check_part(candidate, level, layout.parts)
	if err != "":
		_update_ghost_for_type(placing_type, board_pos)
		status_toast.emit(err)
		Sfx.play("fail")
		return
	_push_undo()
	layout.parts.append(candidate)
	selected_id = str(candidate["id"])
	placing_type = ""
	if board_view != null:
		board_view.ghost_part = {}
		board_view.ghost_reason_key = ""
	_commit()
	selection_changed.emit(get_selected_part())
	mode_changed.emit("", "")
	Sfx.play("place")


func _try_move_to(part_id: String, board_pos: Vector2) -> void:
	var idx: int = _find_part_index(part_id)
	if idx < 0:
		cancel_mode()
		return
	var candidate: Dictionary = layout.parts[idx].duplicate(true)
	var snapped: Vector2 = _snap_position(board_pos)
	candidate["x"] = snapped.x
	candidate["y"] = snapped.y
	var err: String = Footprint.check_part(candidate, level, layout.parts)
	if err != "":
		status_toast.emit(err)
		Sfx.play("fail")
		if not moving_id.is_empty():
			_update_ghost_for_existing(layout.parts[idx], board_pos)
		else:
			if board_view != null:
				board_view.ghost_part = {}
				board_view.ghost_reason_key = ""
		return
	_push_undo()
	layout.parts[idx] = candidate
	moving_id = ""
	if board_view != null:
		board_view.ghost_part = {}
		board_view.ghost_reason_key = ""
	_commit()
	selection_changed.emit(get_selected_part())
	mode_changed.emit(placing_type, "")
	Sfx.play("place")


func _default_rot_for_type(part_type: String) -> float:
	if part_type == "ramp":
		return 15.0
	return 0.0


func _update_ghost_for_type(part_type: String, board_pos: Vector2) -> void:
	if board_view == null:
		return
	var snapped: Vector2 = _snap_position(board_pos)
	var candidate: Dictionary = {
		"id": "__ghost__",
		"order": 9999,
		"type": part_type,
		"x": snapped.x,
		"y": snapped.y,
		"rot": _default_rot_for_type(part_type),
		"flip": false,
	}
	var err: String = Footprint.check_part(candidate, level, layout.parts)
	board_view.ghost_part = candidate
	board_view.ghost_legal = err.is_empty()
	board_view.ghost_reason_key = err
	board_view.queue_redraw()


func _update_ghost_for_existing(base_part: Dictionary, board_pos: Vector2) -> void:
	if board_view == null:
		return
	var snapped: Vector2 = _snap_position(board_pos)
	var candidate: Dictionary = base_part.duplicate(true)
	candidate["x"] = snapped.x
	candidate["y"] = snapped.y
	var err: String = Footprint.check_part(candidate, level, layout.parts)
	board_view.ghost_part = candidate
	board_view.ghost_legal = err.is_empty()
	board_view.ghost_reason_key = err
	board_view.queue_redraw()


func _refresh_active_ghost() -> void:
	if not placing_type.is_empty():
		_update_ghost_for_type(placing_type, _last_pointer_board)
	elif not moving_id.is_empty():
		var sel: Dictionary = get_selected_part()
		if not sel.is_empty():
			_update_ghost_for_existing(sel, _last_pointer_board)


func _find_part_index(part_id: String) -> int:
	if layout == null:
		return -1
	for i: int in range(layout.parts.size()):
		if str(layout.parts[i].get("id", "")) == part_id:
			return i
	return -1


func _push_undo() -> void:
	_undo_stack.append(layout.duplicate_layout())
	if _undo_stack.size() > MAX_UNDO:
		_undo_stack.remove_at(0)
	_redo_stack.clear()


func _validate_selection_after_history() -> void:
	if not selected_id.is_empty() and _find_part_index(selected_id) < 0:
		selected_id = ""
	selection_changed.emit(get_selected_part())


func _commit() -> void:
	_sync_view()
	layout_committed.emit(layout)


func _sync_view() -> void:
	if board_view == null:
		return
	board_view.level = level
	board_view.layout = layout
	board_view.selected_id = selected_id
	board_view.queue_redraw()
