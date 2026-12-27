extends SceneTree

# More metal on each bank, trenches and smoke that hide, and a mortar the dome can shoot down.
var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 20:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	var me: Commander = Simulated.find_all(Commander)[0]
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var rules: Rules = Simulated.find_all(Rules)[0]
	var bank_metal := 0
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.x > 0.0:
			bank_metal += deposit.remaining
	_check(bank_metal == Rules.DEPOSIT_COUNT / 2 * Rules.DEPOSIT_METAL, "each bank holds more than one bridge of metal")
	_check(Simulated.find_all(Trench).size() == 4, "four trenches stand on the table")
	_check(Simulated.find_all(Mortar).is_empty(), "no mortar stands until one is planned")

	var soldier: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			soldier = s
			break
	var trench: Trench = Simulated.find_all(Trench)[0]
	var beside := trench.position + Vector3(7.0, 0.05, 0.0)
	Simulated.send_command(me.possess, [soldier])
	await _land(me)
	Simulated.send_command(director.debug_teleport, [soldier, beside])
	await _ticks(6)
	var start := soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > trench.position.x + 4.5, "a soldier cannot walk through a trench")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the trench stopped it")

	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot != me.slot:
			foe = s
			break
	_check(foe != null, "an enemy soldier stands on the table")
	var enemy_base := Vector3(-Rules.BASE_X if me.slot == 0 else Rules.BASE_X, 0.05, 0.0)
	Simulated.send_command(director.debug_teleport, [foe, enemy_base])
	await _ticks(8)
	_check(not foe.visible, "smoke hides an enemy standing on the smoked base")
	_check(rules.blocker(FocusHead.seat(me.slot), enemy_base + Vector3(0.0, 0.6, 0.0)) == "smoke", "the line into the enemy base meets the smoke")

	var building: Building = Simulated.find_all(Building)[0]
	var before := Simulated.find_all(Building).size()
	Simulated.send_command(director.debug_plant_mortar, [me.slot])
	await _ticks(6)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, building.position])
	await _until_clear()
	_check(Simulated.find_all(Building).size() == before - 1, "a mortar shell knocks a building down")

	var tree: BoardTree = Simulated.find_all(BoardTree)[0]
	var trees_before := Simulated.find_all(BoardTree).size()
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, tree.position])
	await _until_clear()
	_check(Simulated.find_all(BoardTree).size() == trees_before - 1, "a mortar shell knocks a tree down")

	var dome: Dome = null
	for piece: Dome in Simulated.find_all(Dome):
		if piece.slot != me.slot:
			dome = piece
	var ammo := dome.ammo
	var heart: Heart = null
	for piece: Heart in Simulated.find_all(Heart):
		if piece.slot != me.slot:
			heart = piece
	var hp := heart.hp
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, dome.position])
	await _until_clear()
	_check(dome.ammo == ammo - 1 and dome.intercepts >= 1, "the dome shoots a mortar shell down")
	_check(heart.hp == hp, "an intercepted shell does not reach the heart")
	if not failed:
		print("ARMS PASS")
	quit(1 if failed else 0)


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode != Commander.Mode.POSSESSING and commander.mode != Commander.Mode.POSSESSED and Time.get_ticks_msec() < deadline:
		await process_frame
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _until_clear() -> void:
	var deadline := Time.get_ticks_msec() + 15000
	await _ticks(4)
	while Simulated.find_all(Shell).size() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	await _ticks(2)


func _reload(slot: int) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var ready := true
		for mortar: Mortar in Simulated.find_all(Mortar):
			if mortar.slot == slot and mortar.wait > 0.0:
				ready = false
		if ready:
			return
		await process_frame


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 15000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
