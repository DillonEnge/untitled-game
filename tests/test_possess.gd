extends "res://tests/harness.gd"

# Watches the way from the table into a soldier, and from one soldier into another.
# On a drawn frame the camera may turn this much at most. It jumps once, and the rush has to hide that.
const TURN_PER_FRAME := 0.12


func _run() -> void:
	if not await _boot():
		return
	var hud := current_scene.get_node("Hud")
	var mine := Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot)
	var first: Soldier = mine[0]
	var second: Soldier = mine[1]

	# Cancel on the way in.
	await _possess(first)
	await _ticks(10)
	_check(me.mode == Commander.Mode.POSSESSING and first.owner_id == 0, "the soldier does not obey during the flight")
	_check(not (hud.get("_cross") as Control).visible, "there is no crosshair during the flight")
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
	await _possess(extra)
	await _ticks(10)
	Simulated.send_command(director.debug_kill, [extra])
	await _ticks(6)
	_check(me.mode == Commander.Mode.TABLE and me.spectator_left <= 0.0, "a soldier that dies during the flight costs no lockout")

	# All the way in, with walk and fire held the whole time.
	var stood := first.position
	await _aim_at(first)
	_key(KEY_E, true)
	_key(KEY_W, true)
	_mouse(true)
	await _fly("table to soldier", first)
	_key(KEY_E, false)
	_check(first.position.distance_to(stood) < 0.3, "the soldier stands still during the flight")
	_key(KEY_W, false)
	_mouse(false)
	await _ticks(4)
	_check(me.mode == Commander.Mode.POSSESSED and first.owner_id == me.owner_id, "the soldier obeys once the camera lands")

	second.quaternion = Quaternion(Vector3.UP, -PI * 0.5)
	var kept := second.quaternion
	await _aim_at(second)
	_key(KEY_Q, true)
	await _fly("soldier to soldier", second)
	_key(KEY_Q, false)
	_check(first.owner_id == 0 and first.possessed_by == 0, "a hop lets go of the old soldier")
	_check(second.quaternion.is_equal_approx(kept), "a hop leaves the new soldier facing the way it was")
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	_check(me.mode == Commander.Mode.LEAVING, "hopping at your head starts the flight back to the table")
	await _fly_back("soldier to table")
	_check(me.mode == Commander.Mode.TABLE and me.possessed == null, "the flight back lands on the table")
	await _possess(second)
	await _ticks(4)
	await _land()
	# Others die with it, as under a rocket.
	Simulated.send_command(director.debug_hurt_units, [me.slot, 50, 0])
	await _ticks(6)
	_check(me.mode == Commander.Mode.SPECTATING, "dying under control still costs the lockout")
	# The view flies off with the head, and its signal fades until the player is back at the table.
	var cam := root.get_camera_3d()
	var died := cam.global_position
	var fade := current_scene.get_node("Signal")
	var rig := current_scene.get_node("MacroRig")
	await _until(func() -> bool: return not (rig._head as Dictionary).is_empty(), 1.0)
	var early: float = fade.lost
	var far := 0.0
	var turned := 0.0
	# All of the turn: a head that only rolls onto its side still looks the same way.
	var faced := cam.global_basis.get_rotation_quaternion()
	while me.mode == Commander.Mode.SPECTATING:
		far = maxf(far, cam.global_position.distance_to(died))
		turned = maxf(turned, cam.global_basis.get_rotation_quaternion().angle_to(faced))
		_check(cam.global_position.y < Rules.GLASS_H, "the view stays with the head") if cam.global_position.y >= Rules.GLASS_H else null
		early = minf(early, fade.lost)
		await process_frame
	_check(far > 0.5 and far < 15.0 and turned > 0.2, "the view flies with the head: %.1f m, turned %.1f" % [far, turned])
	_check(early < 0.6 and fade.lost > 0.9, "its signal fades: from %.2f to %.2f" % [early, fade.lost])
	_check(me.mode == Commander.Mode.TABLE and me.cut_left > 0.0, "then the player is back at the table, as after a cut")
	_finish("POSSESS")


# Follows the camera every frame from the view it has now until a few frames after it lands.
func _fly(what: String, soldier: Soldier) -> void:
	var cam := root.get_camera_3d()
	var start := cam.global_position
	var distance := start.distance_to(soldier.global_position)
	var last := cam.global_transform
	var last_fov := cam.fov
	var jumps := 0
	var hidden := false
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
		if step > 1.0:
			jumps += 1
			hidden = float(current_scene.get_node("Signal").get("rush")) > 0.99
		else:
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
	_check(jumps == 1 and hidden, "%s: it jumps once, and the rush hides it" % what)
	_check(most_move < 0.1, "%s: else it stays where it is" % what)
	_check(most_turn < TURN_PER_FRAME and most_fov < 6.0, "%s: no jump in aim or zoom" % what)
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
	var jumps := 0
	var hidden := false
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
		if step > 1.0:
			jumps += 1
			hidden = float(current_scene.get_node("Signal").get("rush")) > 0.99
		else:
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
	_check(jumps == 1 and hidden, "%s: it jumps once, and the rush hides it" % what)
	_check(most_move < 0.1, "%s: else it stays where it is" % what)
	_check(most_turn < TURN_PER_FRAME and most_fov < 6.0, "%s: no jump in aim or zoom" % what)
	_check(landing < 0.1, "%s: the landing is not a cut" % what)
	_check(not backward, "%s: the camera only gets closer to the seat" % what)
	_check(cam.global_position.distance_to(seat) < 0.2 and is_equal_approx(cam.fov, Ui.table_fov(root.get_visible_rect().size)), "%s: it ends at the seat" % what)
