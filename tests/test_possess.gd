extends SceneTree

# Watches the flight from the table into a soldier, and from one soldier into another.
# On a drawn frame the camera may turn and move this much at most: anything more is a cut.
const TURN_PER_FRAME := 0.12

var failed := false
var me: Commander
var director: MatchDirector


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
	me = Simulated.find_all(Commander)[0]
	director = Simulated.find_all(MatchDirector)[0]
	var menu := current_scene.get_node("Menu")
	var mine := Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot)
	var first: Soldier = mine[0]
	var second: Soldier = mine[1]

	# Cancel on the way in.
	Simulated.send_command(me.possess, [first])
	await _ticks(10)
	_check(me.mode == Commander.Mode.POSSESSING and first.owner_id == 0, "the soldier does not obey during the flight")
	_check(not (menu.get("_cross") as Label).visible, "there is no crosshair during the flight")
	_key(KEY_ESCAPE, true)
	await _ticks(4)
	_key(KEY_ESCAPE, false)
	await _ticks(4)
	_check(me.mode == Commander.Mode.TABLE and me.possessed == null and first.possessed_by == 0, "Esc during the flight goes back to the table")

	# Die on the way in.
	Simulated.send_command(director.debug_spawn_soldier, [me.slot])
	await _ticks(6)
	var extra: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot and s != first and s != second:
			extra = s
	Simulated.send_command(me.possess, [extra])
	await _ticks(10)
	Simulated.send_command(director.debug_kill, [extra])
	await _ticks(6)
	_check(me.mode == Commander.Mode.TABLE and me.spectator_left <= 0.0, "a soldier that dies during the flight costs no lockout")

	# All the way in, with walk and fire held the whole time.
	var stood := first.position
	_key(KEY_W, true)
	_mouse(true)
	Simulated.send_command(me.possess, [first])
	await _fly("table to soldier", first)
	_check(first.position.distance_to(stood) < 0.3, "the soldier stands still during the flight")
	_key(KEY_W, false)
	_mouse(false)
	await _ticks(4)
	_check(me.mode == Commander.Mode.POSSESSED and first.owner_id == me.owner_id, "the soldier obeys once the camera lands")

	second.quaternion = Quaternion(Vector3.UP, -PI * 0.5)
	var kept := second.quaternion
	Simulated.send_command(me.hop, [second])
	await _fly("soldier to soldier", second)
	_check(first.owner_id == 0 and first.possessed_by == 0, "a hop lets go of the old soldier")
	_check(second.quaternion.is_equal_approx(kept), "a hop leaves the new soldier facing the way it was")
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _tap(KEY_Q)
	_check(me.mode == Commander.Mode.LEAVING, "hopping at your head starts the flight back to the table")
	await _fly_back("soldier to table")
	_check(me.mode == Commander.Mode.TABLE and me.possessed == null, "the flight back lands on the table")
	Simulated.send_command(me.possess, [second])
	await _ticks(4)
	await _land()
	Simulated.send_command(director.debug_kill, [second])
	await _ticks(6)
	_check(me.mode == Commander.Mode.SPECTATING, "dying under control still costs the lockout")
	if not failed:
		print("POSSESS PASS")
	quit(1 if failed else 0)


# Follows the camera every frame from the view it has now until a few frames after it lands.
func _fly(what: String, soldier: Soldier) -> void:
	var cam := root.get_camera_3d()
	var start := cam.global_position
	var distance := start.distance_to(soldier.global_position)
	var last := cam.global_transform
	var last_fov := cam.fov
	var most_move := 0.0
	var most_turn := 0.0
	var most_fov := 0.0
	var landing := 0.0
	var backward := false
	var frames := 0
	var after := 0
	var deadline := Time.get_ticks_msec() + 10000
	while after < 6 and Time.get_ticks_msec() < deadline:
		await process_frame
		var step := cam.global_position.distance_to(last.origin)
		most_move = maxf(most_move, step)
		most_turn = maxf(most_turn, (-cam.global_basis.z).angle_to(-last.basis.z))
		most_fov = maxf(most_fov, absf(cam.fov - last_fov))
		if cam.global_position.distance_to(soldier.global_position) > last.origin.distance_to(soldier.global_position) + 0.05:
			backward = true
		if me.mode == Commander.Mode.POSSESSED:
			if after == 0:
				landing = step
			after += 1
		elif me.mode == Commander.Mode.POSSESSING:
			frames += 1
		last = cam.global_transform
		last_fov = cam.fov
	print("     %s: %.0f m in %d frames, most %.2f m, %.3f rad, %.2f fov in a frame, %.3f m on landing" % [what, distance, frames, most_move, most_turn, most_fov, landing])
	_check(frames > 10, "%s: the camera flies" % what)
	# The ease peaks at 1.875 times the average speed.
	_check(most_move < distance / frames * 1.875 * 1.6 + 0.05, "%s: no jump in place" % what)
	_check(most_turn < TURN_PER_FRAME and most_fov < 2.0, "%s: no jump in aim or zoom" % what)
	_check(landing < 0.1, "%s: the landing is not a cut" % what)
	_check(not backward, "%s: the camera only gets closer" % what)
	_check(cam.global_position.distance_to(soldier.global_position + Vector3(0.0, Rules.EYE_H, 0.0)) < 0.2 and is_equal_approx(cam.fov, Rules.SOLDIER_FOV), "%s: it ends in the soldier's eyes" % what)


# Follows the camera from the soldier back to the seat.
func _fly_back(what: String) -> void:
	var cam := root.get_camera_3d()
	var seat := FocusHead.seat(me.slot)
	var start := cam.global_position
	var distance := start.distance_to(seat)
	var last := cam.global_transform
	var last_fov := cam.fov
	var most_move := 0.0
	var most_turn := 0.0
	var most_fov := 0.0
	var landing := 0.0
	var backward := false
	var frames := 0
	var after := 0
	var deadline := Time.get_ticks_msec() + 10000
	while after < 6 and Time.get_ticks_msec() < deadline:
		await process_frame
		var step := cam.global_position.distance_to(last.origin)
		most_move = maxf(most_move, step)
		most_turn = maxf(most_turn, (-cam.global_basis.z).angle_to(-last.basis.z))
		most_fov = maxf(most_fov, absf(cam.fov - last_fov))
		if cam.global_position.distance_to(seat) > last.origin.distance_to(seat) + 0.05:
			backward = true
		if me.mode == Commander.Mode.TABLE:
			if after == 0:
				landing = step
			after += 1
		elif me.mode == Commander.Mode.LEAVING:
			frames += 1
		last = cam.global_transform
		last_fov = cam.fov
	print("     %s: %.0f m in %d frames, most %.2f m, %.3f rad, %.2f fov in a frame, %.3f m on landing" % [what, distance, frames, most_move, most_turn, most_fov, landing])
	_check(frames > 10, "%s: the camera flies" % what)
	_check(most_move < distance / maxf(float(frames), 1.0) * 1.875 * 1.6 + 0.05, "%s: no jump in place" % what)
	_check(most_turn < TURN_PER_FRAME and most_fov < 2.0, "%s: no jump in aim or zoom" % what)
	_check(landing < 0.1, "%s: the landing is not a cut" % what)
	_check(not backward, "%s: the camera only gets closer to the seat" % what)
	_check(cam.global_position.distance_to(seat) < 0.2 and is_equal_approx(cam.fov, Rules.CAM_FOV), "%s: it ends at the seat" % what)


func _look_at(at: Vector3) -> void:
	var rig := current_scene.get_node("MacroRig")
	var dir := root.get_camera_3d().global_position.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


func _tap(key: Key) -> void:
	_key(key, true)
	await _ticks(6)
	_key(key, false)
	await _ticks(6)


func _land() -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while me.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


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
