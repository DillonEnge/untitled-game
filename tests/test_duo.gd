extends "res://tests/harness.gd"

# Everything a table order needs, with fingers only and on the inner screen of an iPhone Duo.


func _run() -> void:
	root.size = Vector2i(951, 669)
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var hud := current_scene.get_node("Hud")
	current_scene.get_node("TouchPad").visible = true
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(80.0 * side, 0.0, 0.0), 60.0])
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _until(func() -> bool: return Simulated.find_all(Humvee).size() == 1 and Simulated.find_all(Humvee)[0].belt <= 0.0 and not Simulated.find_all(Humvee)[0].rolls, 20.0)
	var ride: Humvee = Simulated.find_all(Humvee)[0]
	Simulated.send_command(director.debug_ride, [ride, Vector3(70.0 * side, 0.0, -20.0), Rules.TANK])
	var a := _own_soldier()
	var b := _own_soldier(a)
	await _teleport(a, Vector3(80.0 * side, 0.05, -10.0))
	await _teleport(b, Vector3(70.0 * side, 0.05, -4.0))
	await _ticks(20)

	# Both bases and the monitor are in view.
	var cam := root.get_camera_3d()
	var view := root.get_visible_rect()
	for spot: Vector3 in [Vector3(Rules.BASE_X, 0.0, 0.0), Vector3(-Rules.BASE_X, 0.0, 0.0)]:
		_check(view.has_point(cam.unproject_position(spot)), "a base is on screen: %s" % cam.unproject_position(spot))
	var monitor := root.find_children("*", "MonitorView", true, false).filter(func(m: MonitorView) -> bool: return not m.told.is_empty() or (m.get_parent().get_parent() as FocusHead).slot == me.slot)[0] as MonitorView
	for x: float in [-10.0, 10.0]:
		_check(view.has_point(cam.unproject_position(monitor.global_transform * Vector3(x, 0.0, 3.0))), "the monitor is on screen, side %.0f: %s" % [x, cam.unproject_position(monitor.global_transform * Vector3(x, 0.0, 3.0))])
	for panel: Control in [hud._top, hud._bottom, hud._strip]:
		_check(view.encloses(panel.get_global_rect()), "%s fits" % panel.name)

	# Add: a second soldier, then a squad.
	await _touch_at(a.global_position)
	_check(orders.selected == [a] and (hud._cards["add"] as Button).is_visible_in_tree(), "a tap selects one, and Add shows")
	await _tap_card(hud, "add")
	await _touch_at(b.global_position)
	_check(orders.selected.size() == 2, "with Add, a tap on another selects both")
	await _tap_card(hud, "squad")
	_check(a.squad != 0 and a.squad == b.squad and not orders.adding, "Squad makes them one, and Add is off again")

	# Add: one order after the other.
	await _touch_at(Vector3(60.0 * side, 0.0, 10.0))
	await _tap_card(hud, "add")
	await _touch_at(Vector3(46.0 * side, 0.0, 14.0))
	_check(me.waiting.size() == 2, "with Add, a tap on ground is the next order: %d wait" % me.waiting.size())
	await _tap_card(hud, "add")

	# A tap on a humvee gets them in.
	await _touch_at(ride.global_position)
	_check(me.waiting.is_empty() and a.board_for == ride and b.board_for == ride, "a tap on a humvee sends them in")
	await _until(func() -> bool: return ride.people() == 2, 15.0)
	_check(ride.people() == 2, "and they get in: %d" % ride.people())
	await _tap_card(hud, "back")
	_check(orders.selected.is_empty() and not (hud._cards["add"] as Button).visible, "Back clears it")
	_finish("DUO")


func _tap_card(hud: Node, name: String) -> void:
	await process_frame
	await _finger((hud._cards[name] as Button).get_global_rect().get_center())


func _touch_at(at: Vector3) -> void:
	await _finger(root.get_camera_3d().unproject_position(at))


func _finger(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _ticks(8)
