extends "res://tests/harness.gd"

# A possessed soldier gets into a humvee, steers it, and gets out. A driver can also be possessed from the table.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var soldier := _own_soldier()
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _ticks(6)
	var humvee: Humvee = Simulated.find_all(Humvee)[0]
	await _teleport(soldier, humvee.position + Vector3(-3.0 * side, 0.05, 0.0))
	await _possess(soldier)
	await _land()
	_check(soldier.ride == null, "the E that possessed the soldier does not also board")
	await _press(KEY_E)
	_check(soldier.ride == humvee and humvee.driver == soldier, "E gets into the humvee")
	_check(humvee.owner_id == me.owner_id, "the player holds the wheel")
	var cam := root.get_camera_3d()
	_check(cam.global_position.distance_to(humvee.global_position) < 3.0 and cam.global_position.y < humvee.global_position.y + 1.5, "the view is from the driver's seat")
	_check((rig_hands().get("_cab") as Node3D).visible, "the cab is round it")

	# Its first heading is where it was built to face. Turn it toward the river, on open ground.
	var rig := current_scene.get_node("MacroRig")
	var yaw: float = rig.get("_yaw")
	var from := humvee.position
	_key(KEY_W, true)
	await _ticks(90)
	var straight := Vector2(humvee.position.x - from.x, humvee.position.z - from.z).length()
	_check(straight > 6.0, "W drives, and drives faster than a walk")
	var heading := humvee.quaternion
	_key(KEY_A, true)
	await _ticks(30)
	_key(KEY_A, false)
	_check(heading.angle_to(humvee.quaternion) > 0.4, "A turns the humvee")
	await process_frame
	_check(absf(angle_difference(yaw, float(rig.get("_yaw")))) > 0.4, "the view turns with it")
	_key(KEY_W, false)
	await _ticks(120)
	_check(absf(humvee.speed) < 0.1, "letting go stops it")

	await _press(KEY_E)
	_check(soldier.ride == null and humvee.driver == null and humvee.owner_id == 0, "E gets out and lets go of the wheel")
	_check(me.mode == Commander.Mode.POSSESSED and me.possessed == soldier, "the player is on foot in the same soldier")
	from = humvee.position
	_key(KEY_W, true)
	await _ticks(30)
	_key(KEY_W, false)
	_check(humvee.position.distance_to(from) < 0.3, "an empty humvee stays put")

	# Back at the table, a driver can be possessed. A humvee stops at the oil and crosses on a bridge.
	await _teleport(soldier, humvee.position + Vector3(0.0, 0.05, 2.5))
	await _press(KEY_E)
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()
	_check(me.mode == Commander.Mode.TABLE and soldier.ride == humvee and humvee.owner_id == 0, "leaving keeps the driver in its seat")
	_point_at(humvee.global_position)
	await _ticks(4)
	await _press(KEY_E)
	await _land()
	_check(me.mode == Commander.Mode.POSSESSED and me.possessed == soldier and humvee.owner_id == me.owner_id, "a driver can be possessed from the table")
	_finish("DRIVE")


func rig_hands() -> Node3D:
	return current_scene.get_node("MacroRig").get("hands")
