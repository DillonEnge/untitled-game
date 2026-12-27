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
	_check(me.mode == 0, "typing E in the room code does not possess")
	code.release_focus()
	await _tap(KEY_E)
	_check(me.mode == 1, "pointing at a soldier and pressing E possesses it")
	if me.mode != 1:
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
	_look_at(other.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	await _tap(KEY_Q)
	_check(me.possessed == other, "aiming at a soldier across the field and pressing Q hops to it")
	soldier = me.possessed
	_look_at(Vector3(-Rules.TABLE_HX, 1.2, soldier.position.z))
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X, 0.05, 1.5)])
	await _ticks(6)
	var heart := _enemy_heart()
	var before := heart.hp
	_key(KEY_C, true)
	await _ticks(30)
	_key(KEY_C, false)
	await _ticks(4)
	_check(before - heart.hp == Rules.SHOT_DAMAGE, "one press of C lands one strike")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.TABLE_HX + 0.5, 0.05, 12.0)])
	await _ticks(6)
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	_check(soldier.position.x >= -Rules.TABLE_HX and soldier.position.y > -0.1, "a soldier cannot walk off the table")
	await _tap(KEY_ESCAPE)
	_check(me.mode == 0, "Esc returns to the table")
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


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
