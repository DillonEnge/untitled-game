extends "res://tests/harness.gd"

# Nothing walks through a base. A soldier walked straight at each solid piece stops outside it.
# Units stand on the plates and rise over the curbs.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	var rules: Rules = Simulated.find_all(Rules)[0]
	var walker: Soldier = Simulated.find_all(Soldier).filter(func(other: Soldier) -> bool: return other.team_slot == me.slot)[0]
	var home := Vector3(Rules.BASE_X * side, 0.0, 0.0)
	_check(absf(rules.floor_y(home + Vector3(13.0, 0.0, 5.0)) - Rules.DECK_Y) < 0.01, "units stand on the plates")
	_check(rules.floor_y(home + Vector3(Rules.PAD.x + 0.3, 0.0, 15.0)) > 0.3 and rules.floor_y(home + Vector3(Rules.PAD.x + 2.0, 0.0, 15.0)) < 0.05, "a curb lifts them, and the field beside it does not")
	await _possess(walker)
	await _until(func() -> bool: return me.possessed == walker and me.mode == Commander.Mode.POSSESSED, 5.0)
	# Piece, middle, and half its size as a walker meets it.
	for solid: Array in [
		["the plinth", home, Rules.PLINTH],
		["the forge", home + Vector3(0, 0, -Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF],
		["the still", home + Vector3(0, 0, Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF],
		["the dome", home + Vector3(-Rules.DOME_X * side, 0, 0), Vector3.ONE * Rules.DOME_HALF],
		["a mast", home + Rules.mast_at(0), Vector3.ONE * Rules.MAST_HALF],
	]:
		var middle := solid[1] as Vector3
		var half := solid[2] as Vector3
		for way: Vector3 in [Vector3(side, 0, 0), Vector3(-side, 0, 0)]:
			var from := middle - way * (half.x + 1.2)
			Simulated.send_command(director.debug_teleport, [walker, from])
			await _ticks(4)
			_look_at(from + way * 50.0)
			await _ticks(4)
			_key(KEY_W, true)
			await _ticks(60)
			_key(KEY_W, false)
			await _ticks(4)
			var gap := absf(walker.position.x - middle.x) - half.x
			_check(gap > 0.0 and gap < 0.8, "%s stops a walker, %.2f m from it" % [solid[0], gap])
	# The way orders lead: soldiers and humvees between spots all around the base, always there in the end.
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for pad: float in [0.4, 1.5]:
		var lost := 0
		for i in 150:
			var ends: Array[Vector3] = []
			while ends.size() < 2:
				var spot := home + Vector3(dice.randf_range(-34.0, 34.0), 0.0, dice.randf_range(-42.0, 42.0))
				if not _inside(home, side, spot, pad + 0.9):
					ends.append(spot)
			var at := ends[0]
			for step in 800:
				if at.distance_to(ends[1]) < 1.2:
					break
				at = at.move_toward(rules.way(at, ends[1], pad), 0.2)
				# The body slides along what it touches.
				for solid in _solids(side):
					var off: Vector3 = at - home - (solid[0] as Vector3)
					var deep := (solid[1] as Vector3) + Vector3.ONE * (0.22 if pad < 1.0 else 1.1) - off.abs()
					if deep.x > 0.0 and deep.z > 0.0:
						if deep.x < deep.z:
							at.x += deep.x * signf(off.x)
						else:
							at.z += deep.z * signf(off.z)
			if at.distance_to(ends[1]) >= 1.2:
				lost += 1
				print("     lost %s to %s at %s" % [ends[0] - home, ends[1] - home, at - home])
		_check(lost == 0, "150 ways around the base with room %.1f: %d lost" % [pad, lost])
	_finish("BASE")


func _inside(home: Vector3, side: float, at: Vector3, room: float) -> bool:
	for solid in _solids(side):
		var off := (at - home - (solid[0] as Vector3)).abs()
		if off.x < (solid[1] as Vector3).x + room and off.z < (solid[1] as Vector3).z + room:
			return true
	# Trees near the base are tests/test_woods.gd's.
	return Simulated.find_all(BoardTree).any(func(tree: BoardTree) -> bool: return room > 0.3 and maxf(absf(at.x - tree.position.x), absf(at.z - tree.position.z)) < 2.4 + room)


# Each from the heart, with half its size.
func _solids(side: float) -> Array[Array]:
	var solids: Array[Array] = [[Vector3.ZERO, Rules.PLINTH], [Vector3(0, 0, -Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF], [Vector3(0, 0, Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF], [Vector3(0, 0, -32.4), Vector3(1.65, 1.0, 4.8)], [Vector3(-Rules.DOME_X * side, 0, 0), Vector3.ONE * Rules.DOME_HALF]]
	for i in 4:
		solids.append([Rules.mast_at(i), Vector3.ONE * Rules.MAST_HALF])
	return solids
