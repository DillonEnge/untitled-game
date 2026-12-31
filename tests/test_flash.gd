extends "res://tests/harness.gd"

# A soldier on guard looks 16 meters far, but one that shoots gives itself away as far as a gun reaches.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _until(func() -> bool: return _of(1 - me.slot).size() >= 1, 5.0)
	var mine := _of(me.slot)
	var foes := _of(1 - me.slot)
	var guard := mine[0]
	var bait := mine[1]
	var foe := foes[0]
	# On open ground, where all three see each other.
	var rules: Rules = Simulated.find_all(Rules)[0]
	var side := 1.0 if me.slot == 0 else -1.0
	var post := Vector3.ZERO
	for x in range(40, 120, 4):
		for z in range(-60, 61, 6):
			var at := rules.on_ground(Vector3(x * side, 0.0, z))
			var far := rules.on_ground(at + Vector3(0.0, 0.0, 28.0))
			var near := rules.on_ground(at + Vector3(12.0 * side, 0.0, 28.0))
			var up := Vector3(0.0, Rules.EYE_H, 0.0)
			if post == Vector3.ZERO and rules.clear_line(at + up, far + up * 0.5) and rules.clear_line(far + up, near + up * 0.5) and rules.clear_line(far + up, at + up * 0.5) and rules.settle(at).distance_to(at) < 0.5 and rules.settle(far).distance_to(far) < 0.5 and rules.settle(near).distance_to(near) < 0.5:
				post = at
	_check(post != Vector3.ZERO, "there is open ground")
	Simulated.send_command(director.debug_teleport, [bait, post - Vector3(0.0, 0.0, 60.0)])
	Simulated.send_command(director.debug_teleport, [guard, post])
	Simulated.send_command(director.debug_teleport, [foe, post + Vector3(0.0, 0.0, 28.0)])
	await _ticks(4)
	var had := guard.rounds
	await _until(func() -> bool: return guard.rounds < had, 2.0)
	_check(guard.rounds == had and foe.rounds == Rules.ROUNDS, "nobody notices a quiet enemy 28 m off")
	Simulated.send_command(director.debug_teleport, [bait, post + Vector3(12.0 * side, 0.0, 28.0)])
	await _until(func() -> bool: return guard.rounds < had, 6.0)
	_check(guard.rounds < had, "the guard shoots back once that one shoots")
	_finish("FLASH")


func _of(slot: int) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for one: Soldier in Simulated.find_all(Soldier):
		if one.team_slot == slot:
			out.append(one)
	return out
