extends "res://tests/harness.gd"

# Clouds, fog and buildings hide an enemy from the table, and a soldier leaves only with a clear line to its head.


func _run() -> void:
	if not await _boot():
		return
	var rules: Rules = Simulated.find_all(Rules)[0]
	_check(Simulated.find_all(Building).size() == 6, "six buildings stand on the table")
	var trees := Simulated.find_all(BoardTree)
	_check(trees.size() >= Rules.TREES * 2 - 6, "woods stand on the table: %d trees" % trees.size())
	_check(trees.all(func(tree: BoardTree) -> bool: return trees.any(func(twin: BoardTree) -> bool: return twin.position.distance_to(-tree.position) < 0.1)), "both sides have the same trees")
	var drawn: Array = current_scene.get_node("WarView").get("_wood")
	_check(drawn.size() == 2 and drawn.all(func(many: MultiMesh) -> bool: return many.visible_instance_count == trees.size()), "every tree is drawn")
	_check(trees.all(func(tree: BoardTree) -> bool: return absf(tree.position.z) >= Rules.TREE_LANE or absf(tree.position.x) > Rules.BASE_X), "the way between the bases is clear of trees")
	for building: Building in Simulated.find_all(Building):
		_check(trees.all(func(tree: BoardTree) -> bool: return absf(tree.position.x - building.position.x) >= 8.9 or absf(tree.position.z - building.position.z) >= 8.9), "no tree stands against a building")
	for deposit: Deposit in Simulated.find_all(Deposit):
		_check(trees.all(func(tree: BoardTree) -> bool: return tree.position.distance_to(deposit.position) > 2.0), "no metal lies under a tree")
	_check(rules.clear_line(FocusHead.seat(me.slot), Vector3(0.0, 0.6, 0.0)), "clear air leaves the middle of the table in view")

	var soldier: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			soldier = s
			break
	var helmet := soldier.get_node("Helmet") as Node3D
	_check(helmet.visible, "a soldier wears its helmet as seen from the table")
	await _possess(soldier)
	await _land()
	_check(me.mode == Commander.Mode.POSSESSED, "a soldier is possessed in clear air")
	await _ticks(2)
	_check(not helmet.visible, "your own helmet does not block the view from inside")
	_check((_own_soldier(soldier).get_node("Helmet") as Node3D).visible, "other soldiers keep their helmets on")

	# Put a thick cloud on the line up to its own head, where that passes the clouds.
	var eye := soldier.position + Vector3(0.0, Rules.EYE_H, 0.0)
	var head := FocusHead.seat(me.slot)
	Simulated.send_command(director.debug_set_air, [eye.lerp(head, (Air.CLOUD_LOW + 6.0 - eye.y) / (head.y - eye.y)), 60.0, 1.2, 0.0])
	await _ticks(4)
	_check(rules.blocker(eye, head) == "cloud", "a thick cloud stands between the soldier and its head")
	_look_at(head)
	await _ticks(4)
	await _press(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED and me.leave_blocked > 0.0, "hopping at the head through a cloud does not leave")
	_check("cloud or fog" in (current_scene.get_node("Hud")._help as Label).text, "the player is told that cloud or fog is in the way")

	# Take it away. The same hop then leaves.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)
	_check(rules.clear_line(eye, head), "with the cloud gone, nothing blocks the line to the head")
	_look_at(head)
	await _ticks(4)
	await _press(KEY_Q)
	var leave_deadline := Time.get_ticks_msec() + 10000
	while me.mode == Commander.Mode.LEAVING and Time.get_ticks_msec() < leave_deadline:
		await process_frame
	_check(me.mode == Commander.Mode.TABLE, "hopping at the head through a gap returns to the table")

	# Thin fog lets a soldier leave. Thick fog does not. At night the fog stays.
	Simulated.send_command(director.debug_set_hour, [100.0])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.3])
	await _ticks(4)
	_check(rules.clear_line(eye, head), "thin fog leaves the way out open")
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 1.0])
	await _ticks(4)
	await _possess(soldier)
	await _land()
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED, "thick fog keeps a soldier from leaving")

	# Inside fog a soldier still sees a short way, and loses the enemy past that.
	# Trees stand somewhere else every match, so take a spot with none on the line.
	var stand := Vector3(180.0, 0.05, 60.0)
	while trees.any(func(tree: BoardTree) -> bool: return tree.position.distance_to(stand) < 45.0 and absf(tree.position.z - stand.z) < 5.0):
		stand.z += 3.0
	_check(stand.z < 120.0, "there is a spot clear of trees")
	Simulated.send_command(director.debug_teleport, [soldier, stand])
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot != me.slot:
			foe = s
	Simulated.send_command(director.debug_teleport, [foe, stand + Vector3(6.0, 0.0, 0.0)])
	await _ticks(10)
	_check(foe.visible, "in fog a soldier still sees an enemy a short way off")
	Simulated.send_command(director.debug_teleport, [foe, stand + Vector3(18.0, 0.0, 0.0)])
	await _ticks(10)
	_check(not foe.visible, "in fog a soldier loses an enemy past the short way")

	var building: Building = Simulated.find_all(Building)[0]
	var beside := building.position + Vector3(6.0, 0.05, 0.0)
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_teleport, [soldier, beside])
	await _ticks(6)
	var start := soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > building.position.x + 3.5, "a soldier cannot walk through a building")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the building stopped it")

	var wall_from := building.position + Vector3(6.0, 1.15, 2.0)
	var wall_to := building.position + Vector3(-6.0, 1.15, 2.0)
	_check(rules.blocker(wall_from, wall_to) == "building", "a building wall still blocks sight")
	var view_from := building.position + Vector3(6.0, 1.15, 0.0)
	var view_to := building.position + Vector3(-6.0, 1.15, 0.0)
	_check(rules.clear_line(view_from, view_to), "a viewport lets sight through the building")
	var door_from := building.position + Vector3(0.0, 1.15, 6.0)
	var door_to := building.position + Vector3(0.0, 1.15, 1.0)
	_check(rules.clear_line(door_from, door_to), "the door lets sight into the building")
	var roof_from := building.position + Vector3(0.0, 8.0, 0.0)
	var roof_to := building.position + Vector3(0.0, 1.0, 0.0)
	_check(rules.blocker(roof_from, roof_to) == "building", "the closed roof blocks sight into the building")

	Simulated.send_command(director.debug_teleport, [soldier, building.position + Vector3(0.0, 0.05, 4.5)])
	await _ticks(6)
	current_scene.get_node("MacroRig").set("_yaw", 0.0)
	_key(KEY_W, true)
	await _ticks(80)
	_key(KEY_W, false)
	_check(absf(soldier.position.x - building.position.x) < 3.4 and absf(soldier.position.z - building.position.z) < 2.4, "a soldier can walk in the door, not %s" % (soldier.position - building.position))

	Simulated.send_command(director.debug_teleport, [soldier, building.position + Vector3(0.0, 0.05, -4.5)])
	await _ticks(6)
	current_scene.get_node("MacroRig").set("_yaw", PI)
	_key(KEY_W, true)
	await _ticks(80)
	_key(KEY_W, false)
	_check(soldier.position.z < building.position.z - 2.6, "the back wall stops a soldier at the viewport")

	var tree: BoardTree = Simulated.find_all(BoardTree)[0]
	Simulated.send_command(director.debug_teleport, [soldier, tree.position + Vector3(5.0, 0.05, 0.0)])
	await _ticks(6)
	start = soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > tree.position.x + 2.2, "a soldier cannot walk through a tree")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the tree stopped it")
	_finish("SIGHT")
