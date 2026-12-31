extends "res://tests/harness.gd"

# An empty worker is quicker on foot than a soldier, and a soldier is quicker than a worker with metal or oil. A soldier that
# carries is slowed too.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(100.0 * side, 0.0, 0.0), 90.0])
	await _ticks(4)
	var worker := _own_worker()
	var soldier := _own_soldier()
	await _teleport(soldier, Vector3(100.0 * side, 0.05, 6.0))
	Simulated.send_command(me.send_move, [soldier, Vector3(60.0 * side, 0.0, 6.0)])
	await _ticks(90)
	var plain := await _speed(soldier)

	var metal: Deposit = null
	for one: Deposit in Simulated.find_all(Deposit):
		if one.position.x * side > 0.0 and (metal == null or worker.flat(one.position) < worker.flat(metal.position)):
			metal = one
	Simulated.send_command(me.send_mine, [worker, metal])
	await _until(func() -> bool: return worker.job == Worker.Job.TO_ORE, 5.0)
	await _ticks(20)
	var empty := await _speed(worker)
	await _until(func() -> bool: return worker.carry_metal > 0, 60.0)
	await _ticks(20)
	var full := await _speed(worker)
	_check(empty > plain and plain > full and full > 0.7 * empty, "empty worker %.1f, soldier %.1f, worker with metal %.1f m a second" % [empty, plain, full])

	await _teleport(soldier, metal.position + Vector3(2.0 * side, 0.0, 0.0))
	await _possess(soldier)
	await _land()
	await _press(KEY_F)
	await _until(func() -> bool: return me.carry_metal > 0, 5.0)
	_key(KEY_W, true)
	await _ticks(40)
	var burdened := await _speed(soldier)
	_key(KEY_W, false)
	_check(me.carry_metal > 0 and burdened > 0.0 and burdened < plain - 0.4, "a soldier with metal does %.1f" % burdened)
	_finish("PACE")


# Meters a second, over half a second.
func _speed(unit: CharacterBody3D) -> float:
	var from := unit.position
	var began := Match.tick
	await _ticks(30)
	return Vector2(unit.position.x - from.x, unit.position.z - from.z).length() * Engine.physics_ticks_per_second / (Match.tick - began)
