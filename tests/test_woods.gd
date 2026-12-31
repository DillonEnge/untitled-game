extends "res://tests/harness.gd"

# Nothing hides the metal from the players at the start. Random trees and the winding river never trap a walker: from anywhere to anywhere on one bank, the way round them arrives.
# A point walks the steps the units walk, and trees push it out like their bodies do.

const PAD := 0.4
const BODY := 0.3


func _run() -> void:
	if not await _boot():
		return
	var rules: Rules = Simulated.find_all(Rules)[0]
	var solid: Array[AABB] = []
	for tree: BoardTree in Simulated.find_all(BoardTree):
		solid.append(_block(tree.position, Rules.TREE_HALF))
	for building: Building in Simulated.find_all(Building):
		solid.append(_block(building.position, Vector3(4.0, 1.0, 3.0)))
	var goals: Array[Vector3] = []
	for deposit: Deposit in Simulated.find_all(Deposit):
		goals.append(deposit.position)
	_check(Simulated.find_all(BoardTree).size() >= Rules.TREES * 2 - 6, "the woods are full, %d trees" % Simulated.find_all(BoardTree).size())
	# From either seat, metal stands clear of the trees, the buildings and the hills.
	for slot in 2:
		for goal in goals:
			for edge: float in [-0.7, 0.7]:
				var behind := rules.wall(FocusHead.seat(slot), goal + Vector3(edge, 0.5, 0.0))
				_check(behind == "", "seat %d sees the metal at %s, %s" % [slot, goal, behind])
	var walks := 0
	var stuck := 0
	while walks < 240:
		var goal: Vector3 = goals[walks % goals.size()]
		var side := signf(goal.x)
		var from := Vector3(randf_range(8.0, 262.0) * side, 0.0, randf_range(-136.0, 136.0))
		# Every third one starts by the river.
		if walks % 3 == 0:
			from.x = Rules.river_x(from.z) + randf_range(4.4, 9.0) * side
		elif Rules.bank(from) * side < 5.0:
			continue
		# Every other walk is a carry home.
		var to := goal if walks % 2 == 0 else Vector3((Rules.BASE_X - Rules.PAD.x - 6.0) * side, 0.0, 0.0)
		if walks % 2 == 1:
			from = goal
		if solid.any(func(box: AABB) -> bool: return box.grow(0.5).has_point(from)) or absf(absf(from.x) - Rules.BASE_X) < 30.0 and absf(from.z) < 40.0:
			# A deposit by a tree or the base stays where it is, so go on to the next walk.
			walks += walks % 2
			continue
		walks += 1
		var at := from
		var left := 3.0 * from.distance_to(to) / 0.2 + 100.0
		while left > 0.0 and at.distance_to(to) > 2.4:
			left -= 1.0
			at = at.move_toward(rules.way(at, to, PAD), 0.2)
			for box in solid:
				at = _out(at, box)
			at = rules.dry_spot(at)
		if at.distance_to(to) > 2.4:
			stuck += 1
			print("stuck at %s from %s to %s" % [at, from, to])
	# Along the bank from end to end, past every bend. The walk is planned round the oil, not pushed along it.
	var wet := 0
	for side: float in [-1.0, 1.0]:
		var at := Vector3(Rules.river_x(-140.0) + 6.0 * side, 0.0, -140.0)
		var to := Vector3(Rules.river_x(140.0) + 6.0 * side, 0.0, 140.0)
		for i in 3000:
			at = at.move_toward(rules.round_bend(at, to, side), 0.2)
			wet += 1 if rules.over_oil(at, 0.0) else 0
		_check(at.distance_to(to) < 0.5, "a walk along the river arrives")
	_check(wet == 0, "a walk along the river stays out of the oil, %d steps in it" % wet)
	_check(stuck == 0, "%d walks through the woods arrive, %d stuck" % [walks, stuck])
	_finish("WOODS")


func _block(center: Vector3, half: Vector3) -> AABB:
	return AABB(Vector3(center.x - half.x - BODY, -1.0, center.z - half.z - BODY), Vector3(half.x + BODY, 1.0, half.z + BODY) * 2.0)


# Pushed out through the nearest side.
func _out(at: Vector3, box: AABB) -> Vector3:
	if not box.has_point(at):
		return at
	var x := box.position.x if at.x - box.position.x < box.end.x - at.x else box.end.x
	var z := box.position.z if at.z - box.position.z < box.end.z - at.z else box.end.z
	return Vector3(x, at.y, at.z) if absf(x - at.x) < absf(z - at.z) else Vector3(at.x, at.y, z)
