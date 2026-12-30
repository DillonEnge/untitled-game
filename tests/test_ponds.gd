extends "res://tests/harness.gd"

# Each pond has its own water: a cloudburst over one raises it, and the lamp dries them all.


func _run() -> void:
	if not await _boot():
		return
	var air: Air = Simulated.find_all(Air)[0]
	var sky := current_scene.get_node("SkyView")
	await _ticks(30)
	var spot := Air.pond_spots()[0]
	_check(Air.pond_near(spot) == 0 and Air.pond_near(Vector3(-spot.x, 0.0, spot.z)) == 1, "a pond and its twin are told apart")
	# A day later the lamp stands the same and the wind blows another way. Take a day on which it leaves the storm over the pond.
	for day in range(1, 200):
		Simulated.send_command(director.debug_set_hour, [Air.NOON + day * Air.DAY])
		await _ticks(3)
		var before_wind := air.wind(spot)
		if before_wind.length() < 1.5:
			await _ticks(Engine.physics_ticks_per_second * 6)
			if air.wind(spot).length() < 2.5:
				break
	Simulated.send_command(director.debug_set_air, [Vector3(spot.x, 0.0, spot.z), 40.0, 2.0, 0.0])
	await _ticks(30)
	var before := Array(air.store)
	var shown: float = (sky.get("_ponds")[0] as Node3D).position.y
	# While the shower falls. The lamp dries the pond again soon after.
	await _ticks(Engine.physics_ticks_per_second * 5)
	var rise: Array = range(Air.POND_COUNT).map(func(i: int) -> float: return air.store[i] - float(before[i]))
	_check(rise[0] > 2.0 and rise[0] > float(rise.slice(1).max()) + 2.0, "rain over a pond fills that one, by %.1f of %.1f" % [rise[0], before[0]])
	_check((sky.get("_ponds")[0] as Node3D).position.y > shown + 0.01, "and its water is seen to rise, by %.2f m" % ((sky.get("_ponds")[0] as Node3D).position.y - shown))
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(30)
	before = Array(air.store)
	await _ticks(Engine.physics_ticks_per_second * 12)
	_check(range(Air.POND_COUNT).all(func(i: int) -> bool: return air.store[i] < float(before[i])), "without rain the lamp dries every pond")
	var held := 0.0
	for water in air.store:
		held += water
	_check(absf(held - air.ponds()) < 0.5, "no water is made or lost")
	_finish("PONDS")
