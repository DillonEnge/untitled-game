extends "res://tests/harness.gd"

# A vehicle under orders keeps clear of others that move and of people, whoever they belong to, and still gets there.

var _side := 1.0
var _cars: Array[Humvee] = []
var _near := 1000.0


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	_side = 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	for i in 2:
		Simulated.send_command(director.debug_spawn_humvee, [me.slot])
		Simulated.send_command(director.debug_spawn_soldier, [me.slot])
		await _until(func() -> bool: return Simulated.find_all(Humvee).size() == i + 1 and Simulated.find_all(Humvee).all(func(one: Humvee) -> bool: return one.belt <= 0.0 and not one.rolls), 20.0)
	_cars.assign(Simulated.find_all(Humvee))
	for i in 2:
		Simulated.send_command(director.debug_ride, [_cars[i], _at(80.0, 30.0 * i), Rules.TANK])
		var driver: Soldier = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == me.slot and one.ride == null)[0]
		await _teleport(driver, _at(80.0, 30.0 * i + 3.0))
		Simulated.send_command(me.send_board, [driver, _cars[i]])
		await _until(func() -> bool: return _cars[i].driver == driver, 10.0)
	_check(_cars[0].driver != null and _cars[1].driver != null, "both have a driver")
	await _cross("head on", _at(50.0, 0.0), _at(100.0, 0.0), _at(100.0, 0.0), _at(50.0, 0.0), 6.0)
	await _cross("one across the way of the other", _at(55.0, 0.0), _at(95.0, 0.0), _at(75.0, -20.0), _at(75.0, 20.0), 6.0)
	await _cross("one that comes up from behind a slow bend", _at(50.0, 0.0), _at(100.0, 10.0), _at(60.0, 12.0), _at(100.0, -10.0), 7.0)

	# People: one stands in the way, and one walks across it.
	for i in 2:
		Simulated.send_command(director.debug_spawn_soldier, [me.slot])
	await _ticks(4)
	Simulated.send_command(director.debug_ride, [_cars[1], _at(80.0, -60.0), Rules.TANK])
	await _people()

	# One bridge, and both want over it.
	Simulated.send_command(director.debug_plant_bridge, [me.slot])
	await _until(func() -> bool: return Simulated.find_all(Bridge).any(func(one: Bridge) -> bool: return one.built()), 5.0)
	var z: float = (Simulated.find_all(Bridge)[0] as Bridge).position.z
	await _cross("over one bridge", _at(30.0, z), _at(-34.0, z), _at(-30.0, z), _at(34.0, z), 14.0)
	await _cross("one on the bridge already", _at(16.0, z), _at(-40.0, z), _at(-30.0, z), _at(34.0, z), 14.0)
	_finish("TRAFFIC")


func _at(x: float, z: float) -> Vector3:
	return Vector3(x * _side, 0.0, z)


# Both go at once. Neither touches the other, and both arrive in time.
func _cross(what: String, a: Vector3, a_to: Vector3, b: Vector3, b_to: Vector3, seconds: float) -> void:
	Simulated.send_command(director.debug_ride, [_cars[0], a, Rules.TANK])
	Simulated.send_command(director.debug_ride, [_cars[1], b, Rules.TANK])
	await _ticks(6)
	Simulated.send_command(me.send_drive, [_cars[0], a_to])
	Simulated.send_command(me.send_drive, [_cars[1], b_to])
	await _ticks(4)
	var start := Match.time
	_near = 1000.0
	await _until(func() -> bool:
		_near = minf(_near, _cars[0].flat(_cars[1].position))
		return _cars[0].flat(a_to) < 2.0 and _cars[1].flat(b_to) < 2.0, seconds)
	_check(_near > 2.7, "%s: they keep apart, %.1f m at least" % [what, _near])
	_check(_cars[0].flat(a_to) < 2.0 and _cars[1].flat(b_to) < 2.0, "%s: both arrive, in %.1f s, %.1f and %.1f m off" % [what, Match.time - start, _cars[0].flat(a_to), _cars[1].flat(b_to)])


func _people() -> void:
	var free: Array = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == me.slot and one.ride == null)
	await _until(func() -> bool: return free.all(func(one: Soldier) -> bool: return one.belt <= 0.0), 10.0)
	var to := _at(100.0, 0.0)
	Simulated.send_command(director.debug_ride, [_cars[0], _at(50.0, 0.0), Rules.TANK])
	await _teleport(free[0], _at(68.0, 0.05))
	await _teleport(free[1], _at(84.0, -9.0))
	Simulated.send_command(me.send_move, [free[1], _at(84.0, 9.0)])
	Simulated.send_command(me.send_drive, [_cars[0], to])
	var gap := [1000.0, 1000.0]
	await _until(func() -> bool:
		for i in 2:
			gap[i] = minf(gap[i], _cars[0].flat((free[i] as Soldier).position))
		return _cars[0].flat(to) < 2.0, 7.0)
	_check(gap[0] > 1.5 and gap[1] > 1.5, "it drives round people: %.1f m from one that stands and %.1f m from one that walks" % gap)
	_check(_cars[0].flat(to) < 2.0, "and arrives")
