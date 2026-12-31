extends "res://tests/harness.gd"

# Orders are spoken into a microphone with a wire to the field, so they arrive in any weather. It lights and is heard only for orders.


func _run() -> void:
	if not await _boot():
		return
	var fx := current_scene.get_node("Fx") as Fx
	var head: FocusHead = Simulated.find_all(FocusHead).filter(func(one: FocusHead) -> bool: return one.slot == me.slot)[0]
	var mic := head.get_node("Body/Mic")
	var ring := mic.find_child("tally", true, false) as MeshInstance3D
	var paint := ring.material_override as StandardMaterial3D
	_check(paint.emission_energy_multiplier < 0.01, "the microphone is dark while nobody speaks")
	var clear := true
	for part: MeshInstance3D in mic.find_children("*", "MeshInstance3D", true, false):
		for point in part.mesh.get_faces():
			clear = clear and root.get_camera_3d().unproject_position(part.global_transform * point).y > root.size.y * 0.75
	var finger := head.get_node("Body/Arm").find_child("finger", true, false) as MeshInstance3D
	var key := mic.find_child("key", true, false) as MeshInstance3D
	var gap := func() -> float: return _edge(finger, -1.0, key) + _edge(key, 1.0, key)
	var up: float = gap.call()
	_check(up > 1.0, "a finger waits over its key")
	var least := [up]
	_check(clear, "it stays in the lowest quarter of the resting view")

	await _press(KEY_V)
	_check(head.speak_left <= 0.0 and int(fx.played.get("order", 0)) == 0, "a ping is not spoken")
	var soldier := _own_soldier()
	var seen := [false]
	var watch := func() -> void:
		seen[0] = seen[0] or paint.emission_energy_multiplier > 1.0
		least[0] = minf(least[0], gap.call())
	process_frame.connect(watch)
	# Fog that would cut off a possessed soldier.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 1.0])
	await _ticks(4)
	_check(me.in_fog(soldier), "thick fog lies between the soldier and its player")
	var goal := soldier.position + Vector3(-12.0 * signf(soldier.position.x), 0.0, 0.0)
	# As in a real match: it takes a moment until the soldier has heard it.
	Simulated.send_command(director.debug_quick, [Rules.HEAR_SEC])
	await _ticks(4)
	Simulated.send_command(me.send_move, [soldier, goal])
	Simulated.send_command(me.send_move, [soldier, goal])
	await _until(func() -> bool: return head.speak_left > 0.0, 2.0)
	var said := Match.time
	_check(soldier.duty == Soldier.Duty.HOLD, "it does not act while the order is on its way")
	await _until(func() -> bool: return soldier.duty == Soldier.Duty.MOVE, 3.0)
	_check(absf(Match.time - said - Rules.HEAR_SEC) < 0.12, "it acts %.2f s after the order" % (Match.time - said))
	await _ticks(4)
	_check(soldier.duty == Soldier.Duty.MOVE and soldier.goal.distance_to(goal) < 1.0, "an order still reaches it")
	await _until(func() -> bool: return head.speak_left <= 0.0, 3.0)
	_check(int(fx.played.get("order", 0)) == 1, "orders given together are spoken once")
	_check(seen[0], "the microphone lights while an order is spoken")
	await _until(func() -> bool: return paint.emission_energy_multiplier < 0.01, 2.0)
	_check(paint.emission_energy_multiplier < 0.01, "and goes dark after")
	_check(absf(least[0]) < 0.6 and absf(gap.call() - up) < 0.1, "the finger presses the key and lets go: %.2f" % least[0])
	Simulated.send_command(me.send_move, [null, goal])
	await _ticks(10)
	_check(int(fx.played.get("order", 0)) == 1, "an order to nobody is not spoken")
	_finish("MIC")


# The top of a part, or with -1 the underside of it, where it is over the key, turned so that the two add up to the gap between them.
func _edge(part: MeshInstance3D, way: float, key: MeshInstance3D) -> float:
	var most := -INF
	for point in part.mesh.get_faces():
		var at := part.global_transform * point
		var off := at - key.global_transform * key.get_aabb().get_center()
		if Vector2(off.x, off.z).length() < 4.0:
			most = maxf(most, at.y * way)
	return -most
