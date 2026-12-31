extends "res://tests/harness.gd"

# Orders one after the other, squads, the buttons for what is selected, and the monitor.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var hud := current_scene.get_node("Hud")
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(80.0 * side, 0.0, 0.0), 60.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(120.0 * side, 0.0, -50.0), 14.0])
	var a := _own_soldier()
	var b := _own_soldier(a)
	await _teleport(a, Vector3(80.0 * side, 0.05, 0.0))
	await _teleport(b, Vector3(80.0 * side, 0.05, 4.0))

	# Two stops, then a plain order that forgets the rest.
	await _click(a.global_position)
	_check(orders.selected == [a], "one soldier is selected")
	_check(_shown(hud) == ["army", "back", "hold", "operate", "ping", "possess", "squad"], "the buttons are a soldier's: %s" % [_shown(hud)])
	await _order(Vector3(72.0 * side, 0.0, 0.0))
	await _later(Vector3(72.0 * side, 0.0, -8.0))
	await _later(Vector3(80.0 * side, 0.0, -8.0))
	_check(me.waiting.size() == 2 and a.goal.distance_to(Vector3(72.0 * side, 0.0, 0.0)) < 1.0, "Shift adds stops and the first goes on")
	await _until(func() -> bool: return me.waiting.is_empty() and a.duty == Soldier.Duty.HOLD, 20.0)
	_check(a.flat(Vector3(80.0 * side, 0.0, -8.0)) < 2.0, "it walks to all of them, in order")
	await _later(Vector3(60.0 * side, 0.0, -8.0))
	await _later(Vector3(60.0 * side, 0.0, 8.0))
	await _press(KEY_S)
	_check(me.waiting.is_empty() and a.duty == Soldier.Duty.HOLD, "a plain order drops the rest")

	# A squad.
	await _teleport(a, Vector3(80.0 * side, 0.05, 0.0))
	orders.selected = [a, b]
	await _ticks(4)
	await _press(KEY_W)
	_check(a.squad != 0 and a.squad == b.squad, "W makes them a squad")
	orders.selected = []
	await _click(a.global_position)
	_check(orders.selected.size() == 2, "a click on one selects both")
	var marks := hud.find_child("Marks", true, false) if hud.find_child("Marks", true, false) != null else current_scene.find_child("Marks", true, false)
	await process_frame
	await process_frame
	var men: Array = marks._items.filter(func(item: Dictionary) -> bool: return item.node == a or item.node == b)
	_check(men.size() == 1 and men[0].shape == "squad" and men[0].all.size() == 2 and men[0].text.begins_with("Squad of 2"), "the squad has one icon, with how many it has")
	orders.selected = []
	await _teleport(b, Vector3(80.0 * side, 0.05, 24.0))
	await _click(orders.middle(a))
	_check(orders.selected.size() == 2, "a click on that icon, between them, selects both")
	await _order(Vector3(70.0 * side, 0.0, 0.0))
	await _later(Vector3(70.0 * side, 0.0, 10.0))
	await process_frame
	await process_frame
	_check(marks.ways == 2, "the squad has one line to its goal and one on to the next: %d lines" % marks.ways)
	# One that is late holds the others up.
	Simulated.send_command(director.debug_teleport, [b, Vector3(95.0 * side, 0.05, 0.0)])
	await _ticks(4)
	await _until(func() -> bool: return a.duty == Soldier.Duty.HOLD, 10.0)
	await _ticks(10)
	_check(me.waiting.size() == 2, "nobody goes on before the last one is there: %d wait, the other is %.1f m off" % [me.waiting.size(), b.flat(b.goal)])
	await _until(func() -> bool: return me.waiting.is_empty(), 15.0)
	_check(a.duty == Soldier.Duty.MOVE and b.duty == Soldier.Duty.MOVE, "then they go on together")
	await _possess(a)
	await _land()
	_check(b.duty == Soldier.Duty.FOLLOW and b.leader == a, "the squad follows the one the player steps into")
	await _go_home()
	orders.selected = [a, b]
	await _ticks(4)
	await _press(KEY_W)
	_check(a.squad == 0 and b.squad == 0, "W again breaks it up")

	# A worker brings one load of metal and then builds. Placed with it selected, the plan is its next job.
	var hand := _own_worker()
	orders.selected = [hand]
	await _ticks(2)
	_check(_shown(hud) == ["back", "bridge", "hold", "mlrs", "operate", "ping", "pipe", "trench"], "the buttons are a worker's: %s" % [_shown(hud)])
	await _press(KEY_T)
	await _click(Vector3(120.0 * side, 0.0, -56.0))
	await _click(Vector3(120.0 * side, 0.0, -44.0))
	_check(hand.task == "T", "a plan placed by a worker is built by it: %s, %d planned" % [orders.refusal, Simulated.find_all(Trench).size()])
	orders.placing = ""
	var ore: Deposit = Simulated.find_all(Deposit).filter(func(d: Deposit) -> bool: return hand.can_reach(d.position))[0]
	Simulated.send_command(director.debug_put, [hand, ore.position + Vector3(2.0 * side, 0.0, 0.0)])
	Simulated.send_command(me.send_mine, [hand, ore])
	Simulated.send_command(me.send_chain, [true])
	Simulated.send_command(me.send_build, [hand, "T"])
	Simulated.send_command(me.send_chain, [false])
	await _until(func() -> bool: return hand.carry_metal > 0, 10.0)
	_check(hand.task == "O" and me.waiting.size() == 1, "it mines first")
	Simulated.send_command(director.debug_put, [hand, me.base_position() + Vector3(-28.0 * side, 0.0, 0.0)])
	await _until(func() -> bool: return hand.task == "T", 10.0)
	_check(hand.task == "T" and me.waiting.is_empty(), "with one load home it goes to build")

	# The forge.
	orders.selected = []
	await _press(KEY_A)
	_check(orders.building == orders.forge() and _shown(hud) == ["arms", "back", "humvee", "rally", "soldier", "worker"], "A selects the forge: %s" % [_shown(hud)])
	await _press(KEY_X)
	_check(str(director.forge_queue[me.slot]) == "S", "X orders a soldier there")
	await _order(Vector3(100.0 * side, 0.0, 0.0))
	_check(director.rally[me.slot].distance_to(Vector3(100.0 * side, 0.0, 0.0)) < 2.0, "a right click sets its rally point")

	# The way back, by the button a finger can reach.
	_check(hud._path.text == "Commands › Forge", "the buttons say whose they are: %s" % hud._path.text)
	await _press(KEY_R)
	_check(orders.placing == "rally" and hud._path.text.ends_with("Place: Rally"), "and what is being placed: %s" % hud._path.text)
	for left: String in ["Commands › Forge", "Commands"]:
		(hud._cards["back"] as Button).pressed.emit()
		await _ticks(4)
		_check(hud._path.text == left, "Back leads to %s: %s" % [left, hud._path.text])
	_check(not (hud._cards["back"] as Button).visible and (hud._cards["forge"] as Button).visible, "there it ends")

	# The monitor.
	var monitor := _head().get_node("Body/Monitor") as MonitorView
	Simulated.send_command(director.debug_self_run, [false])
	await _dismiss_workers()
	await _until(func() -> bool: return monitor.told.any(func(line: Array) -> bool: return line[0] == "NO OPERATOR"), 3.0)
	_check(monitor.told.any(func(line: Array) -> bool: return line[0] == "NO OPERATOR"), "the monitor says that nobody operates the forge: %s" % [monitor.told])
	_finish("QUEUE")


func _later(at: Vector3) -> void:
	_point_at(at)
	await _ticks(2)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.shift_pressed = true
		event.position = root.get_mouse_position()
		event.global_position = event.position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _ticks(6)


func _shown(hud: Node) -> Array:
	var names: Array = hud._cards.keys().filter(func(name: String) -> bool: return (hud._cards[name] as Button).visible)
	names.sort()
	return names


func _head() -> FocusHead:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == me.slot:
			return head
	return null
