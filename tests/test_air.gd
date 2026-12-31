extends "res://tests/harness.gd"

# Runs the water cycle from day into night, and times it against the rest of the match.


func _run() -> void:
	if not await _boot():
		return
	var air: Air = Simulated.find_all(Air)[0]
	# Late enough in the day to see the night as well.
	Simulated.send_command(director.debug_set_hour, [Air.NOON + 25.0])
	_check(_ponds_clear(), "no pond touches a building, tree, trench, base or deposit")
	var sky := current_scene.get_node("SkyView")
	var cam := current_scene.get_viewport().get_camera_3d()
	var hidden := true
	var simulation: Object = root.get_node("Purr").simulation
	var fair := true
	var same := true
	var most := 0
	var rough := 0.0
	var map_looks := 0
	var map_wrong := 0
	var rain := 0
	var mist := 0
	var showers := 0
	var banks := 0
	var clear := 0
	var looks := 0
	var low := Air.WATER
	var high := 0.0
	var ms := 0.0
	var worst_total := 0.0
	var rows := {}
	var apart := 0.0
	var size := 0.0
	simulation.profile(true)
	var struck := 0
	var ground := 0
	var proper := true
	for i in 150:
		for part in 4:
			await _ticks(Engine.physics_ticks_per_second / 4)
			if air.bolts > struck:
				struck = air.bolts
				ground += 1 if air.bolt_down else 0
				var cell := air.cell_at(air.bolt_at())
				proper = proper and air.pour[cell] > Air.STORM_POUR * 0.85 and air.cloud[cell] > Air.STORM_CLOUD * 0.65
		var wet := 0
		var bulb := sky.get("_lamp") as Node3D
		hidden = hidden and not (bulb.visible and bulb.position.y >= 0.0 and cam.is_position_in_frustum(bulb.position))
		var fog := 0
		var cloud := 0
		var held := air.ponds()
		var blocked := 0
		for x in range(-261, 270, 36):
			for z in range(-135, 144, 36):
				if air.depth(FocusHead.seat(0), Vector3(x, 0.6, z)) >= Air.HIDES:
					blocked += 1
		var here := Vector3(40.0 + i, 1.2, 30.0)
		var there := Vector3(-60.0, 1.2, float(i) - 75.0)
		same = same and absf(minf(air.depth(here, there), Air.HIDES) - minf(air.depth(there, here), Air.HIDES)) < 0.01
		# In a checkerboard, next-door cells differ more than cells two apart.
		var next := 0.0
		var second := 0.0
		for c in Air.COLS * (Air.ROWS - 2):
			if c % Air.COLS < Air.COLS - 2:
				next += absf(air.cloud[c] - air.cloud[c + 1]) + absf(air.cloud[c] - air.cloud[c + Air.COLS])
				second += absf(air.cloud[c] - air.cloud[c + 2]) + absf(air.cloud[c] - air.cloud[c + 2 * Air.COLS])
		# Skip a nearly empty sky, where the ratio means nothing.
		if second > 10.0:
			rough = maxf(rough, next / second)
		for c in range(0, Air.COLS * Air.ROWS, 7):
			var under := Vector3((c % Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HX, 0.0, (c / Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HZ)
			var real := 1.4 * air.depth(under + Vector3(0.0, Rules.GLASS_H, 0.0), under)
			map_looks += 1
			if (real >= Air.HIDES) != (air.cover(c) >= Air.HIDES):
				map_wrong += 1
		if i == 0:
			_check(blocked == 0, "the first moments leave the whole table in view")
		most = maxi(most, blocked)
		for c in Air.COLS * Air.ROWS:
			fair = fair and is_finite(air.warm[c]) and minf(minf(air.wet[c], air.vapor[c]), minf(air.cloud[c], air.fog[c])) >= 0.0
			held += air.wet[c] + air.vapor[c] + air.cloud[c] + air.fog[c]
			wet += air.raining[c]
			fog += 1 if air.fog[c] > 0.35 else 0
			cloud += 1 if air.cloud[c] > 0.5 else 0
		for c in Air.COLS * Air.ROWS:
			var twin: int = c - c % Air.COLS + Air.COLS - 1 - c % Air.COLS
			apart += absf(air.cloud[c] - air.cloud[twin])
			size += air.cloud[c]
		worst_total = maxf(worst_total, absf(held - Air.WATER))
		low = minf(low, air.ponds())
		high = maxf(high, air.ponds())
		var cells := float(Air.COLS * Air.ROWS)
		looks += 1
		showers = maxi(showers, wet)
		banks = maxi(banks, fog)
		rain += 1 if wet > cells * 0.03 else 0
		mist += 1 if fog > cells * 0.12 else 0
		clear += 1 if wet <= cells * 0.05 and fog <= cells * 0.3 and cloud <= cells * 0.3 else 0
		if i % 20 == 0:
			print("blocked %d of 120, hour %3.0f lamp %4.0f ponds %3.0f cloud %d rain %d fog %d" % [blocked, fmod(air.hour, Air.DAY), air.lamp().y, air.ponds(), cloud, wet, fog])
	var read := PurrProfile.read(simulation.profile_window(0.0))
	if read.get("ticks", 0) > 0:
		print("tick %.3f ms" % ((read.systems_ms + read.after_ms) / read.ticks))
		for row: Dictionary in read.systems:
			if String(row.name).begins_with("Air"):
				print("air %.4f ms a tick, %.3f ms a step" % [row.ms, row.ms * Air.STEP * Engine.physics_ticks_per_second])
	print("at most %d cells of rain, %d of fog" % [showers, banks])
	print("rain %d%% fog %d%% clear %d%% ponds %.0f to %.0f" % [100 * rain / looks, 100 * mist / looks, 100 * clear / looks, low, high])
	_check(fair, "every cell holds a real, positive amount")
	_check(worst_total < 0.01, "the water always adds up")
	_check(same, "a line loses the same sight from either end")
	_check(most > 10 and most < 110, "clouds and fog hide part of the table, never all of it")
	print("small map wrong on %d of %d cells" % [map_wrong, map_looks])
	_check(map_wrong * 50 < map_looks, "the small map shades the cells that hide")
	print("lightning struck %d times, %d to the ground" % [struck, ground])
	_check(proper, "every bolt came out of a thick cloud in heavy rain")
	_check(struck < 20, "lightning is rare")
	print("roughness %.2f, most hidden %d of 120" % [rough, most])
	_check(rough < 1.0, "clouds span cells, with no checkerboard")
	# Days differ. The driest of 8 had 16 cells of rain at once, and the clearest 49 of fog.
	_check(showers >= 8 and banks >= 24 and clear > looks / 4, "a day has rain, fog and clear spells")
	_check(high > low * 1.3, "the ponds fall and fill")
	_check(air.lamp().length() > Rules.TABLE_HX, "the lamp stays outside the glass")
	_check(hidden, "the resting table view never shows the lamp")
	print("clouds differ by %.2f of their size across the river" % (apart / maxf(size, 0.01)))
	_check(apart > size * 0.15, "clouds are not the same on both banks")
	var calm := true
	var swift := 0.0
	var windy := Vector3.ZERO
	for x in range(-260, 261, 20):
		calm = calm and absf(air.wind(Vector3(x, 0.0, -Rules.TABLE_HZ)).y) < 0.05 and absf(air.wind(Vector3(x, 0.0, Rules.TABLE_HZ)).y) < 0.05
		for z in range(-140, 141, 20):
			var blows := air.wind(Vector3(x, 0.0, z)).length()
			# Clear of the glass, so the cloud has room to travel.
			if blows > swift and absi(x) < 200 and absi(z) < 90:
				windy = Vector3(x, 0.0, z)
			swift = maxf(swift, blows)
	print("wind up to %.1f m a second" % swift)
	_check(calm and swift > 0.3 and swift <= Air.WIND * 1.1, "the wind blows, and never into the glass")
	# One cloud in an empty sky goes where the wind goes. Nothing else acts on it here.
	var push := air.wind(windy)
	var puff: PackedFloat32Array = []
	puff.resize(Air.COLS * Air.ROWS)
	var empty := puff.duplicate()
	puff[air.cell_at(windy)] = 1.0
	var before := _middle(puff)
	for i in roundi(3.0 / Air.STEP):
		puff = air.carry(puff, empty, air.gusts(), 1.0)
	var went := _middle(puff) - before
	# The picture of the wind that the puffs ride has the same wind in it.
	var view := current_scene.get_node("AirView")
	var pictures: Array = [view.call("_gusts", 0).get_image(), view.call("_gusts", 2).get_image()]
	var cell := Vector2i(int((windy.x / Rules.TABLE_HX * 0.5 + 0.5) * Air.COLS * 2), int((windy.z / Rules.TABLE_HZ * 0.5 + 0.5) * Air.ROWS * 2))
	var one: Color = pictures[0].get_pixelv(cell)
	var two: Color = pictures[1].get_pixelv(cell)
	var drawn := Vector2(one.r, one.g) * air.swirl(0) + Vector2(one.b, one.a) * air.swirl(1) + Vector2(two.r, two.g) * air.swirl(2) + Vector2(two.b, two.a) * air.swirl(3)
	_check(drawn.distance_to(push) < 1.5, "the puffs ride the wind of the match, %.1f m a second off" % drawn.distance_to(push))
	print("a cloud in a wind of %.1f went %.1f m in 3 s" % [push.length(), went.length()])
	# In a very light wind the grid itself takes up part of a meter.
	_check(went.dot(push.normalized()) > push.length() * 1.5 - 0.5 and went.length() < push.length() * 4.5 + 0.5, "clouds travel with the wind")
	_finish("AIR")


func _middle(puff: PackedFloat32Array) -> Vector2:
	var sum := Vector2.ZERO
	var mass := 0.0
	for c in puff.size():
		sum += Vector2(c % Air.COLS, c / Air.COLS) * Air.CELL * puff[c]
		mass += puff[c]
	return sum / mass


func _ponds_clear() -> bool:
	var solid: Array[Node3D] = []
	for kind: Variant in [Building, BoardTree, Trench, Machine, Heart, Deposit]:
		for thing: Node3D in Simulated.find_all(kind):
			solid.append(thing)
	for spot in Air.pond_spots():
		for thing in solid:
			var to := Vector2(absf(thing.position.x) - spot.x, thing.position.z - spot.z).length()
			if to < spot.y:
				return false
	return solid.size() > 20
