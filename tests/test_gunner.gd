extends "res://tests/harness.gd"

# Soldiers stand in the hatch of a humvee and shoot, on their own or with a player inside, who can also change places with the driver.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(10)
	var foe: Soldier = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot != me.slot)[0]
	for other: Soldier in Simulated.find_all(Soldier):
		if other.team_slot != me.slot:
			await _teleport(other, Vector3(-110.0 * side, 0.05, 70.0))
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	while _men().size() < 4:
		Simulated.send_command(director.debug_spawn_soldier, [me.slot])
		await _ticks(4)
	var ride: Humvee = Simulated.find_all(Humvee)[0]
	await _until(func() -> bool: return ride.belt <= 0.0 and not ride.rolls and _men().all(func(one: Soldier) -> bool: return one.belt <= 0.0), 20.0)
	Simulated.send_command(director.debug_ride, [ride, Vector3(60.0 * side, 0.0, 20.0), Rules.TANK])
	var men := _men().slice(0, 4)
	for man: Soldier in men:
		Simulated.send_command(director.debug_seat, [ride, man])
		await _ticks(2)
	await _ticks(10)
	var up := ride.gunners()
	_check(ride.driver == men[0] and up.size() == Rules.HATCH and not up.has(men[0]), "two stand in the hatch, and the driver does not")
	_check(men.all(func(one: Soldier) -> bool: return one.visible), "everybody aboard is seen")
	_check(up[0].feet().distance_to(up[1].feet()) > 0.5, "side by side")

	# On their own, on the move.
	Simulated.send_command(director.debug_tough, [foe])
	# It shoots back, and sometimes well.
	for man: Soldier in men:
		Simulated.send_command(director.debug_tough, [man])
	await _teleport(foe, Vector3(35.0 * side, 0.05, 26.0))
	var rounds: int = up[0].rounds + up[1].rounds + ride.arms
	var life := foe.hp
	Simulated.send_command(me.send_drive, [ride, Vector3(45.0 * side, 0.0, 20.0)])
	await _until(func() -> bool: return foe.hp < life - 1, 25.0)
	_check(foe.hp < life - 1 and up[0].rounds + up[1].rounds + ride.arms < rounds, "they shoot an enemy from the humvee, and hit")
	var seated: Soldier = men.filter(func(one: Soldier) -> bool: return one != men[0] and not up.has(one))[0]
	_check(seated.rounds == Rules.ROUNDS, "the one on the seat does not")

	# The one who ran dry makes room.
	Simulated.send_command(director.debug_empty, [up[0]])
	Simulated.send_command(director.debug_teleport, [foe, Vector3(-110.0 * side, 0.05, 70.0)])
	await _ticks(6)
	_check(ride.gunners().has(seated) and not ride.gunners().has(up[0]), "one without rounds sits down for another")

	# A player in the driver goes over to the gun, and back.
	await _until(func() -> bool: return ride.duty == Humvee.Duty.HOLD, 10.0)
	Simulated.send_command(me.take_unit, [men[0]])
	await _ticks(4)
	await _land()
	_check(me.possessed == men[0] and me.swap_mate() != null, "at the wheel, with others aboard")
	await _press(KEY_C)
	await _land()
	var man := me.possessed
	_check(man != men[0] and man.ride == ride and man.gunning(), "C goes to the hatch")
	_check(ride.driver == men[0], "the other keeps the wheel")
	var cam := root.get_camera_3d()
	await _ticks(10)
	_check(cam.global_position.distance_to(man.eyes()) < 0.3 and cam.global_position.y > ride.position.y + 1.45, "the view is over the roof: %.2f" % (cam.global_position.y - ride.position.y))
	_check((ride.get_node("Model").find_child("humvee", true, false) as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the humvee is seen from there")
	# Near enough that no round drifts past.
	var target := ride.position + Vector3(-10.0 * side, 0.0, 3.0)
	await _teleport(foe, target + Vector3(0.0, 0.05, 0.0))
	life = foe.hp
	var left := man.rounds
	for i in 6:
		_look_at(foe.position + Vector3(0.0, 0.9, 0.0))
		await _ticks(4)
		_mouse(true)
		await _ticks(2)
		_mouse(false)
		await _ticks(28)
	_check(man.rounds <= left - 5, "a click fires from the hatch: %d" % (left - man.rounds))
	_check(foe.hp < life, "and hits")
	await _press(KEY_C)
	await _land()
	_check(me.possessed == men[0], "C goes back to the wheel")
	Simulated.send_command(director.debug_teleport, [foe, Vector3(-110.0 * side, 0.05, 70.0)])
	var from := ride.position
	_key(KEY_W, true)
	await _ticks(90)
	_key(KEY_W, false)
	_check(ride.flat(from) > 3.0, "and drives")

	# One in the hatch can be shot there.
	var hatched: Soldier = ride.gunners()[0]
	var chest := ride.position + ride.frame() * ride.hatch(hatched) + Vector3(0.0, 1.1, 0.0)
	_check(ride.above(chest + Vector3(8.0, 0.0, 0.0), chest - Vector3(8.0, 0.0, 0.0)) <= 1.0, "a round over the roof meets them")
	_check(ride.above(chest + Vector3(8.0, 1.0, 0.0), chest + Vector3(-8.0, 1.0, 0.0)) > 1.0, "a higher one does not")
	_finish("GUNNERS")


func _men() -> Array:
	return Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == me.slot and one.hp > 0)
