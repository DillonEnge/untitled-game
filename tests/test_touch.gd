extends SceneTree

# Plays with finger events only, as a phone would.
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
	var pad := current_scene.get_node("TouchPad")
	var rig := current_scene.get_node("MacroRig")
	_check(not pad.visible, "the touch controls stay hidden without a touch screen")
	pad.visible = true
	await process_frame
	await process_frame
	_tap(pad._buttons["bridge"].get_global_rect().get_center())
	await _ticks(4)
	_check(pad.held["bridge"] and Simulated.find_all(Bridge).is_empty(), "Bridge waits for a spot")
	_tap(root.get_camera_3d().unproject_position(Vector3(0.0, 0.0, 10.0)))
	await _ticks(12)
	_check(me.mode == Commander.Mode.TABLE and Simulated.find_all(Bridge).size() == 1 and not pad.held["bridge"], "the next tap plans a bridge there")
	_tap(root.get_camera_3d().unproject_position(soldier.global_position + Vector3(0.0, 0.6, 0.0)))
	await _ticks(12)
	await _land(me)
	_check(me.mode == Commander.Mode.POSSESSED and me.possessed == soldier, "tapping a soldier possesses it")
	if me.mode != Commander.Mode.POSSESSED:
		quit(1)
		return
	soldier = me.possessed
	var start := soldier.position
	pad.stick = Vector2(0.0, -1.0)
	await _ticks(20)
	pad.stick = Vector2.ZERO
	await _ticks(4)
	_check(soldier.position.x < start.x - 0.3, "pushing the stick up walks toward the enemy base")
	var yaw: float = rig.get("_yaw")
	_drag(Vector2(900, 300), Vector2(-200, 0))
	await process_frame
	_check(float(rig.get("_yaw")) > yaw + 0.5, "dragging on the right side turns the view")
	yaw = rig.get("_yaw")
	_drag(Vector2(400, 300), Vector2(-200, 0))
	await process_frame
	_check(is_equal_approx(float(rig.get("_yaw")), yaw), "dragging on the left side does not turn the view")
	# The web export can report a wild relative while a second finger is down. Aim follows the finger's own movement.
	var pitch: float = rig.get("_pitch")
	_touch(Vector2(900, 300), true)
	var lie := InputEventScreenDrag.new()
	lie.index = 0
	lie.position = Vector2(900, 310)
	lie.relative = Vector2(0, 400)
	Input.parse_input_event(lie)
	Input.flush_buffered_events()
	await process_frame
	_check(absf(float(rig.get("_pitch")) - pitch) < 0.2, "a wild drag reading does not slam the aim up or down")
	_touch(Vector2(900, 310), false)
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X + 12.0, 0.05, 12.0)])
	await _ticks(6)
	var heart := _enemy_heart()
	_look_at(heart.global_position + Vector3(0.0, 1.6, 0.0))
	await _ticks(4)
	var before := heart.hp
	_touch(Vector2(900, 300), true)
	await _ticks(8)
	_touch(Vector2(900, 300), false)
	_check(is_equal_approx(heart.hp, before), "a finger that looks around does not shoot")
	var on_stick: Vector2 = pad._base.get_global_rect().get_center()
	_touch(on_stick, true)
	await _ticks(8)
	_check(is_equal_approx(heart.hp, before), "a finger on the stick does not shoot")
	var on_fire: Vector2 = pad._buttons["fire"].get_global_rect().get_center()
	_touch(on_fire, true, 1)
	await _ticks(4)
	_touch(on_fire, false, 1)
	await _ticks(8)
	_check(heart.hp < before, "Fire shoots the enemy heart while another finger holds the stick")
	before = heart.hp
	await _ticks(30)
	_check(is_equal_approx(heart.hp, before), "letting go of Fire stops the shooting")
	# A finger that slid onto the menu before lifting still lets go.
	_touch(on_fire, true, 1)
	_touch(current_scene.get_node("Menu")._settings.get_global_rect().get_center(), false, 1)
	_check(not pad.held["fire"], "a finger lifted over the menu lets go of Fire")
	_touch(on_stick, false)
	_check(not pad._buttons.has("leave"), "there is no Leave button")
	# Face a clear direction: not the head, and not another soldier.
	rig.set("_yaw", 0.0)
	rig.set("_pitch", -0.1)
	await _ticks(4)
	pad.held["hop"] = true
	await _ticks(4)
	pad.held["hop"] = false
	await _ticks(8)
	_check(me.mode == Commander.Mode.POSSESSED and me.possessed == soldier, "Hop while facing away from your head stays in the soldier")
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	pad.held["hop"] = true
	await _ticks(4)
	pad.held["hop"] = false
	await _ticks(8)
	var deadline := Time.get_ticks_msec() + 10000
	while me.mode == Commander.Mode.LEAVING and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(me.mode == Commander.Mode.TABLE, "Hop while facing your head returns to the table")
	var turn: float = rig.get("_turn")
	_drag(Vector2(640, 360), Vector2(150, 0))
	await process_frame
	_check(not is_equal_approx(float(rig.get("_turn")), turn), "dragging on the table turns the head")
	if not failed:
		print("TOUCH PASS")
	quit(1 if failed else 0)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	_touch(at, false)


func _touch(at: Vector2, pressed: bool, finger := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(from: Vector2, by: Vector2) -> void:
	_touch(from, true)
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = from + by
	event.relative = by
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	_touch(from + by, false)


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


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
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
