extends "res://tests/harness.gd"

# Clouds, fog and buildings hide an enemy from the table, and take the signal to a possessed soldier.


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

	# A thick cloud on the line up to its own head, where that passes the clouds, drains the signal.
	var eye := soldier.position + Vector3(0.0, Rules.EYE_H, 0.0)
	var head := FocusHead.seat(me.slot)
	var fade := current_scene.get_node("Signal")
	var hud := current_scene.get_node("Hud")
	var above := eye.lerp(head, (Air.CLOUD_LOW + 6.0 - eye.y) / (head.y - eye.y))
	_check(me.link == 1.0 and fade.lost == 0.0, "in clear air the signal is full")
	await _air_for(above, 60.0, 1.2, 0.0, 2.0)
	_check(rules.blocker(eye, head) == "cloud", "a thick cloud stands between the soldier and its head")
	_check(absf(me.link - 0.667) < 0.05 and absf(fade.lost - 0.333) < 0.08, "2 s of cloud takes a third of the signal: %.2f left" % me.link)
	_check("cloud or fog" in (hud._help as Label).text and not "%" in (hud._help as Label).text + (hud._body as Label).text, "the player is told that cloud or fog takes the signal, in words only")
	var walked := soldier.position
	_key(KEY_W, true)
	await _air_for(above, 60.0, 1.2, 0.0, 0.5)
	_key(KEY_W, false)
	_check(soldier.position.distance_to(walked) > 0.5, "the soldier still obeys")
	await _air_for(Vector3.ZERO, 999.0, 0.0, 0.0, 1.5)
	_check(me.link == 1.0, "clear air brings it all back")

	# Leaving works in the thickest fog and costs nothing. At night the fog stays.
	Simulated.send_command(director.debug_set_hour, [Air.NOON + Air.DAY * 0.5])
	await _air_for(Vector3.ZERO, 999.0, 0.0, 1.0, 1.0)
	_look_at(head)
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()
	_check(me.mode == Commander.Mode.TABLE and me.cut_left == 0.0, "hopping at the head leaves in thick fog too")

	# Nobody gets into a soldier in thick fog. Thin fog does nothing.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 1.0])
	await _ticks(4)
	await _aim_at(soldier)
	var orders := current_scene.get_node("Orders")
	orders.selected = []
	_check(orders.hovered == null and orders.pick(orders._on_screen(soldier)) == null, "nobody can point at a soldier in thick fog")
	orders.select_all()
	_check((orders.selected as Array).is_empty(), "nor select it with the others")
	orders._select_box(Rect2(-9999.0, -9999.0, 99999.0, 99999.0), false)
	_check((orders.selected as Array).is_empty(), "nor draw a box around it")
	# One that was selected before the fog came stays so.
	orders.selected = [soldier]
	await _press(KEY_E)
	_check(me.mode == Commander.Mode.TABLE and me.refused > 0.0, "a soldier in thick fog cannot be possessed")
	_check("cloud or fog" in (hud._help as Label).text, "the player is told why")
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.3])
	await _ticks(4)
	_check(orders.pick(orders._on_screen(soldier)) == soldier, "thin fog hides nobody from the pointer")
	orders.selected = []
	Simulated.send_command(me.send_move, [soldier, soldier.position + Vector3(0.0, 0.0, 30.0)])
	await _possess(soldier)
	await _land()
	await _air_for(Vector3.ZERO, 999.0, 0.0, 0.3, 1.0)
	_check(me.mode == Commander.Mode.POSSESSED and me.link == 1.0, "thin fog takes no signal")

	# From inside a body, a hop into fog fails too, and the player stays.
	var other := _own_soldier(soldier)
	Simulated.send_command(director.debug_set_air, [other.position, 999.0, 0.0, 1.0])
	await _ticks(4)
	await _aim_at(other)
	await _press(KEY_Q)
	_check(me.possessed == soldier and me.refused > 0.0, "a hop into thick fog fails")

	# Cut off. The soldier lives and holds.
	_check(soldier.duty == Soldier.Duty.MOVE, "it still has its old order")
	var gone := Match.time + 8.0
	while me.mode == Commander.Mode.POSSESSED and Match.time < gone:
		await _air_for(Vector3.ZERO, 999.0, 0.0, 1.0, 0.1)
	await _ticks(2)
	_check(me.mode == Commander.Mode.TABLE and me.possessed == null and me.cut_left > 1.5, "without a signal the player is thrown back to the table")
	_check(soldier.hp > 0 and soldier.duty == Soldier.Duty.HOLD and soldier.possessed_by == 0 and soldier.owner_id == 0, "the soldier lives on and holds its ground")
	_check(fade.lost > 0.7, "the view starts out lost: %.2f" % fade.lost)
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(2)
	Simulated.send_command(me.take_unit, [soldier])
	await _ticks(6)
	_check(me.mode == Commander.Mode.TABLE, "nobody can be possessed right after")
	await _until(func() -> bool: return me.cut_left == 0.0 and fade.lost == 0.0, 6.0)
	_check(me.cut_left == 0.0 and fade.lost == 0.0, "then the view is clear")
	await _possess(soldier)
	await _land()
	_check(me.mode == Commander.Mode.POSSESSED and me.link == 1.0, "and a soldier can be possessed again, with a full signal")
	# What follows is about what a soldier in fog sees.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 1.0])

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
	_check(foe.visible and rules.clear_line(soldier.position + Vector3(0.0, Rules.EYE_H, 0.0), foe.position + Vector3(0.0, 0.6, 0.0)), "in fog a soldier still sees an enemy a short way off")
	Simulated.send_command(director.debug_teleport, [foe, stand + Vector3(18.0, 0.0, 0.0)])
	await _ticks(10)
	_check(rules.blocker(soldier.position + Vector3(0.0, Rules.EYE_H, 0.0), foe.position + Vector3(0.0, 0.6, 0.0)) == "cloud", "in fog a soldier loses an enemy past the short way")
	_check(foe.visible, "only the fog itself covers it: on foot no enemy is ever left out of the picture")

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


# Keeps the air like this for so long. Left alone it would drift and thin out.
func _air_for(at: Vector3, reach: float, cloud: float, fog: float, seconds: float) -> void:
	var until := Match.time + seconds
	while Match.time < until:
		Simulated.send_command(director.debug_set_air, [at, reach, cloud, fog])
		await _ticks(6)
