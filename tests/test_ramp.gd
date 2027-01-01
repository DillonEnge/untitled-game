extends "res://tests/harness.gd"

# A finished pipe stops units, and its ramps take them over. Walks across pipes from all along the river arrive, on foot and on wheels.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	var rules: Rules = Simulated.find_all(Rules)[0]
	var walker: Soldier = Simulated.find_all(Soldier).filter(func(other: Soldier) -> bool: return other.team_slot == me.slot)[0]
	# The first lays the plan and the second finishes it.
	for i in 2:
		Simulated.send_command(director.debug_plant_pipe, [me.slot, -20.0])
		await _ticks(6)
	var pipe: Pipe = Simulated.find_all(Pipe)[0]
	_check(pipe.built() and pipe.ramps.size() >= 3, "a finished pipe has ramps: %d" % pipe.ramps.size())
	# Walked by hand: over a ramp, and against the pipe a length further on.
	await _possess(walker)
	await _until(func() -> bool: return me.possessed == walker and me.mode == Commander.Mode.POSSESSED, 5.0)
	var ramp := pipe.ramps[1]
	var next := Vector3(ramp.x + cos(ramp.y) * 6.0, ramp.y, ramp.z + sin(ramp.y) * 6.0)
	for over: bool in [true, false]:
		var spot := ramp if over else next
		var from := Rules.ramp_spot(spot, 3.4)
		Simulated.send_command(director.debug_teleport, [walker, from])
		await _ticks(6)
		_look_at(Rules.ramp_spot(spot, -40.0) + Vector3(0.0, rules.ground(spot) + 1.0, 0.0))
		await _ticks(4)
		var top := 0.0
		_key(KEY_W, true)
		var until := Match.tick + 120
		while Match.tick < until:
			top = maxf(top, walker.position.y - rules.ground(walker.position))
			await process_frame
		_key(KEY_W, false)
		await _ticks(4)
		var off := Rules.on_ramp(spot, walker.position).z
		if over:
			_check(off < -1.5 and top > 0.8, "a ramp takes a soldier over the pipe: %.2f m past it, %.2f m up" % [-off, top])
		else:
			# The pipe may turn between here and the ramp.
			off = walker.flat(pipe.near_point(walker.position))
			_check(off > 0.4 and off < 1.0, "the pipe stops a soldier %.2f m from its middle" % off)

	# Half of it stands, and only that half stops anybody.
	Simulated.send_command(director.debug_lay_pipe, [me.slot, 2])
	await _ticks(4)
	var view := pipe.find_children("*", "PipeView", true, false)[0] as PipeView
	var end := pipe.stands[-1]
	_check(not pipe.built() and view.laid > 0 and view.laid < view.count and pipe.covers(end, 0.1), "half a pipe is laid: %d of %d lengths" % [view.laid, view.count])
	var pieces: Array[Transform3D] = []
	for leg in range(1, pipe.line.size() - 2):
		pieces.append_array(PipeView.over_hills(pipe.line[leg], pipe.line[leg + 1]))
	var piece := pieces[view.laid - 1]
	_check(absf(Vector2(piece.origin.x - end.x, piece.origin.z - end.z).length() - Rules.PIPE_PIECE * 0.5) < 1.0, "what is solid ends where the last laid length does")
	for i: int in [1, 2]:
		var a := pipe.line[i]
		var b := pipe.line[i + 1]
		var solid_here := i == 1
		var spot := a.lerp(b, 0.1 if i == 1 else 0.9)
		if i == 2 and pipe.stands.size() > 3:
			break
		var across := (b - a).normalized().cross(Vector3.UP)
		var now := rules.off_pipes(spot + across, spot + across * 0.1, 0.4)
		_check((now.distance_to(spot) > 0.4) == solid_here, "the %s part %s" % ["laid" if solid_here else "planned", "is solid" if solid_here else "lets units through"])

	var dice := RandomNumberGenerator.new()
	dice.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 11
	var solid: Array[AABB] = []
	for tree: BoardTree in Simulated.find_all(BoardTree):
		solid.append(_block(tree.position, Rules.TREE_HALF))
	for building: Building in Simulated.find_all(Building):
		solid.append(_block(building.position, Vector3(4.0, 1.0, 3.0)))
	var home := Vector3(Rules.BASE_X * side, 0.0, 0.0)
	solid.append(_block(home, Rules.PLINTH))
	solid.append(_block(home + Vector3(0.0, 0.0, Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF))
	solid.append(_block(home - Vector3(0.0, 0.0, Rules.MACHINE_Z), Vector3.ONE * Rules.MACHINE_HALF))
	solid.append(_block(home - Vector3(0.0, 0.0, 32.4), Vector3(1.65, 1.0, 4.8)))
	solid.append(_block(home - Vector3(Rules.DOME_X * side, 0.0, 0.0), Vector3.ONE * Rules.DOME_HALF))
	for i in 4:
		solid.append(_block(home + Rules.mast_at(i), Vector3.ONE * Rules.MAST_HALF))
	var crossed := 0
	var walks := 0
	var lost := 0
	var slowest := 0
	var asides := 0
	for z: float in [-120.0, -80.0, -45.0, 0.0, 24.0, 60.0, 90.0, 125.0]:
		Simulated.send_command(director.debug_plant_pipe, [me.slot, z])
		await _ticks(4)
		if pipe.line.is_empty():
			continue
		# Finished, and half built.
		for metal: int in [Rules.PIPE_COST, 1 + walks % 3]:
			Simulated.send_command(director.debug_lay_pipe, [me.slot, metal])
			await _ticks(4)
			for pad: float in [0.4, 1.5]:
				var body := 0.22 if pad < 1.0 else 1.0
				for i in 24 if metal == Rules.PIPE_COST else 12:
					var ends: Array[Vector3] = []
					while ends.size() < 2:
						var spot := Vector3(dice.randf_range(8.0, 200.0) * side, 0.0, dice.randf_range(-130.0, 130.0))
						if Rules.bank(spot) * side > 6.0 and not pipe.covers(spot, 3.0) and not solid.any(func(box: AABB) -> bool: return box.grow(pad + 0.9).has_point(spot)):
							ends.append(spot)
					walks += 1
					crossed += 1 if rules.pipe_legs(pipe, ends[0], ends[1]).size() % 2 == 1 else 0
					var at := ends[0]
					var over := Vector3.ZERO
					var rest := Vector3.ZERO
					var track: Array[String] = []
					var steps := int(3.0 * at.distance_to(ends[1]) / 0.2) + 1600
					var began := Time.get_ticks_usec()
					for step in steps:
						if at.distance_to(ends[1]) < 1.2:
							break
						var was := at
						var ahead := rules.way(at, ends[1], pad)
						over = rules.crossing(at, ahead, over, pad)
						track.append("from %s it heads for %s, over %s" % [at, ahead, over])
						var next_at := ahead if over == Vector3.ZERO else over
						# As in Humvee.drive_to(). A step here is 0.2 m, so about a thirtieth of a second.
						rest = rules.rested(rest, at, ends[1], 0.03)
						if rules.stuck(rest):
							next_at = rules.way(at, rules.aside(rest, ends[1]), pad)
							asides += 1
						at = at.move_toward(next_at, 0.2)
						for box in solid:
							at = _out(at, box.grow(body))
						at = rules.dry_spot(rules.off_pipes(was, at, pad))
						if rules.pipe_legs(pipe, was, at).any(func(leg: int) -> bool: return leg < pipe.stands.size()) and not pipe.open.any(func(one: Vector3) -> bool: return absf(Rules.on_ramp(one, at).x) <= Rules.RAMP_TOP.x + 0.4 and absf(Rules.on_ramp(one, at).z) < 1.0):
							_check(false, "nothing goes through the pipe at %s" % at)
					slowest = maxi(slowest, (Time.get_ticks_usec() - began) / steps)
					if at.distance_to(ends[1]) >= 1.2:
						lost += 1
						# Where it went back and forth.
						print("     " + "\n     ".join(track.slice(-4)))
	_check(crossed > 40, "%d of %d walks have to cross" % [crossed, walks])
	_check(lost == 0, "%d of %d walks lost, %d us a step at most, %d steps aside" % [lost, walks, slowest, asides])
	_finish("RAMP")


func _block(center: Vector3, half: Vector3) -> AABB:
	return AABB(Vector3(center.x - half.x, -1.0, center.z - half.z), Vector3(half.x, 1.0, half.z) * 2.0)


# Pushed out through the nearest side.
func _out(at: Vector3, box: AABB) -> Vector3:
	if at.x <= box.position.x or at.x >= box.end.x or at.z <= box.position.z or at.z >= box.end.z:
		return at
	var x := box.position.x if at.x - box.position.x < box.end.x - at.x else box.end.x
	var z := box.position.z if at.z - box.position.z < box.end.z - at.z else box.end.z
	return Vector3(x, at.y, at.z) if absf(x - at.x) < absf(z - at.z) else Vector3(at.x, at.y, z)
