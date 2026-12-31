extends "res://tests/harness.gd"

# Hills are the same for both sides and for the match and its picture, and they hide what is behind them.
# Rounds run out and come back without an order. The jet swings with a move, and the case of a heart spills its liquid once.


func _run() -> void:
	level = false
	if not await _boot():
		return
	await _dismiss_workers()
	await process_frame
	var rules: Rules = Simulated.find_all(Rules)[0]
	_check(rules.ground_seed != 0, "a match has hills")
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var same := true
	var fair := true
	var high := 0.0
	for i in 400:
		var at := Vector3(dice.randf_range(-269.0, 269.0), 0.0, dice.randf_range(-143.0, 143.0))
		var tall := rules.ground(at)
		high = maxf(high, tall)
		same = same and absf(tall - WarView.ground(at)) < 0.01
		fair = fair and absf(tall - rules.ground(Vector3(-at.x, 0.0, -at.z))) < 0.01
	_check(same, "the ground is drawn where the match has it")
	_check(fair, "both sides have the same hills")
	_check(high > 5.0 and high <= Rules.HILL_TOP + 0.01, "the highest of them is %.1f m" % high)
	for piece: Script in [Machine, Heart, Dome]:
		for node: Node3D in Simulated.find_all(piece):
			_check(rules.ground(node.position) < 0.05, "a base stands on level ground")

	# The steepest rise between two points stops sight. The same points without hills do not.
	var hidden := false
	for i in 400:
		var from := Vector3(dice.randf_range(20.0, 250.0), 0.0, dice.randf_range(-130.0, 130.0))
		var to := from + Vector3(40.0, 0.0, 0.0).rotated(Vector3.UP, dice.randf() * TAU)
		if absf(to.x) < 260.0 and absf(to.z) < 135.0 and rules.blocker(rules.on_ground(from) + Vector3(0.0, 1.15, 0.0), rules.on_ground(to) + Vector3(0.0, 0.6, 0.0)) == "hill":
			hidden = true
			break
	_check(hidden, "a hill hides what is behind it")

	# Ramps lie on the ground under them, and go down into it all round.
	for z: float in [-60.0, 60.0]:
		for i in 2:
			Simulated.send_command(director.debug_plant_pipe, [0 if z < 0.0 else 1, z])
			await _ticks(6)
	var gap := -9.0
	var steep := 0.0
	var ramps := 0
	for pipe: Pipe in Simulated.find_all(Pipe):
		for i in pipe.ramps.size():
			var bed := pipe.beds[i]
			var lies := PipeView.lie(pipe.ramps[i], bed)
			ramps += 1
			steep = maxf(steep, absf(bed.z))
			for turn in 32:
				# The lowest edge of pipe_ramp.sculta.
				var way := Vector2.from_angle(TAU * turn / 32.0)
				way /= maxf(absf(way.x), absf(way.y))
				var foot := lies * Vector3(way.x * 3.6, -3.0, way.y * 5.5)
				gap = maxf(gap, foot.y - rules.ground(foot))
	_check(ramps > 4 and steep > 0.1 and gap < 0.0, "%d ramps lie on slopes up to %.2f, their edges %.2f m or more in the ground" % [ramps, steep, -gap])
	for pipe: Pipe in Simulated.find_all(Pipe):
		Simulated.send_command(director.debug_hurt_pipe, [pipe.slot, Rules.PIPE_HP])
	await _ticks(6)

	# A flight over the hills follows them, with the jet blowing backward.
	var soldier := _own_soldier()
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_clear_trees, [Vector3(100.0 * side, 0.0, 60.0), 45.0])
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(115.0 * side, 0.0, 45.0)])
	await _ticks(6)
	await _send(soldier, Vector3(90.0 * side, 0.0, 75.0))
	var jet := soldier.get_node("Model").find_child("jet", true, false) as Node3D
	# A goal in a pond moves to its shore.
	var goal := soldier.goal
	var off := 0.0
	var against := 0.0
	var until := Match.tick + 1000
	while Match.tick < until and soldier.duty == Soldier.Duty.MOVE:
		off = maxf(off, absf(soldier.position.y - rules.floor_y(soldier.position)))
		# Which way the jet blows, against the way to go.
		against = minf(against, (-jet.global_basis.y).dot(soldier.position.direction_to(goal)))
		await process_frame
	_check(soldier.flat(goal) <= 1.6 and goal.distance_to(Vector3(115.0 * side, 0.0, 45.0)) > 20.0, "a soldier walks over the hills, now %s at %s" % [Soldier.Duty.find_key(soldier.duty), soldier.position])
	_check(off < 0.15, "it stays on the ground, %.2f m off at most" % off)
	_check(against < -0.35, "its jet blows away from where it goes, by %.2f" % against)
	for i in 40:
		await process_frame
	await _ticks(60)
	_check(jet.global_basis.y.y > 0.99, "it hovers on a jet that blows straight down")

	# Out of rounds: it fetches some at the base by itself and goes back.
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_CAP])
	await _ticks(4)
	var post := soldier.position
	Simulated.send_command(director.debug_empty, [soldier])
	await _until(func() -> bool: return soldier.duty == Soldier.Duty.FETCH, 3.0)
	_check(soldier.duty == Soldier.Duty.FETCH, "a soldier without rounds goes for more")
	await _until(func() -> bool: return soldier.rounds == Rules.ROUNDS, 30.0)
	_check(soldier.rounds == Rules.ROUNDS and int(director.arms_bank[me.slot]) == Rules.ARMS_CAP - Rules.ROUNDS, "it fills up from the bank near its base")
	await _until(func() -> bool: return soldier.duty == Soldier.Duty.HOLD, 30.0)
	_check(soldier.flat(post) < 2.0, "it goes back to its post")

	# The press turns spare metal into arms, and leaves the last of it for units.
	Simulated.send_command(director.debug_arm, [me.slot, 0])
	Simulated.send_command(director.debug_store, [me.slot, Rules.METAL_KEEP + 1, 0])
	await _ticks(6)
	await _until(func() -> bool: return int(director.arms_bank[me.slot]) > 0, Rules.ARMS_SEC + 3.0)
	_check(int(director.arms_bank[me.slot]) == Rules.ARMS_SOLID and int(director.metal_bank[me.slot]) == Rules.METAL_KEEP, "the forge presses arms from spare metal: %d arms, %d metal" % [director.arms_bank[me.slot], director.metal_bank[me.slot]])

	# The liquid of a broken case falls, spreads, and never grows.
	var heart: Heart = null
	for other: Heart in Simulated.find_all(Heart):
		if other.slot != me.slot:
			heart = other
	Simulated.send_command(director.debug_hurt_heart, [heart, Rules.GLASS_HP])
	await _until(func() -> bool: return not _spills().is_empty(), 3.0)
	_check(_spills().size() == 1, "a broken case spills its liquid once")
	if _spills().size() == 1:
		var spill := _spills()[0] as SpillView
		var began := _sum(spill.depth)
		var wide := _wet(spill.depth)
		var grew := false
		var last := began
		for i in 160:
			spill.flow()
			grew = grew or _sum(spill.depth) > last + 0.01
			last = _sum(spill.depth)
		_check(not grew, "no liquid comes from nowhere")
		_check(_wet(spill.depth) > wide * 3, "it runs out over the ground, from %d cells to %d" % [wide, _wet(spill.depth)])
		var deep := 0.0
		for depth in spill.depth:
			deep = maxf(deep, depth)
		_check(deep < 4.0, "the column has fallen, %.1f m deep at most" % deep)
	await create_timer(1.5).timeout
	_check(int(Fx.live.played.get("beat", 0)) > 0 and int(Fx.live.played.get("bare", 0)) > 0, "a heart sounds dull behind its glass, and clear without it")
	var body := heart.get_meta("body") as HeartBody
	for i in 900:
		body._fall(heart.position, 1.0 / 60.0)
	var top := body.turn * Vector3.UP
	_check(body.still and absf(top.y) < 0.6, "the heart falls over and comes to rest, %.2f upright" % top.y)
	var low := 99.0
	var out := Vector3.ZERO
	for corner in body._corners:
		var at := body.place + body.turn * corner
		low = minf(low, at.y)
		out = out.max(at.abs())
	_check(low > -0.3 and low < 0.8 and out.x < 17.0 and out.z < Rules.MACHINE_Z - Rules.MACHINE_HALF + 0.5, "on its plates, clear of the dome and the machines: %.2f high, %.1f by %.1f out" % [low, out.x, out.z])
	_finish("HILLS")


func _spills() -> Array[Node]:
	return current_scene.find_children("*", "SpillView", true, false)


func _sum(depths: PackedFloat32Array) -> float:
	var all := 0.0
	for depth in depths:
		all += depth
	return all


func _wet(depths: PackedFloat32Array) -> int:
	var cells := 0
	for depth in depths:
		cells += 1 if depth > 0.05 else 0
	return cells
