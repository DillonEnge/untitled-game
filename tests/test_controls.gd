extends SceneTree

# Plays with real key and mouse events, as a person would.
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
	root.size = Vector2i(1280, 720)
	await process_frame
	var me: Commander = Simulated.find_all(Commander)[0]
	var soldier: Soldier = Simulated.find_all(Soldier)[0]
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var code: LineEdit = current_scene.get_node("Menu").get("_code")
	_point_at(soldier.global_position)
	code.grab_focus()
	await _tap(KEY_E)
	_check(me.mode == Commander.Mode.TABLE, "typing E in the room code does not possess")
	code.release_focus()
	await _tap(KEY_E)
	await _land(me)
	_check(me.mode == Commander.Mode.POSSESSED, "pointing at a soldier and pressing E possesses it")
	if me.mode != Commander.Mode.POSSESSED:
		quit(1)
		return
	soldier = me.possessed
	_check((soldier.get_node("Glow") as Node3D).visible, "the possessed soldier shows its glow")
	await _check_player_overhead(me)
	var start := soldier.position
	_key(KEY_W, true)
	await _ticks(20)
	_key(KEY_W, false)
	await _ticks(4)
	_check(soldier.position.x < start.x - 0.3, "W walks toward the enemy base")
	await process_frame
	var locked: Node3D = null
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == me.slot:
			locked = head.get_node("View")
	_check(locked.visible and locked.global_position.distance_to(FocusHead.seat(me.slot)) < 0.05, "the head stays visible at its seat after the soldier moves")
	_check((-locked.global_basis.z).dot(locked.global_position.direction_to(soldier.global_position)) > 0.99, "the head stays locked on the possessed soldier")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(0.0, 0.05, 5.0)])
	await _ticks(6)
	await _tap(KEY_F)
	_check(me.carry_oil == 1, "F scoops oil anywhere along the river")
	var other: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot and s != soldier:
			other = s
	# Face the other soldier away from the aim, so a hop that copied the old look would show.
	other.quaternion = Quaternion(Vector3.UP, -PI * 0.5)
	var kept := other.quaternion
	_look_at(other.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	await _tap(KEY_Q)
	await _land(me)
	_check(me.possessed == other, "aiming at a soldier across the field and pressing Q hops to it")
	_check(other.quaternion.is_equal_approx(kept), "a hop leaves the new soldier facing the way it was")
	soldier = me.possessed
	await _check_gun(me, director)
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.TABLE_HX + 0.5, 0.05, 12.0)])
	await _ticks(6)
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	_check(soldier.position.x >= -Rules.TABLE_HX and soldier.position.y > -0.1, "a soldier cannot walk off the table")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(0.0, 0.05, 5.0)])
	await _ticks(6)
	await _tap(KEY_F)
	_check(me.carry_oil == 1, "F scoops oil before leaving")
	await _tap(KEY_ESCAPE)
	_check(me.mode == Commander.Mode.POSSESSED, "Esc does not leave a soldier")
	_look_at(other.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	await _tap(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED, "hopping while facing away from your head stays in the soldier")
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _tap(KEY_Q)
	await _land_table(me)
	_check(me.mode == Commander.Mode.TABLE, "hopping while facing your head returns to the table")
	_check(me.carry_oil == 0, "leaving the soldier drops carried oil")
	Simulated.send_command(director.debug_hurt_heart, [_enemy_heart(), 100])
	var menu := current_scene.get_node("Menu")
	var deadline := Time.get_ticks_msec() + 5000
	while not (menu.get("_again") as Button).visible and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	_check(str((menu.get("_line") as Label).text).begins_with("You win"), "the winner is told")
	(menu.get("_again") as Button).pressed.emit()
	deadline = Time.get_ticks_msec() + 10000
	while Simulated.find_all(Commander).is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(Simulated.find_all(Commander).size() == 1, "New match starts another match")
	if not failed:
		print("CONTROLS PASS")
	quit(1 if failed else 0)


# The possessing player's own head stays over the table and faces the soldier.
func _check_player_overhead(me: Commander) -> void:
	var rig := current_scene.get_node("MacroRig")
	var yaw: float = rig.get("_yaw")
	var view: Node3D = null
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == me.slot:
			view = head.get_node("View")
	_look_at(view.global_position)
	await process_frame
	await process_frame
	var cam := root.get_camera_3d()
	_check(view.visible, "your own head is over the table while you possess a soldier")
	_check((-cam.global_basis.z).dot(cam.global_position.direction_to(view.global_position)) > 0.99, "you can look up at it")
	_check((-view.global_basis.z).dot(view.global_position.direction_to(cam.global_position)) > 0.99, "it looks at your soldier")
	var eyes := view.get_node("Eyes").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var face := eyes.global_transform * eyes.get_aabb().get_center()
	_check(face.distance_to(cam.global_position) < view.global_position.distance_to(cam.global_position), "its face is on the side you see")
	_check(view.global_position.distance_to(FocusHead.seat(me.slot)) < 0.05, "the head stays at its seat")
	rig.set("_yaw", yaw)
	rig.set("_pitch", -0.1)


func _check_gun(me: Commander, director: MatchDirector) -> void:
	var soldier := me.possessed
	var heart := _enemy_heart()
	var chest := Vector3(0.0, 1.6, 0.0)
	# Beside the enemy base, clear of its dome.
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X + 12.0, 0.05, 12.0)])
	await _ticks(6)
	_look_at(heart.position + chest)
	var before := heart.hp
	await _shoot(4)
	_check(before - heart.hp == Rules.GUN_DAMAGE, "a click shoots the enemy heart once")
	before = heart.hp
	var started := Match.tick
	await _shoot(60)
	var most := ceili((Match.tick - started) / float(Engine.physics_ticks_per_second) / Rules.GUN_RELOAD) + 1
	_check(before - heart.hp >= 2 and before - heart.hp <= most, "holding fires again after each reload")
	Simulated.send_command(director.debug_spawn_soldier, [1])
	await _ticks(6)
	var enemy: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == 1:
			enemy = s
	_check(enemy != null, "an enemy soldier can be spawned for debugging")
	if enemy == null:
		return
	# Halfway along the shot, the enemy takes the bullet meant for the heart.
	var between := soldier.position.lerp(heart.position, 0.5)
	Simulated.send_command(director.debug_teleport, [enemy, Vector3(between.x, 0.05, between.z)])
	await _ticks(30)
	_look_at(enemy.position + Vector3(0.0, 0.6, 0.0))
	before = heart.hp
	var hp := enemy.hp
	await _shoot(4)
	_check(hp - enemy.hp == Rules.GUN_DAMAGE, "a shot hurts the enemy soldier it meets")
	_check(heart.hp == before, "the soldier it meets stops the shot")
	var friend: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot and s != soldier:
			friend = s
	between = soldier.position.lerp(enemy.position, 0.5)
	Simulated.send_command(director.debug_teleport, [friend, Vector3(between.x, 0.05, between.z)])
	await _ticks(30)
	hp = friend.hp
	var enemy_hp := enemy.hp
	await _shoot(4)
	_check(friend.hp == hp and enemy.hp == enemy_hp, "your own soldier blocks the shot unhurt")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X + Rules.GUN_RANGE + 5.0, 0.05, 14.0)])
	await _ticks(30)
	_look_at(heart.position + chest)
	before = heart.hp
	await _shoot(4)
	_check(heart.hp == before, "a shot stops at the gun's range")
	Simulated.send_command(director.debug_teleport, [friend, Vector3(40.0, 0.05, 20.0)])


func _shoot(ticks: int) -> void:
	await _ticks(30)
	_mouse(true)
	await _ticks(ticks)
	_mouse(false)
	await _ticks(6)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _look_at(at: Vector3) -> void:
	var rig := current_scene.get_node("MacroRig")
	var dir := root.get_camera_3d().global_position.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


func _enemy_heart() -> Heart:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == 1:
			return heart
	return null


func _point_at(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_camera_3d().unproject_position(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	_key(key, true)
	await _ticks(6)
	_key(key, false)
	await _ticks(6)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _land_table(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.LEAVING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
