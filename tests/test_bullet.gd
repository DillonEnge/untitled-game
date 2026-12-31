extends "res://tests/harness.gd"

# A round is on its way for a while, lands on a plate from 10 m and ever wider beyond, and has no last meter. Soldiers without a
# player miss now and then, and hit the head only by chance.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	var side := 1.0 if me.slot == 0 else -1.0
	var shooter := _own_soldier()
	var from := Vector3(110.0 * side, 0.05, 60.0)
	await _teleport(shooter, from)
	await _possess(shooter)
	await _land()
	# Along the table, high enough to meet nothing.
	_look_at(root.get_camera_3d().global_position + Vector3(0.0, 0.12, -1.0))
	await _ticks(4)
	var spread := {10: 0.0, 20: 0.0, 40: 0.0}
	var last := {}
	var began := {}
	var far := 0.0
	var way := (-root.get_camera_3d().global_basis.z).normalized()
	_mouse(true)
	var until := Match.tick + 60 * 7
	while Match.tick < until:
		await physics_frame
		for bullet: Bullet in Simulated.find_all(Bullet):
			var gone := (bullet.position - bullet.start).dot(way)
			var off := (bullet.position - bullet.start - way * gone).length()
			var id := bullet.get_instance_id()
			var old: Vector2 = last.get(id, Vector2.ZERO)
			for mark: int in spread:
				if old.x < mark and gone >= mark:
					spread[mark] = maxf(spread[mark], off * pow(mark / gone, 2.0))
			last[id] = Vector2(gone, off)
			began[id] = began.get(id, Match.tick)
			far = maxf(far, gone)
	_mouse(false)
	_check(last.size() >= 10, "%d rounds were seen on their way" % last.size())
	_check(spread[10] > 0.03 and spread[10] < 0.2, "from 10 m they land within %.2f m" % spread[10])
	_check(spread[20] > spread[10] * 2.0 and spread[40] > spread[20] * 2.0 and spread[40] < 2.6, "from 20 m within %.2f m and from 40 m within %.2f m" % [spread[20], spread[40]])
	_check(far > 90.0, "and they fly on: %.0f m" % far)

	# Two soldiers of each side, by themselves.
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _until(func() -> bool: return Simulated.find_all(Soldier).any(func(s: Soldier) -> bool: return s.team_slot != me.slot), 5.0)
	var foe: Soldier = Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot != me.slot)[0]
	var guard := _own_soldier(shooter)
	for one: Soldier in [foe, guard]:
		Simulated.send_command(director.debug_tough, [one])
	await _teleport(shooter, Vector3(200.0 * side, 0.05, -100.0))
	await _teleport(guard, from)
	await _teleport(foe, from + Vector3(0.0, 0.0, -13.0))
	var hp := foe.hp
	await _until(func() -> bool: return guard.rounds <= 0, 40.0)
	await _ticks(20)
	var hits := hp - foe.hp
	_check(guard.rounds <= 0 and hits > 0 and hits < Rules.ROUNDS, "from 13 m a guard hits with some of its rounds: %d of %d, helmet %s" % [hits, Rules.ROUNDS, "on" if foe.helmet else "off"])
	_finish("BULLET")
