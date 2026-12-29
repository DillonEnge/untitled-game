extends "res://tests/harness.gd"

# The table controls: box, groups, group moves, previews, cancel, rally, the queue, zoom, the map, and orders that must be refused.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	var rig := current_scene.get_node("MacroRig")
	var hud := current_scene.get_node("Hud")
	var a := _own_soldier()
	var b := _own_soldier(a)
	await _teleport(a, Vector3(60.0 * side, 0.05, 10.0))
	await _teleport(b, Vector3(70.0 * side, 0.05, 20.0))

	# Selecting.
	var cam := root.get_camera_3d()
	var from := cam.unproject_position(a.position)
	var to := cam.unproject_position(b.position)
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(25.0)
	await _drag(box.position, box.end)
	_check(orders.selected.size() == 2, "a dragged box selects both soldiers")
	await _shift_click(b.position)
	_check(orders.selected == [a], "Shift-click takes one out")
	_key(KEY_SHIFT, true)
	await _modified(KEY_1)
	_key(KEY_SHIFT, false)
	await _press(KEY_Q)
	_check(orders.selected.size() == 2, "Q selects every soldier")
	await _press(KEY_1)
	_check(orders.selected == [a], "1 recalls the group")
	await _press(KEY_ESCAPE)
	var menu := current_scene.get_node("Menu")
	_check(orders.selected.is_empty() and not menu.settings_open, "Esc clears the selection first")

	# A group stands side by side.
	await _press(KEY_Q)
	var goal := Vector3(90.0 * side, 0.0, 15.0)
	await _order(goal)
	_check(a.duty == Soldier.Duty.MOVE and b.duty == Soldier.Duty.MOVE, "a right click moves the whole selection")
	_check(a.goal.distance_to(b.goal) > 1.5 and a.flat(goal) > 0.0 and a.goal.distance_to(goal) < 4.0, "each gets a spot of its own")
	await _press(KEY_H)
	_check(a.duty == Soldier.Duty.HOLD and b.duty == Soldier.Duty.HOLD, "H stops them")

	# Placing.
	await _press(KEY_B)
	await process_frame
	_check(orders.placing == "B" and Simulated.find_all(Bridge).is_empty(), "B shows a preview and plans nothing yet")
	_mouse(true, MOUSE_BUTTON_RIGHT)
	_mouse(false, MOUSE_BUTTON_RIGHT)
	await _ticks(4)
	_check(orders.placing == "" and orders.selected.size() == 2, "a right click cancels it and keeps the selection")
	await _press(KEY_P)
	await _click(Vector3(-60.0 * side, 0.0, 0.0))
	_check(orders.refusal != "" and orders.placing == "P" and Simulated.find_all(Pipe).is_empty(), "a bad place says why and lets you try again")
	await _press(KEY_ESCAPE)
	_check(orders.placing == "", "Esc cancels the preview")

	# The forge: cancel costs nothing, and new soldiers walk to the rally point.
	await _press(KEY_Z)
	await _press(KEY_X)
	_check(str(director.forge_queue[me.slot]) == "WS", "Z and X queue a worker and a soldier")
	await process_frame
	(hud._queue.get_child(0) as Button).pressed.emit()
	await _ticks(4)
	_check(str(director.forge_queue[me.slot]) == "S", "clicking a queued unit cancels it")
	var rally := Vector3(110.0 * side, 0.0, 40.0)
	await _press(KEY_R)
	await _click(rally)
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	var deadline := Time.get_ticks_msec() + 30000
	while Simulated.find_all(Soldier).size() < 3 and Time.get_ticks_msec() < deadline:
		await process_frame
	var fresh: Soldier = null
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier != a and soldier != b:
			fresh = soldier
	_check(fresh != null and fresh.duty == Soldier.Duty.MOVE and fresh.goal.distance_to(rally) < 1.5, "a new soldier heads for the rally point")
	_check(hud._said.has("Soldier ready"), "the HUD tells when it is ready")

	# Orders the sender has no right to.
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = null
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != me.slot:
			foe = soldier
	Simulated.send_command(me.send_move, [foe, Vector3.ZERO])
	Simulated.send_command(me.take_unit, [foe])
	Simulated.send_command(me.send_attack, [a, b])
	Simulated.send_command(me.cancel_unit, [99])
	Simulated.send_command(me.order_plan, ["X", Vector3.ZERO])
	await _ticks(6)
	_check(foe.duty == Soldier.Duty.HOLD and me.mode == Commander.Mode.TABLE and a.duty == Soldier.Duty.HOLD, "nobody orders an enemy, or attacks a friend")

	# Zoom keeps the spot under the pointer, at any interface size.
	for scale: float in [1.0, 1.5]:
		root.content_scale_factor = scale
		await process_frame
		var spot := Vector3(100.0 * side, 0.0, 30.0)
		var at := root.get_camera_3d().unproject_position(spot)
		_check(rig.ground(at).distance_to(spot) < 0.5, "the pointer meets the table where it looks at size %.1f" % scale)
		rig.zoom(3.0, at)
		await _ticks(60)
		_check(root.get_camera_3d().unproject_position(spot).distance_to(at) < 12.0 and root.get_camera_3d().fov < 20.0, "zooming stays on the pointer at size %.1f" % scale)
		rig.zoom(0.1, at)
		await _ticks(60)
	root.content_scale_factor = 1.0
	await process_frame
	var cam_now := root.get_camera_3d()
	var spot := Vector3(-100.0 * side, 0.0, -30.0)
	_point_at(spot)
	var rested := cam_now.quaternion
	var wide := cam_now.fov
	_key(KEY_F, true)
	await _ticks(60)
	_check(cam_now.fov < 16.0 and cam_now.unproject_position(spot).distance_to(root.get_mouse_position()) < 12.0, "holding F looks closer at the pointer")
	_key(KEY_F, false)
	await _ticks(90)
	_check(absf(cam_now.fov - wide) < 0.5 and cam_now.quaternion.angle_to(rested) < 0.02, "letting go of F returns the same view")
	var map: Control = hud._map
	_check(map._world(map._map(goal)).distance_to(goal) < 0.5, "the map reads back the spot it draws")
	rig.look_at_table(goal)
	await process_frame
	await process_frame
	_check(root.get_camera_3d().unproject_position(goal).distance_to(root.get_visible_rect().size * 0.5) < 5.0, "looking at a spot puts it in the middle")
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	_check(menu.settings_open, "Esc with nothing left opens the menu")
	_finish("RTS")


func _drag(from: Vector2, to: Vector2) -> void:
	_move_to(from)
	_mouse(true)
	await _ticks(2)
	_move_to(to)
	await _ticks(2)
	_mouse(false)
	await _ticks(2)


func _move_to(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _shift_click(at: Vector3) -> void:
	_point_at(at)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.shift_pressed = true
		event.position = root.get_mouse_position()
		event.global_position = event.position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _ticks(4)


func _modified(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.shift_pressed = true
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _ticks(2)
	_key(key, false)
