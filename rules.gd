class_name Rules
extends SimulatedIdentity

# Working defaults for values PLAN.md left open. Change here.
# A soldier is 1.2 tall. The table is 450 soldiers long.
# The table, glass, river and base pads are also sized in assets/sculta and main.tscn.
const TABLE_HX := 270.0
const TABLE_HZ := 144.0
const GLASS_H := 60.0
# The river runs from edge to edge, so nothing walks around it. RIVER_HX is half its width, measured straight across the table.
const RIVER_HX := 4.0
# It winds as two waves: how far each swings, and how fast. Turned half round the river is the same, so both sides get the same ground.
const RIVER_BENDS := Vector4(14.0, TAU / 200.0, -5.0, TAU / 90.0)
# No bend brings the oil farther from the middle of the table than this.
const RIVER_REACH := 23.0
# Near enough that a soldier reaches the river in about 20 seconds. The table goes on behind each base, open for flanking.
const BASE_X := 150.0
# The heart is as big as a real one beside its player's body, and the base is laid out around it.
# Half the size of its glass case, then of a machine, then the dome's radius. The models in assets/sculta follow these.
const HEART_HALF := Vector3(9.5, 16.5, 13.5)
const MACHINE_HALF := 4.0
const DOME_HALF := 3.0
# How far the forge and the still stand to each side of the heart, and how far the dome stands in front of it.
const MACHINE_Z := 24.0
const DOME_X := 18.0
# Half the base pad.
const PAD := Vector3(24.0, 0.0, 32.0)
# Each player's head and table camera share one seat outside the glass.
const CAM_H := 201.0
const CAM_OUT := 225.0
const CAM_FOV := 50.0
const SOLDIER_FOV := 70.0
const EYE_H := 1.15
# How near the crosshair a soldier must be to hop into it, in radians.
const HOP_ANGLE := 0.12
# Half the giant head's width. A hop aimed at your own head returns you to the table.
const HEAD_HALF := 33.6
const RESPAWN := 5.0
# How long a ping stays on the table, and how long a head gesture lasts.
const PING_SEC := 3.0
const EMOTE_SEC := 1.6
# How long the camera takes to fly from the table, or another body, into a soldier.
const POSSESS_SEC := 0.8
const START_SOLDIERS := 2
const START_WORKERS := 1
const DEPOSIT_COUNT := 8
# Trees on each half of the table, at new places every match, and how far apart they keep.
const TREES := 26
const TREE_GAP := 10.0
# Half the block a tree fills, for walkers, shots and sight. board_tree.tscn and tree.sculta follow it.
const TREE_HALF := Vector3(2.4, 3.6, 2.4)
# No tree stands this near the line between the bases, so there is always a way through.
const TREE_LANE := 36.0
# A deposit holds this much, plus more the farther it sits from its bank's base.
const DEPOSIT_NEAR := 24
const DEPOSIT_STEP := 0.5
const CARRY_CAP := 1
const MACHINE_HP := 50
const GEN_BOTH := 8.0
const GEN_SOLID := 14.0
# One queued worker or soldier takes this much metal from the bank.
const UNIT_METAL := 1
# Orders one side may have waiting, the unit being built included.
const FORGE_MAX := 10
const HEART_HP := 100
# Glass around the heart takes hits first. The heart can be hurt only after this is gone.
const GLASS_HP := 24
# After the glass breaks, the heart loses 1 hp on this beat.
const HEART_BLEED := 1.0
# Covers the whole base, the top of the heart included.
const DOME_RANGE := 45.0
# Four whole salvos.
const DOME_AMMO := 24
const RAIN_SLOW := 0.8
# Units wade through a pond.
const POND_SLOW := 0.6
const SOLDIER_SPEED := 7.0
# Forge humvee. One seat. Driving spends no fuel. Speed is twice a walking soldier.
const HUMVEE_METAL := 3
const HUMVEE_SPEED := 14.0
# A possessed driver steers: speed gained per second, and radians turned per second at speed.
const HUMVEE_ACCEL := 12.0
const HUMVEE_TURN := 1.8
# The driver's eyes, above the roof.
const HUMVEE_EYE := 1.9
const HUMVEE_BOARD := 3.0
# Two rockets or 12 shots. The driver steps out alive.
const HUMVEE_HP := 12
const SOLDIER_HP := 3
# A shot at least this high on a soldier hits the head. The helmet takes the first one and flies off.
const HEAD_Y := 1.0
const HEAD_DAMAGE := 3
# A possessed soldier calls free soldiers this near. They spread out by the gap and shoot what the leader hit, for this long.
const SQUAD_RANGE := 25.0
const SQUAD_GAP := 2.5
const MARK_SEC := 3.0
# Unordered soldiers shoot only this far, slower than a possessed gun, after a short pause.
const HOLD_SIGHT := 16.0
const AI_RANGE := 18.0
const AI_RELOAD := 1.2
const AI_WIND := 0.45
const MINE_RANGE := 2.5
# From the middle of the base. Wide enough to deliver from behind a machine.
const BASE_RANGE := 30.0
const GUN_DAMAGE := 1
const GUN_RELOAD := 0.4
# Under a quarter of the table: a fight has to close in before it starts.
const GUN_RANGE := 40.0
# Metal a bridge takes, carried to it one load at a time, and the hits that bring it down.
const BRIDGE_COST := 4
const BRIDGE_HP := 20
const BRIDGE_HZ := 2.0
# Half its length. It reaches both banks where the river runs at a slant.
const BRIDGE_HX := 6.0
# Trenches cannot be destroyed, so none may stand this close to a bridge and wall off its exit.
const EXIT_HX := 11.0
const EXIT_HZ := 5.0
# Surface pipe from the river bank to the still. Workers carry the metal. A finished pipe adds oil on this beat.
const PIPE_COST := 4
const PIPE_HP := 12
const PIPE_HZ := 0.4
# How much room it keeps from the middle of the pipe to whatever it goes round, and the straight start and end its pump and tank need.
const PIPE_ROOM := 1.6
const PIPE_STUB := 6.0
# The same from the middle of a vehicle.
const DRIVE_ROOM := 2.0
const PIPE_FLOW := 4.0
# MLRS: planned on the own bank, built by workers, driven and fired by the soldier in it.
# A reticle on enemy territory sets the aim. A salvo scatters its rockets over that circle. A dome with ammo can shoot them down.
const TRENCH_COST := 4
# Half the opening of a trench, how deep it is, and how wide its slopes are. trench.sculta follows these.
const TRENCH_HALF := Vector3(5.0, 0.8, 1.2)
const TRENCH_SLOPE := Vector3(0.9, 0.0, 0.45)
# From the middle of one trench to the middle of the next in a line: the length of its flat floor, so the floors meet.
const TRENCH_STEP := 8.2
# The most trenches a side can dig, and the most on the table. The shaders cut out this many.
const TRENCH_SIDE := 30
const TRENCH_MOST := 64
const MLRS_COST := 4
const MLRS_HP := 16
# Slower than a humvee. Raising the pod to fire and lowering it to drive take this many seconds.
const MLRS_SPEED := 9.0
const MLRS_DEPLOY := 4.0
const MLRS_PACK := 3.0
# Wider than one blast. The salvo covers ground, and no single rocket is sure to hit.
const MLRS_SCATTER := 9.0
# Base to base is 300. The enemy heart is in range only from within about 30 of the middle of the river.
const MLRS_RANGE := 165.0
const MLRS_RELOAD := 16.0
# One salvo: this many rockets, this many seconds apart, for this much metal from the bank.
const SALVO := 6
const SALVO_GAP := 0.35
const SALVO_METAL := 2
const ROCKET_SPEED := 40.0
const ROCKET_ARC := 30.0
const ROCKET_RADIUS := 5.0
const ROCKET_SOLDIER := 2
const ROCKET_HEAVY := 8

var setup_done := false


# The middle of the river at this z.
static func river_x(z: float) -> float:
	return RIVER_BENDS.x * sin(z * RIVER_BENDS.y) + RIVER_BENDS.z * sin(z * RIVER_BENDS.w)


# How far a spot lies from the middle of the river, along x. Above 0 is slot 0's bank, below 0 is slot 1's.
static func bank(at: Vector3) -> float:
	return at.x - river_x(at.z)


# A walk across the oil goes to the near end of a built bridge, then to its far end. With no bridge, it stops on this bank.
func cross_goal(from: Vector3, to: Vector3) -> Vector3:
	var side := 1.0 if bank(from) >= 0.0 else -1.0
	var far := 1.0 if bank(to) >= 0.0 else -1.0
	var best: Bridge = null
	var best_d := 1000.0
	for bridge: Bridge in Simulated.find_all(Bridge):
		if not bridge.built():
			continue
		var d := absf(bridge.position.z - from.z)
		if d <= BRIDGE_HZ and absf(bank(from)) < RIVER_HX + 0.4:
			# On the deck. Straight on when the goal is on it too.
			if absf(to.z - bridge.position.z) <= BRIDGE_HZ and absf(bank(to)) < RIVER_HX + 0.4:
				return to
			return bridge_end(bridge, far)
		if d < best_d:
			best_d = d
			best = bridge
	if side == far:
		return round_bend(from, to, side)
	if best == null:
		return Vector3(river_x(from.z) + side * (RIVER_HX + 0.6), 0.0, from.z)
	if best_d <= BRIDGE_HZ and absf(from.x - best.position.x) < BRIDGE_HX + 1.5:
		return bridge_end(best, far)
	return round_bend(from, bridge_end(best, side), side)


func bridge_end(bridge: Bridge, side: float) -> Vector3:
	return Vector3(bridge.position.x + side * (BRIDGE_HX + 0.8), 0.0, bridge.position.z)


# A straight walk along the river can cut through a bend. Head for the point of the bank that sticks out most into the way.
func round_bend(from: Vector3, to: Vector3, side: float) -> Vector3:
	if from.x * side > RIVER_REACH and to.x * side > RIVER_REACH:
		return to
	var long := absf(to.z - from.z)
	if long < 0.5:
		return to
	var best := to
	var most := (to.x - from.x) * side / long
	# Fixed points, so the goal holds still while the walker moves.
	for i in range(ceili(minf(from.z, to.z) / 4.0), floori(maxf(from.z, to.z) / 4.0) + 1):
		var z := i * 4.0
		var point := Vector3(river_x(z) + side * (RIVER_HX + 0.8), 0.0, z)
		var ahead := absf(z - from.z)
		if ahead < 0.6 or absf(z - to.z) < 0.6:
			continue
		var steep := (point.x - from.x) * side / ahead
		if steep > most:
			most = steep
			best = point
	return best


# Where a walk heads next: over a bridge when the oil is in the way, then around solid cover.
func way(from: Vector3, to: Vector3, pad: float) -> Vector3:
	return detour(from, cross_goal(from, to), pad)


# Straight walks stick on trees, buildings, bases, and MLRS launchers. Head for a corner of the nearest one in the way.
# Vehicles keep out of trenches with drive_route().
# pad is half the walker's width plus a little room. Cover that holds the goal is walked up to, not around.
func detour(from: Vector3, to: Vector3, pad: float) -> Vector3:
	var center := Vector3.ZERO
	var half := Vector3.ZERO
	var near := 1000.0
	for tree: BoardTree in Simulated.find_all(BoardTree):
		var size := Vector3(TREE_HALF.x + pad, 1.0, TREE_HALF.z + pad)
		if from.distance_to(tree.position) < near and in_way(from, to, tree.position, size):
			near = from.distance_to(tree.position)
			center = tree.position
			half = size
	for building: Building in Simulated.find_all(Building):
		var size := Vector3(4.0 + pad, 1.0, 3.0 + pad)
		# A unit already indoors walks straight for the door.
		if absf(from.x - building.position.x) < 3.6 and absf(from.z - building.position.z) < 2.6:
			continue
		if from.distance_to(building.position) < near and in_way(from, to, building.position, size):
			near = from.distance_to(building.position)
			center = building.position
			half = size
	for heart: Heart in Simulated.find_all(Heart):
		var size := HEART_HALF + Vector3(pad, 0.0, pad)
		if from.distance_to(heart.position) < near and in_way(from, to, heart.position, size):
			near = from.distance_to(heart.position)
			center = heart.position
			half = size
	for machine: Machine in Simulated.find_all(Machine):
		var size := Vector3(MACHINE_HALF + pad, 1.0, MACHINE_HALF + pad)
		if from.distance_to(machine.position) < near and in_way(from, to, machine.position, size):
			near = from.distance_to(machine.position)
			center = machine.position
			half = size
	for dome: Dome in Simulated.find_all(Dome):
		var size := Vector3(DOME_HALF + pad, 1.0, DOME_HALF + pad)
		if from.distance_to(dome.position) < near and in_way(from, to, dome.position, size):
			near = from.distance_to(dome.position)
			center = dome.position
			half = size
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		# It can stand at any angle, so its length counts both ways. The one asking the way is not in its own way.
		var size := Vector3(1.8 + pad, 1.0, 1.8 + pad)
		if mlrs.built() and mlrs.state != Mlrs.State.DRIVING and mlrs.flat(from) > 0.5 and from.distance_to(mlrs.position) < near and in_way(from, to, mlrs.position, size):
			near = from.distance_to(mlrs.position)
			center = mlrs.position
			half = size
	if near >= 1000.0:
		return to
	var best := to
	var best_d := 100000.0
	for i in range(4):
		var corner := Vector3(center.x + (half.x + 0.8) * (1.0 if i < 2 else -1.0), 0.0, center.z + (half.z + 0.8) * (1.0 if i % 2 == 0 else -1.0))
		if absf(bank(corner)) < RIVER_HX + 0.5 or absf(corner.x) > TABLE_HX - 0.5 or absf(corner.z) > TABLE_HZ - 0.5:
			continue
		var leg := Vector2(corner.x - from.x, corner.z - from.z).length()
		# Already at this corner: the next one is the way on.
		if leg < 0.6:
			continue
		var d := leg + Vector2(to.x - corner.x, to.z - corner.z).length()
		# First choice: a corner with a clear walk to it and on from it. Then one with a clear walk to it.
		# Pressed against the cover, no corner has one, and the shortest wins.
		if hits_box(Vector3(from.x, 0.0, from.z), corner, Vector3(center.x, 0.0, center.z), half):
			d += 2000.0
		if hits_box(corner, Vector3(to.x, 0.0, to.z), Vector3(center.x, 0.0, center.z), half):
			d += 1000.0
		if d < best_d:
			best_d = d
			best = corner
	return best


func in_way(from: Vector3, to: Vector3, center: Vector3, half: Vector3) -> bool:
	if absf(to.x - center.x) < half.x and absf(to.z - center.z) < half.z:
		return false
	return hits_box(Vector3(from.x, 0.0, from.z), Vector3(to.x, 0.0, to.z), Vector3(center.x, 0.0, center.z), half)


# Turned so that x runs along this direction and z across it, and back.
static func into(off: Vector3, turn: Vector2) -> Vector3:
	return Vector3(off.x * turn.x + off.z * turn.y, off.y, off.z * turn.x - off.x * turn.y)


static func out_of(off: Vector3, turn: Vector2) -> Vector3:
	return Vector3(off.x * turn.x - off.z * turn.y, off.y, off.x * turn.y + off.z * turn.x)


# The shortest line for a pipe from the river at this z to the front of the side's still, around whatever is in the way.
# Empty when the pump has no room there or no line gets through. Launchers move, so they do not count.
func pipe_route(slot: int, z: float) -> Array[Vector3]:
	var side := 1.0 if slot == 0 else -1.0
	var pump := Vector3(river_x(z) + side * RIVER_HX, 0.0, z)
	var still := Vector3(side * (BASE_X - MACHINE_HALF - 0.3), 0.0, MACHINE_Z)
	var stub := Vector3(side * PIPE_STUB, 0.0, 0.0)
	var line := route(pump + stub, still - stub, stub, side, PIPE_ROOM, false)
	if not line.is_empty():
		line.push_front(pump)
		line.append(still)
	return line


# The way of a vehicle around the trenches between it and a spot on its own bank, without the place it stands on.
# Empty when no trench is in its way. Only the spot itself when they leave no way through.
func drive_route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var start := Vector3(from.x, 0.0, from.z)
	var goal := Vector3(to.x, 0.0, to.z)
	var line: Array[Vector3] = []
	if absf(bank(start)) < RIVER_HX + 1.0:
		return line
	var shut := false
	for trench: Trench in Simulated.find_all(Trench):
		if trench.built() and hits_box(trench.local(start), trench.local(goal), Vector3.ZERO, Vector3(TRENCH_HALF.x + DRIVE_ROOM, 1.0, TRENCH_HALF.z + DRIVE_ROOM)):
			shut = true
	if not shut:
		return line
	line = route(start, goal, Vector3.ZERO, 1.0 if bank(start) > 0.0 else -1.0, DRIVE_ROOM, true)
	if line.is_empty():
		line.append(goal)
	else:
		line.remove_at(0)
	return line


# The shortest line along one bank that keeps this much room from everything solid. Empty when there is none.
# It searches from corner to corner, and only looks at the corners of things that turned out to be in the way.
# A pipe starts with a straight piece, lead, that needs room too. It keeps off everything on the ground, a vehicle only off what stops it.
func route(start: Vector3, goal: Vector3, lead: Vector3, side: float, room: float, vehicle: bool) -> Array[Vector3]:
	var none: Array[Vector3] = []
	var centers: Array[Vector3] = []
	var halves: Array[Vector3] = []
	var turns: Array[Vector2] = []
	# First, as only these are turned.
	for trench: Trench in Simulated.find_all(Trench):
		if trench.built() or not vehicle:
			centers.append(trench.position)
			halves.append(TRENCH_HALF)
			turns.append(trench.facing)
	for tree: BoardTree in Simulated.find_all(BoardTree):
		centers.append(tree.position)
		halves.append(TREE_HALF)
	for building: Building in Simulated.find_all(Building):
		centers.append(building.position)
		halves.append(Vector3(4.0, 0.0, 3.0))
	for machine: Machine in Simulated.find_all(Machine):
		centers.append(machine.position)
		halves.append(Vector3(MACHINE_HALF, 0.0, MACHINE_HALF))
	for dome: Dome in Simulated.find_all(Dome):
		centers.append(dome.position)
		halves.append(Vector3(DOME_HALF, 0.0, DOME_HALF))
	for heart: Heart in Simulated.find_all(Heart):
		centers.append(heart.position)
		halves.append(HEART_HALF)
	if vehicle:
		for mlrs: Mlrs in Simulated.find_all(Mlrs):
			if mlrs.built() and mlrs.state != Mlrs.State.DRIVING and mlrs.flat(start) > 0.5:
				centers.append(mlrs.position)
				halves.append(Vector3(1.8, 0.0, 1.8))
	else:
		for deposit: Deposit in Simulated.find_all(Deposit):
			centers.append(deposit.position)
			halves.append(Vector3(0.7, 0.0, 0.7))
		for bridge: Bridge in Simulated.find_all(Bridge):
			centers.append(bridge.position)
			halves.append(Vector3(BRIDGE_HX, 0.0, BRIDGE_HZ))
		for pond in Air.pond_spots():
			centers.append(Vector3(pond.x * side, 0.0, pond.z))
			halves.append(Vector3(pond.y, 0.0, pond.y))
	while turns.size() < centers.size():
		turns.append(Vector2(1.0, 0.0))
	for i in halves.size():
		centers[i] = Vector3(centers[i].x, 0.0, centers[i].z)
		var half := halves[i]
		halves[i] = Vector3(half.x + room, 1.0, half.z + room)
		if vehicle and (in_box(start, centers[i], halves[i], turns[i]) or in_box(goal, centers[i], halves[i], turns[i])):
			# Pressed against it, or sent right up to it.
			halves[i] = Vector3(half.x, 1.0, half.z)
			if in_box(start, centers[i], halves[i], turns[i]) or in_box(goal, centers[i], halves[i], turns[i]):
				centers[i].y = 1000.0
	if lead != Vector3.ZERO and box_on(start - lead, start, centers, halves, turns) >= 0:
		return none
	# Whether each corner of each box is clear of the other boxes: 0 is not known yet, then see corner_state().
	var clear: Array[int] = []
	clear.resize(centers.size() * 4)
	# Every spot reached so far, how long the line is up to there, where it came from, and whether it was gone on from.
	var spots: Array[Vector3] = [start]
	var costs: Array[float] = [0.0]
	var from: Array[int] = [-1]
	var done: Array[bool] = [false]
	for turn in 150:
		var here := -1
		var least := 100000.0
		for i in spots.size():
			var guess := costs[i] + spots[i].distance_to(goal)
			if not done[i] and guess < least:
				least = guess
				here = i
		if here < 0:
			return none
		if spots[here].distance_to(goal) < 0.01:
			var line: Array[Vector3] = []
			while here >= 0:
				line.append(spots[here])
				here = from[here]
			line.reverse()
			return line
		done[here] = true
		# Try the goal. Whatever stops that line gives its corners to try, and so on.
		var tries: Array[Vector3] = [goal]
		var known: Array[int] = []
		var at := 0
		while at < tries.size() and at < 120:
			var next := tries[at]
			at += 1
			var stop := box_on(spots[here], next, centers, halves, turns)
			if stop < 0:
				var bend := bend_on(spots[here], next, side, room)
				if bend != next:
					if not tries.has(bend):
						tries.append(bend)
					continue
				var cost := costs[here] + spots[here].distance_to(next)
				var old := spots.find(next)
				if old < 0:
					spots.append(next)
					costs.append(cost)
					from.append(here)
					done.append(false)
				elif cost < costs[old] - 0.001:
					costs[old] = cost
					from[old] = here
					done[old] = false
			elif not known.has(stop):
				var first := known.size()
				known.append(stop)
				# A corner inside another box leads on to that box, so a long wall is followed to its ends.
				while first < known.size():
					var box := known[first]
					first += 1
					for i in 4:
						var out := Vector3((halves[box].x + 0.05) * (1.0 if i < 2 else -1.0), 0.0, (halves[box].z + 0.05) * (1.0 if i % 2 == 0 else -1.0))
						var corner := centers[box] + out_of(out, turns[box])
						if clear[box * 4 + i] == 0:
							clear[box * 4 + i] = corner_state(corner, box, side, room, centers, halves, turns)
						var state := clear[box * 4 + i]
						if state == 1:
							tries.append(corner)
						elif state > 2 and not known.has(state - 3):
							known.append(state - 3)
	return none


# 1 when a corner of a box is a place to pass, 2 when it is off the table or in the river, and 3 more than the other box it is in.
func corner_state(at: Vector3, box: int, side: float, room: float, centers: Array[Vector3], halves: Array[Vector3], turns: Array[Vector2]) -> int:
	if absf(at.x) > TABLE_HX - 1.0 or absf(at.z) > TABLE_HZ - 1.0 or bank(at) * side < RIVER_HX + room:
		return 2
	for other in centers.size():
		# A little over, so a line of trenches gives the corners at its ends and turns, and none between.
		if other != box and in_box(at, centers[other], halves[other] + Vector3(0.1, 0.0, 0.1), turns[other]):
			return 3 + other
	return 1


func in_box(at: Vector3, center: Vector3, half: Vector3, turn: Vector2) -> bool:
	var off := into(at - center, turn)
	return absf(off.x) < half.x and absf(off.z) < half.z and absf(off.y) < 1.0


# The first of these boxes on a line along the ground, or -1.
func box_on(from: Vector3, to: Vector3, centers: Array[Vector3], halves: Array[Vector3], turns: Array[Vector2]) -> int:
	var best := -1
	var near := 100000.0
	for i in centers.size():
		var gap := from.distance_to(centers[i])
		if gap < near and hits_box(into(from - centers[i], turns[i]), into(to - centers[i], turns[i]), Vector3.ZERO, halves[i]):
			near = gap
			best = i
	return best


# Where a line along this bank has to go out around a bend of the river, or its own end when it stays dry.
func bend_on(from: Vector3, to: Vector3, side: float, room: float) -> Vector3:
	if from.x * side > RIVER_REACH and to.x * side > RIVER_REACH:
		return to
	var worst := to
	var most := RIVER_HX + room
	var parts := ceili(from.distance_to(to) / 2.0)
	for i in range(1, parts):
		var p := from.lerp(to, float(i) / float(parts))
		if bank(p) * side < most:
			most = bank(p) * side
			worst = Vector3(river_x(p.z) + side * (RIVER_HX + room + 1.0), 0.0, p.z)
	return worst


# Rain and pond water slow whatever moves through them.
func pace(speed: float, at: Vector3) -> float:
	for air: Air in Simulated.find_all(Air):
		if air.in_pond(at):
			return speed * POND_SLOW
		if air.rains(at):
			return speed * RAIN_SLOW
	return speed


# How high the ground is here: 0, or less inside a trench.
func floor_y(at: Vector3) -> float:
	var low := 0.0
	for trench: Trench in Simulated.find_all(Trench):
		if not trench.built() or absf(at.x - trench.position.x) > 6.0 or absf(at.z - trench.position.z) > 6.0:
			continue
		var off := trench.local(at)
		var x := (TRENCH_HALF.x - absf(off.x)) / TRENCH_SLOPE.x
		var z := (TRENCH_HALF.z - absf(off.z)) / TRENCH_SLOPE.z
		if x > 0.0 and z > 0.0:
			low = minf(low, -TRENCH_HALF.y * minf(1.0, minf(x, z)))
	return low


# A walk that ends in a trench ends in the middle of its width.
func settle(at: Vector3) -> Vector3:
	for trench: Trench in Simulated.find_all(Trench):
		var off := trench.local(at)
		if trench.built() and absf(off.x) < TRENCH_HALF.x and absf(off.z) < TRENCH_HALF.z:
			return trench.middle(at)
	return at


# The casing walls: nothing leaves the table.
func on_table(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -TABLE_HX + 0.3, TABLE_HX - 0.3), at.y, clampf(at.z, -TABLE_HZ + 0.3, TABLE_HZ - 0.3))


# Only a finished bridge crosses the oil.
func over_oil(at: Vector3, slack: float) -> bool:
	if absf(bank(at)) >= RIVER_HX + 0.3:
		return false
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= BRIDGE_HZ + slack:
			return false
	return true


# Nudged past the side of a deck: back onto it. No deck there any more: onto the nearer bank.
func dry_spot(at: Vector3) -> Vector3:
	if not over_oil(at, 0.0):
		return at
	if over_oil(at, 0.5):
		return Vector3(river_x(at.z) + (RIVER_HX + 0.3) * (1.0 if bank(at) >= 0.0 else -1.0), at.y, at.z)
	var spot := at
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= BRIDGE_HZ + 0.5:
			spot.z = clampf(at.z, bridge.position.z - BRIDGE_HZ, bridge.position.z + BRIDGE_HZ)
	return spot


# Stops the part of a move that would end over the oil. Runs before move_and_slide(), whose move lands after this step.
func dry_velocity(at: Vector3, speed: Vector3, delta: float) -> Vector3:
	if not over_oil(at + speed * delta, 0.0):
		return speed
	if absf(bank(at)) < RIVER_HX + 0.29:
		return Vector3(speed.x, speed.y, 0.0)
	# The part of the move that follows the bank, to a spot right on its edge.
	var slant := river_x(at.z + 0.5) - river_x(at.z - 0.5)
	var along := (speed.x * slant + speed.z) / (slant * slant + 1.0)
	var edge := river_x(at.z + along * delta) + (RIVER_HX + 0.301) * (1.0 if bank(at) >= 0.0 else -1.0)
	return Vector3((edge - at.x) / delta, speed.y, along)


# Metal in a deposit. Farther from the nearer base holds more.
func deposit_metal(at: Vector3) -> int:
	var base := Vector3(BASE_X if at.x >= 0.0 else -BASE_X, 0.0, 0.0)
	return DEPOSIT_NEAR + int(at.distance_to(base) * DEPOSIT_STEP)


# True when nothing solid and no thick cloud or fog stands between the two points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	return blocker(from, to) == ""


# What stops the line, or "" when it is clear. Building walls, hearts, and trees always count. So does the ground, for what stands in a trench. Cloud and fog count once they are thick enough.
func blocker(from: Vector3, to: Vector3) -> String:
	for building: Building in Simulated.find_all(Building):
		if building.blocks_line(from, to, self):
			return "building"
	for heart: Heart in Simulated.find_all(Heart):
		if hits_box(from, to, heart.position + Vector3(0.0, HEART_HALF.y, 0.0), HEART_HALF):
			return "heart"
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if hits_box(from, to, tree.position + Vector3(0.0, TREE_HALF.y, 0.0), TREE_HALF):
			return "tree"
	if to.y < 0.0 and from.y > 0.0:
		# The line has to go down through the opening. From high up it does, from far off along the ground it does not.
		var edge := from.lerp(to, from.y / (from.y - to.y))
		if floor_y(edge) >= 0.0:
			return "trench"
	for air: Air in Simulated.find_all(Air):
		if air.depth(from, to) >= Air.HIDES:
			return "cloud"
	return ""


func hits_box(from: Vector3, to: Vector3, center: Vector3, half: Vector3) -> bool:
	var dir := to - from
	var span := Vector2(0.0, 1.0)
	span = slab(span, from.x - center.x, dir.x, half.x)
	span = slab(span, from.y - center.y, dir.y, half.y)
	span = slab(span, from.z - center.z, dir.z, half.z)
	return span.x <= span.y


# Narrows the part of the line that is still inside the box. A miss leaves the start past the end.
# The leading underscore would make this local, so the name stays plain: simulated sight calls it.
func slab(span: Vector2, origin: float, step: float, extent: float) -> Vector2:
	if span.x > span.y:
		return span
	if absf(step) < 0.0001:
		if absf(origin) > extent:
			return Vector2(1.0, 0.0)
		return span
	var t1 := (-extent - origin) / step
	var t2 := (extent - origin) / step
	if t1 > t2:
		var swap := t1
		t1 = t2
		t2 = swap
	return Vector2(maxf(span.x, t1), minf(span.y, t2))
