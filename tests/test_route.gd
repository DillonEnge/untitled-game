extends "res://tests/harness.gd"

# Looks for a pipe's way from all along the river, for both sides, and checks that each way is dry, clear and short.


func _run() -> void:
	if not await _boot():
		return
	var rules: Rules = Simulated.find_all(Rules)[0]
	var solid: Array = []
	for tree: BoardTree in Simulated.find_all(BoardTree):
		solid.append([tree.position, Rules.TREE_HALF, "a tree"])
	for building: Building in Simulated.find_all(Building):
		solid.append([building.position, Vector3(4.0, 1.0, 3.0), "a building"])
	for trench: Trench in Simulated.find_all(Trench):
		solid.append([trench.position, Rules.TRENCH_HALF, "a trench"])
	for heart: Heart in Simulated.find_all(Heart):
		solid.append([heart.position, Rules.HEART_HALF, "a heart"])
	for machine: Machine in Simulated.find_all(Machine):
		solid.append([machine.position, Vector3.ONE * Rules.MACHINE_HALF, "a machine"])
	for deposit: Deposit in Simulated.find_all(Deposit):
		solid.append([deposit.position, Vector3.ONE * 0.7, "metal"])
	var found := 0
	var straight := 0
	var bent := 0
	var worst := 0.0
	var slowest := 0
	for slot in 2:
		var side := 1.0 if slot == 0 else -1.0
		for z in range(-140, 141, 7):
			var began := Time.get_ticks_usec()
			var line: Array[Vector3] = rules.pipe_route(slot, z)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			if line.is_empty():
				continue
			found += 1
			var long := 0.0
			for i in range(1, line.size()):
				long += line[i].distance_to(line[i - 1])
				for thing: Array in solid:
					# The last leg is the tank, right at the still.
					if thing[2] == "a machine" and i == line.size() - 1:
						continue
					var box := (thing[1] as Vector3) + Vector3(Rules.PIPE_HZ, 0.0, Rules.PIPE_HZ)
					box.y = 1.0
					_check(not rules.hits_box(line[i - 1], line[i], Vector3(thing[0].x, 0.0, thing[0].z), box), "from z %d on side %d the pipe misses %s at %s" % [z, slot, thing[2], thing[0]])
				if i > 1:
					for part in 21:
						var p := line[i - 1].lerp(line[i], part / 20.0)
						_check(rules.bank(p) * side > Rules.RIVER_HX + Rules.PIPE_HZ, "from z %d on side %d the pipe stays dry at %s" % [z, slot, p])
			var least := line[0].distance_to(line[1]) + line[1].distance_to(line[-2]) + line[-2].distance_to(line[-1])
			worst = maxf(worst, long / least)
			if line.size() == 4:
				straight += 1
			else:
				bent += 1
	print("%d of 82 found, %d straight, %d bent, longest %.2f times the straight line, slowest %d us" % [found, straight, bent, worst, slowest])
	_check(found >= 60, "a pipe fits along most of the river: %d of 82" % found)
	_check(straight > 0 and bent > 0, "it runs straight where it can and bends where it must")
	_check(worst < 1.5, "no way round is far: %.2f" % worst)
	_finish("ROUTE")
