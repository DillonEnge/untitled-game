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
# New units ride a belt out of the side of the forge, at -Z on both bases. It ends just outside the base, where they drop off.
# Where on it a ride starts, inside the forge, and where it ends, how high it is, and how long the drop takes and reaches.
const BELT_FROM := 26.4
const BELT_END := 37.2
const BELT_TOP := 0.7
const BELT_HALF := 1.65
const BELT_SPEED := 3.0
const BELT_FALL := 0.4
const BELT_REACH := 1.8
const BELT_SEC := (BELT_END - BELT_FROM) / BELT_SPEED + BELT_FALL
const DOME_X := 18.0
# Half the base pad.
const PAD := Vector3(24.0, 0.0, 32.0)
# What a walker keeps off around the heart: half the plinth with the claws on it. Then where the four masts stand, and half their feet.
const PLINTH := Vector3(10.7, 16.5, 14.7)
const MAST := Vector3(18.6, 0.0, 26.6)
const MAST_HALF := 0.7
# The top of the base's plates and of the curbs around them, and how far the corners are cut: along x plus along z.
const DECK_Y := 0.12
const CURB_Y := 0.32
const PAD_CUT := 46.67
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
# How long the head of a soldier that died under control still sends its view, weaker and weaker.
const RESPAWN := 4.0
# How long a ping stays on the table, and how long a head gesture lasts.
const PING_SEC := 3.0
const EMOTE_SEC := 1.6
# One spoken order. Those given meanwhile are part of it.
const SPEAK_SEC := 0.9
# From an order being spoken to the unit that was meant acting on it.
const HEAR_SEC := 0.4
# How long the way into a soldier takes, from the table or another body, and the way back.
const POSSESS_SEC := 1.1
# Thick cloud or fog between a possessed soldier and its player drains the signal, from full to cut in this many seconds.
# Clear air restores all of it in the next.
const LINK_DRAIN := 6.0
const LINK_MEND := 3.0
# After a cut, how long the view takes to clear. Nobody can be possessed until then.
const CUT_SEC := 2.0
const START_SOLDIERS := 2
# The first of them starts as the operator of the forge.
const START_WORKERS := 2
const DEPOSIT_COUNT := 8
# Trees on each half of the table, at new places every match, and how far apart they keep.
const TREES := 26
const TREE_GAP := 10.0
# Half the block a tree fills, for walkers, shots and sight. board_tree.tscn and tree.sculta follow it.
const TREE_HALF := Vector3(2.4, 3.6, 2.4)
# Half of what can be seen of the largest tree and of a building, which is more than what they block.
const TREE_LOOK := Vector3(2.6, 4.8, 2.6)
const HOUSE_LOOK := Vector3(4.4, 4.0, 3.5)
# No tree stands this near the line between the bases, so there is always a way through.
const TREE_LANE := 36.0
# A deposit holds this much, plus the cube of how far it sits from its bank's base over DEPOSIT_RISE. Those by the base pay for a
# humvee and a crew, about 8 at 35 m, and the riches lie by the river: 59 at 110 m, 141 at 150 m.
const DEPOSIT_NEAR := 6
const DEPOSIT_RISE := 25000.0
const CARRY_CAP := 1
const MACHINE_HP := 50
# How near the terminal of a forge somebody has to stand to operate it.
const POST_REACH := 1.5
const GEN_BOTH := 8.0
const GEN_SOLID := 14.0
# One queued worker or soldier takes this much metal from the bank.
const UNIT_METAL := 1
# Orders one side may have waiting, the unit being built included.
const FORGE_MAX := 10
const HEART_HP := 25
# The players walk in and shake hands before a match, and one of them dies after it. No orders count meanwhile.
const OPENING := 7.0
const CLOSING := 9.5
# A player whose machine never gets ready does not hold up the match for longer than this.
const LATE := 60.0
# How long a match lasts, in seconds, once both seats are taken. Then the side with more heart and glass left wins.
const MATCH_SEC := 900.0
# Glass around the heart takes hits first. The heart can be hurt only after this is gone.
const GLASS_HP := 200
# A round this near an earlier blow finds the glass cracked, and does more with each, up to this many times as much.
const CRACK_REACH := 0.6
const CRACK_MOST := 3
# After the glass breaks, the heart loses 1 hp on this beat.
const HEART_BLEED := 1.0
# Covers the whole base, the top of the heart included.
const DOME_RANGE := 45.0
# Two whole salvos.
const DOME_AMMO := 12
# Faster than a rocket, so it can leave late and still meet one at the edge of the dome's range.
const DOME_SPEED := 60.0
# Its tubes: the mouth from the middle of the dome, half the gap between the outer ones, and the way they point. dome.sculta has them.
const DOME_MOUTH := Vector3(0.0, 4.3, -1.3)
const DOME_TUBE := 0.9
const DOME_WAY := Vector3(0.0, 0.77, -0.64)
const RAIN_SLOW := 0.8
# Units wade through a pond.
const POND_SLOW := 0.6
# Slow on foot. Whatever has to go far goes by humvee, over three times as fast.
const SOLDIER_SPEED := 4.2
# No gun and no rounds to carry.
const WORKER_SPEED := 4.8
# What is left of the speed of whoever carries metal or oil. A loaded worker is slower than a soldier.
const LOADED := 0.8
# How fast a possessed one gains and loses speed. It glides a little.
const SOLDIER_ACCEL := 48.0
# Forge humvee. Speed is over three times that of a soldier on foot.
const HUMVEE_METAL := 3
const HUMVEE_SPEED := 14.0
# A possessed driver steers: speed gained per second, and radians turned per second at speed.
const HUMVEE_ACCEL := 12.0
const HUMVEE_TURN := 1.8
const HUMVEE_BOARD := 3.0
# What a vehicle takes from the enemy's units and structures it runs into, for each meter a second of the speed it hits them with.
const RAM := 0.5
# A soldier at the wheel and three more, soldiers or workers.
const HUMVEE_SEATS := 4
# This many of the soldiers aboard stand in the hatch of its roof and shoot. Where their feet are then, from the middle of the humvee,
# and how far from each other.
const HATCH := 2
const HATCH_AT := Vector3(0.0, 0.62, 0.26)
const HATCH_GAP := 0.4
# What each flat tyre takes of a vehicle's speed, and what is always left of it.
const FLAT := 0.2
const FLAT_LEAST := 0.3
# How far up a deployed launcher tips its pod, in radians. Then the middle of the pod and half its size, from where it turns.
const POD_TILT := 0.75
const POD_AT := Vector3(0.0, 0.6, -0.45)
const POD_HALF := Vector3(0.85, 0.5, 1.15)
# How much metal it hauls, how near a worker has to be to put some in, and how near metal lies to where it waits for that.
const HUMVEE_CARGO := 12
const LOAD_REACH := 3.0
const HAUL_REACH := 6.0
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
# Unordered soldiers shoot at quiet enemies only this near, slower than a possessed gun, after a short pause.
const HOLD_SIGHT := 16.0
const AI_RANGE := 18.0
const AI_RELOAD := 1.2
const AI_WIND := 0.45
const MINE_RANGE := 2.5
# How long a worker digs for one metal.
const MINE_SEC := 2.0
# From the middle of the base. Wide enough to deliver from behind a machine.
const BASE_RANGE := 30.0
const GUN_DAMAGE := 1
const GUN_RELOAD := 0.4
# How fast a round flies, and how hard it drifts to a side at most, in meters a second for each second. From 10 m all rounds land within
# 13 cm of where they were aimed, the size of a plate. From 20 m that is 0.5 m and from 40 m 2 m. Nothing else limits the range.
const GUN_SPEED := 150.0
const GUN_DRIFT := 58.5
# How far off a soldier without a player notices the flash of a gun and shoots back. Farther off hardly a round would hit.
const AI_REACH := 40.0
# How far its hands stray from its aim at most, in radians.
const AI_STRAY := 0.03
# Metal a bridge takes, carried to it one load at a time, and the hits that bring it down.
const BRIDGE_COST := 4
const BRIDGE_HP := 20
const BRIDGE_HZ := 2.0
# Half its length. It reaches both banks where the river runs at a slant.
const BRIDGE_HX := 6.0
# How high its planks lie, how far its aprons slope down from there, and how far its rails reach along it and stand from its middle.
const BRIDGE_TOP := 0.3
const BRIDGE_APRON := 1.2
const RAIL := Vector3(5.1, 0.0, 1.87)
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
# A finished pipe stops units, but for a ramp on about every third of its lengths. Half a ramp at the ground, and half its flat top:
# x along the pipe, z across it. assets/sculta/pipe_ramp.sculta follows these.
const PIPE_PIECE := 6.0
const RAMP_EVERY := 3
const RAMP_HALF := Vector3(2.7, 0.85, 3.2)
const RAMP_TOP := Vector3(2.0, 0.0, 1.0)
const RAMP_ROOT := 0.6
# Where a walk over a ramp starts and ends, from the pipe. The pump and the tank are this much wider than the pipe.
const RAMP_FOOT := 3.9
const STUCK_SEC := 1.5
const PIPE_ENDS := 0.5
# The same from the middle of a vehicle.
const DRIVE_ROOM := 2.0
# Oil and fuel are counted in whole liters. A can is what a soldier carries, what one unit burns, and what one press of arms burns.
const CAN := 20
# On this beat, in seconds, a pipe moves PIPE_LITERS, or loses PIPE_LEAK while it is torn. It has to fill before any oil comes out.
const PIPE_FLOW := 1.0
const PIPE_LITERS := 1
const PIPE_LEAK := 2
# Liters in each meter of pipe.
const PIPE_HOLDS := 0.16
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
# Seconds to fill one of its tubes, one after the other.
const MLRS_LOAD := 16.0 / 6.0
# Its tubes, and the seconds between two rockets.
const SALVO := 6
const SALVO_GAP := 0.35
const ROCKET_SPEED := 40.0
const ROCKET_ARC := 30.0
# How high one goes off that is set to burst in the clouds.
const ROCKET_HIGH := 48.0
const ROCKET_RADIUS := 5.0
# A worker burns one full can of oil at a pond in this time, and it boils this much of the water away. A full pond has 40.
const BOIL_SEC := 10.0
const BOIL_WATER := 5.0
const ROCKET_SOLDIER := 2
const ROCKET_HEAVY := 8
# Munitions. Each side has one stock of arms for everything that shoots, and the forge presses more by itself out of spare metal.
# A press takes 1 metal, and 1 oil when there is some, which doubles what comes out. METAL_KEEP stays in the bank for units and plans,
# and is what a match starts with.
const ARMS_START := 40
const ARMS_CAP := 60
const ARMS_SEC := 10.0
const ARMS_SOLID := 4
const ARMS_OIL := 8
const METAL_KEEP := 3
# One round for a gun takes 1. The dome, and a humvee that no launcher waits for, leave the last ARMS_KEEP for the guns.
const ROCKET_ARMS := 4
# A soldier carries one charge, and fills up with another where it fills its gun. At the base the last ARMS_KEEP stay for the guns.
const CHARGE_ARMS := 8
const CHARGE_HEAVY := 40
const CHARGE_FUSE := 5.0
# The squad near its leader plants its charges along with it.
const CHARGE_CALL := 10.0
# What a rocket in every tube takes. A launcher loads from its own rack, which holds twice that. It fills near its base, or beside a humvee.
const SALVO_ARMS := 24
const MLRS_ARMS := 48
# A box of arms ordered from the forge.
const BOX_METAL := 2
const BOX_ARMS := 16
const ARMS_KEEP := 12
const DOME_RELOAD := 10.0
# What a soldier carries. It fills up by itself near its base, or beside a humvee, which carries a crate of its own and fills that at the base.
const ROUNDS := 16
const HUMVEE_ARMS := 48
const SUPPLY_BASE := 40.0
const SUPPLY_RIDE := 8.0
# Liters in the tank of a vehicle, what it burns for each meter, and how much of its speed is left when it runs dry.
# One tank lasts for 4 km, seven times across the table. It fills by itself near its base, from the fuel there and then from the oil.
const TANK := 40.0
const BURN := 0.01
const LIMP := 0.25
# The ground is a net of triangles over squares this wide, no higher than HILL_TOP. war_view.gd draws the same net.
const HILL_CELL := 4.0
const HILL_COLS := 135
const HILL_ROWS := 72
const HILL_TOP := 11.0

var setup_done := false
# This match's hills. 0 is a flat table.
var ground_seed := 0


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
	# A bend where a pump stands is reached from its other side.
	for pipe: Pipe in Simulated.find_all(Pipe):
		if best != to and pipe.stands.size() > 1 and pipe.covers(best, 2.5):
			best.z += signf(to.z - from.z) * 3.0
	return best


# Where a walk heads next: over a bridge when the oil is in the way, then around solid cover.
func way(from: Vector3, to: Vector3, pad: float) -> Vector3:
	var next := over_pipe(from, cross_goal(from, to), pad)
	# The way around cover can meet the pipe too.
	return over_pipe(from, detour(from, next, pad), pad)


# Where the ramps of a pipe along this line go: x and z are the place, and y is the angle the pipe runs at there.
# One whose foot would stand in something moves on to the next length.
func pipe_ramps(line: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var since := RAMP_EVERY - 2
	var spare := Vector3.ZERO
	var longest := 0.0
	# The first leg is the pump and the last one the tank.
	for leg in range(1, line.size() - 2):
		var way := line[leg + 1] - line[leg]
		var turn := atan2(way.z, way.x)
		var parts := maxi(1, roundi(way.length() / PIPE_PIECE))
		if way.length() > longest:
			longest = way.length()
			spare = line[leg] + way * 0.5
			spare.y = turn
		for i in range(parts):
			since += 1
			var spot := line[leg] + way * ((float(i) + 0.5) / float(parts))
			spot.y = turn
			if since >= RAMP_EVERY and way.length() >= PIPE_PIECE * 0.9 and ramp_clear(spot):
				out.append(spot)
				since = 0
	if out.is_empty() and longest > 0.0:
		out.append(spare)
	return out


# The plane that fits the ground under a ramp best: its height in the middle, and how much it climbs for each meter along the pipe
# and across it. The ramp lies on this, and the pipe in it stays under its top.
func ramp_bed(ramp: Vector3) -> Vector3:
	var along := Vector2(cos(ramp.y), sin(ramp.y))
	var bed := Vector3.ZERO
	var highs: Array[float] = []
	for i in range(-2, 3):
		for j in range(-2, 3):
			var x := float(i) * RAMP_HALF.x * 0.5
			var z := float(j) * RAMP_HALF.z * 0.5
			var high := ground(Vector3(ramp.x + along.x * x - along.y * z, 0.0, ramp.z + along.y * x + along.x * z))
			highs.append(high)
			bed.x += high / 25.0
			# 50 is the sum of i * i over all 25 spots.
			bed.y += high * float(i) / (50.0 * RAMP_HALF.x * 0.5)
			bed.z += high * float(j) / (50.0 * RAMP_HALF.z * 0.5)
	# A hump would swallow a part of its slopes, so it rides up over that.
	var hump := 0.0
	for i in range(-2, 3):
		for j in range(-2, 3):
			var part := minf(float(2 - absi(i)) * RAMP_HALF.x * 0.5 / (RAMP_HALF.x - RAMP_TOP.x), float(2 - absi(j)) * RAMP_HALF.z * 0.5 / (RAMP_HALF.z - RAMP_TOP.z))
			hump = maxf(hump, highs[(i + 2) * 5 + j + 2] - bed.x - bed.y * float(i) * RAMP_HALF.x * 0.5 - bed.z * float(j) * RAMP_HALF.z * 0.5 - RAMP_HALF.y * minf(part, 1.0))
	bed.x += minf(hump, 0.4)
	var half := Vector3(along.x, 0.0, along.y) * PIPE_PIECE * 0.5
	var middle := Vector3(ramp.x, 0.0, ramp.z)
	bed.x = maxf(bed.x, (ground(middle - half) + ground(middle + half)) * 0.5 - 0.1)
	return bed


func ramp_clear(ramp: Vector3) -> bool:
	var a := ramp_spot(ramp, -RAMP_FOOT)
	var b := ramp_spot(ramp, RAMP_FOOT)
	var room := RAMP_TOP.x
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if hits_box(a, b, Vector3(tree.position.x, 0.0, tree.position.z), Vector3(TREE_HALF.x + room, 1.0, TREE_HALF.z + room)):
			return false
	for building: Building in Simulated.find_all(Building):
		if hits_box(a, b, Vector3(building.position.x, 0.0, building.position.z), Vector3(4.0 + room, 1.0, 3.0 + room)):
			return false
	for deposit: Deposit in Simulated.find_all(Deposit):
		if hits_box(a, b, Vector3(deposit.position.x, 0.0, deposit.position.z), Vector3(0.7 + room, 1.0, 0.7 + room)):
			return false
	for trench: Trench in Simulated.find_all(Trench):
		if hits_box(trench.local(a), trench.local(b), Vector3.ZERO, Vector3(TRENCH_HALF.x + room, 1.0, TRENCH_HALF.z + room)):
			return false
	for heart: Heart in Simulated.find_all(Heart):
		for i in range(4):
			if hits_box(a, b, heart.position + mast_at(i), Vector3(MAST_HALF + room, 1.0, MAST_HALF + room)):
				return false
		if hits_box(a, b, heart.position, PLINTH + Vector3(room, 0.0, room)):
			return false
	for dome: Dome in Simulated.find_all(Dome):
		if hits_box(a, b, dome.position, Vector3(DOME_HALF + room, 1.0, DOME_HALF + room)):
			return false
	return true


# A spot seen from a ramp: x along the pipe, z across it.
static func on_ramp(ramp: Vector3, at: Vector3) -> Vector3:
	return into(Vector3(at.x - ramp.x, 0.0, at.z - ramp.z), Vector2(cos(ramp.y), sin(ramp.y)))


# This far out from the middle of a ramp, across the pipe.
static func ramp_spot(ramp: Vector3, across: float) -> Vector3:
	return Vector3(ramp.x - sin(ramp.y) * across, 0.0, ramp.z + cos(ramp.y) * across)


# How far to each side of a ramp's middle a unit can cross.
static func ramp_room(pad: float) -> float:
	return RAMP_TOP.x + 0.35 - pad


# How far the ramps of a pipe and the planks of a bridge lift what goes over them. In a pond it is below 0.
func climb(at: Vector3) -> float:
	var lift := 0.0
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= BRIDGE_HZ + 0.1:
			var past := absf(at.x - bridge.position.x) - BRIDGE_HX
			lift = maxf(lift, BRIDGE_TOP * clampf(1.0 - past / BRIDGE_APRON, 0.0, 1.0))
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.stands.size() < 2:
			continue
		for i in range(pipe.open.size()):
			var ramp := pipe.open[i]
			if absf(at.x - ramp.x) > 8.0 or absf(at.z - ramp.z) > 8.0:
				continue
			var off := on_ramp(ramp, at)
			var part := minf((RAMP_HALF.x - absf(off.x)) / (RAMP_HALF.x - RAMP_TOP.x), (RAMP_HALF.z - absf(off.z)) / (RAMP_HALF.z - RAMP_TOP.z))
			# Its slopes go on down into the ground, as far as RAMP_ROOT.
			if part * RAMP_HALF.y < -RAMP_ROOT:
				continue
			var bed := pipe.beds[i]
			lift = maxf(lift, bed.x + bed.y * off.x + bed.z * off.z + RAMP_HALF.y * minf(part, 1.0) - ground(at))
	for air: Air in Simulated.find_all(Air):
		lift -= air.sink(at)
	return lift


# The rails of a bridge keep what is on it from its sides, and what is beside it off them.
func off_rails(was: Vector3, at: Vector3, half: float) -> Vector3:
	var spot := at
	for bridge: Bridge in Simulated.find_all(Bridge):
		var now := at.z - bridge.position.z
		if not bridge.built() or absf(at.x - bridge.position.x) > RAIL.x or absf(now) > RAIL.z + 0.2 + half:
			continue
		if absf(was.z - bridge.position.z) < RAIL.z:
			spot.z = bridge.position.z + clampf(now, half - RAIL.z, RAIL.z - half)
		elif absf(bank(at)) > RIVER_HX + half:
			spot.z = bridge.position.z + (RAIL.z + 0.2 + half) * (1.0 if now >= 0.0 else -1.0)
	return spot


# Where a move from one spot to another ends beside a pipe: outside it, or on a ramp and not off its side.
# A pipe runs at any angle and has no body, so this stands in for one. pad is about half the unit's width.
func off_pipes(was: Vector3, at: Vector3, pad: float) -> Vector3:
	var spot := at
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.stands.size() < 2 or not pipe.covers(at, RAMP_HALF.z):
			continue
		var free := ramp_room(pad)
		var held := false
		for ramp in pipe.open:
			var now := on_ramp(ramp, at)
			var old := on_ramp(ramp, was)
			if absf(now.z) > RAMP_HALF.z:
				continue
			if absf(now.x) <= free:
				held = true
			elif absf(old.x) <= free + 0.01 and absf(old.z) < pad + 0.2:
				# It slides down along the edge, or a unit that only passes by would hang there.
				var back := out_of(Vector3(clampf(now.x, -free, free), 0.0, now.z + signf(now.z) * (absf(now.x) - free)), Vector2(cos(ramp.y), sin(ramp.y)))
				spot = Vector3(ramp.x + back.x, at.y, ramp.z + back.z)
				held = true
		if held:
			continue
		# Twice, as one leg can push into the next at a turn.
		for i in range(2):
			for leg in range(1, pipe.stands.size()):
				spot = off_leg(was, spot, pipe.stands[leg - 1], pipe.stands[leg], pad + 0.15 + (PIPE_ENDS if leg == 1 or (leg == pipe.stands.size() - 1 and pipe.built()) else 0.0))
	return spot


func off_leg(was: Vector3, at: Vector3, from: Vector3, to: Vector3, room: float) -> Vector3:
	var way := to - from
	var long := way.length()
	var turn := Vector2(way.x / long, way.z / long)
	var now := into(Vector3(at.x - from.x, 0.0, at.z - from.z), turn)
	var end := clampf(now.x, 0.0, long)
	var gap := Vector2(now.x - end, now.z)
	if gap.length() >= room:
		return at
	if now.x == end:
		# Back to the side it came from.
		now.z = room if into(Vector3(was.x - from.x, 0.0, was.z - from.z), turn).z >= 0.0 else -room
	elif gap.length() > 0.001:
		gap = gap.normalized() * room
		now = Vector3(end + gap.x, 0.0, gap.y)
	var back := out_of(now, turn)
	return Vector3(from.x + back.x, at.y, from.z + back.z)


# Half of what stands at the end of a pipe: the still, or nothing yet.
func pipe_end(pipe: Pipe) -> float:
	return MACHINE_HALF if pipe.built() else 0.0


# Which legs of a pipe a straight walk crosses. A walk that ends at the pipe itself does not cross it.
# The still counts as part of the last leg. Behind the still the way is open, but the walk changes sides there too:
# that is one more leg, numbered stands.size(). So each spot has one side, whichever way a walk goes.
func pipe_legs(pipe: Pipe, from: Vector3, to: Vector3) -> Array[int]:
	var out: Array[int] = []
	for leg in range(1, pipe.stands.size()):
		var start := pipe.stands[leg - 1]
		var way := pipe.stands[leg] - start
		var long := way.length()
		var turn := Vector2(way.x / long, way.z / long)
		var a := into(Vector3(from.x - start.x, 0.0, from.z - start.z), turn)
		var b := into(Vector3(to.x - start.x, 0.0, to.z - start.z), turn)
		if (a.z >= 0.0) == (b.z >= 0.0) or absf(b.z) < 0.3 and b.x > -0.5 and b.x < long + 0.5:
			continue
		var along := lerpf(a.x, b.x, a.z / (a.z - b.z))
		var last := leg == pipe.stands.size() - 1
		if along >= 0.0 and (along < long or last):
			out.append(leg if along < long + pipe_end(pipe) * 2.0 + 1.0 else leg + 1)
	return out


# Where a walk heads next when a pipe is in its way: to the foot of the ramp that makes the shortest way, then over it.
# A walk that would cross it and come back goes round the turn of the pipe instead.
func over_pipe(from: Vector3, to: Vector3, pad: float) -> Vector3:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.stands.size() < 2:
			continue
		var legs := pipe_legs(pipe, from, to)
		if legs.is_empty() or legs[0] == pipe.stands.size():
			continue
		if legs.size() % 2 == 0:
			return round_pipe(pipe, from, to, legs, pad)
		var best := to
		var least := 100000.0
		for ramp in pipe.open:
			var here := on_ramp(ramp, from)
			var side := RAMP_FOOT if here.z >= 0.0 else -RAMP_FOOT
			# At its foot or on it already.
			if absf(here.x) <= ramp_room(pad) and absf(here.z) <= RAMP_FOOT + 0.5:
				return ramp_spot(ramp, -side)
			# Behind a turn the near foot can be the other one.
			if pipe_legs(pipe, from, ramp_spot(ramp, side)).size() % 2 == 1:
				side = -side
			var near := ramp_spot(ramp, side)
			var far := ramp_spot(ramp, -side)
			var cost := from.distance_to(near) + Vector2(far.x - to.x, far.z - to.z).length()
			if cost < least:
				least = cost
				best = near
		# Or round the back of the still, where the pipe ends, or round the open end of one that is still being built. The shortest way wins, so it stays the shortest with every step.
		var last := pipe.stands.size() - 1
		var end := pipe.stands[last]
		var way := end - pipe.stands[last - 1]
		var turn := Vector2(way.x, way.z).normalized()
		var off := into(Vector3(from.x - end.x, 0.0, from.z - end.z), turn)
		var half := pipe_end(pipe)
		var wide := half + pad + 0.8
		var hand := wide if off.z >= 0.0 else -wide
		var one := out_of(Vector3(half + wide, 0.0, hand), turn)
		var two := out_of(Vector3(half + wide, 0.0, -hand), turn)
		var near_back := Vector3(end.x + one.x, 0.0, end.z + one.z)
		var far_back := Vector3(end.x + two.x, 0.0, end.z + two.z)
		var rest := from.distance_to(far_back) if off.x >= half + wide - 0.3 else from.distance_to(near_back) + wide * 2.0
		if rest + Vector2(far_back.x - to.x, far_back.z - to.z).length() < least:
			return far_back if off.x >= half + wide - 0.3 else near_back
		legs = pipe_legs(pipe, from, best)
		if legs.size() >= 2:
			return round_pipe(pipe, from, best, legs, pad)
		return best
	return to


# A unit that starts over a ramp goes on to its far foot. On the top the best way on can change with every step.
# over is that foot, or zero for a unit that is not crossing. next is where it would head.
func crossing(from: Vector3, next: Vector3, over: Vector3, pad: float) -> Vector3:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.stands.size() < 2:
			continue
		for ramp in pipe.open:
			var here := on_ramp(ramp, from)
			if absf(here.x) > ramp_room(pad) + 0.1 or absf(here.z) > RAMP_FOOT + 0.5:
				continue
			var to := next if over == Vector3.ZERO else over
			var end := on_ramp(ramp, to)
			if absf(end.x) < 0.05 and absf(absf(end.z) - RAMP_FOOT) < 0.05 and absf(end.z - here.z) > 0.8:
				return to
	return Vector3.ZERO


# How near a walk has to get to a spot. Where a vehicle stands, beside it is as near as anybody gets.
func arrives(at: Vector3, close: float) -> float:
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.flat(at) < 1.2 and humvee.velocity.length() < 0.1:
			return maxf(close, 2.5)
	return close


# Watches a walk that gets nowhere, as when two ways round something look equally short. The answer goes back in as rest at the next step:
# where the unit was in x and y, and in z the seconds it has been about there. It starts over once the unit gets away or arrives.
func rested(rest: Vector3, from: Vector3, to: Vector3, delta: float) -> Vector3:
	var moved := Vector2(from.x - rest.x, from.z - rest.y).length()
	if moved > (1.5 if rest.z < STUCK_SEC else 18.0) or Vector2(to.x - from.x, to.z - from.z).length() < 4.0:
		return Vector3(from.x, from.z, 0.0)
	return Vector3(rest.x, rest.y, rest.z + delta)


# A stuck unit goes off to one side for a moment and then tries again for longer, to another side each time.
func stuck(rest: Vector3) -> bool:
	return fposmod(rest.z, STUCK_SEC * 4.0) >= STUCK_SEC and fposmod(rest.z, STUCK_SEC * 4.0) < STUCK_SEC * 2.0


func aside(rest: Vector3, to: Vector3) -> Vector3:
	var way := Vector2(to.x - rest.x, to.z - rest.y).normalized() * 14.0
	var turn := int(rest.z / (STUCK_SEC * 4.0)) % 4
	var hand := 1.0 if turn % 2 == 0 else -1.0
	var back := 0.0 if turn < 2 else 1.0
	return on_table(Vector3(rest.x - way.y * hand - way.x * back, to.y, rest.y + way.x * hand - way.y * back))


# The turn of a pipe that sticks out farthest into a walk, and some room past it.
func round_pipe(pipe: Pipe, from: Vector3, to: Vector3, legs: Array[int], pad: float) -> Vector3:
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	var best := to
	var most := 0.0
	for i in range(legs[0], legs[legs.size() - 1]):
		var off := into(Vector3(pipe.stands[i].x - from.x, 0.0, pipe.stands[i].z - from.z), way)
		if absf(off.z) > most:
			most = absf(off.z)
			var out := out_of(Vector3(0.0, 0.0, signf(off.z) * (pad + 1.2)), way)
			best = Vector3(pipe.stands[i].x + out.x, 0.0, pipe.stands[i].z + out.z)
	return best


# Straight walks stick on trees, buildings, bases, MLRS launchers and parked humvees. Head for a corner of the nearest one in the way.
# Vehicles keep out of trenches with drive_route().
# pad is half the walker's width plus a little room. Cover that holds the goal is walked up to, not around.
func detour(from: Vector3, goal: Vector3, pad: float) -> Vector3:
	var to := goal
	for machine: Machine in Simulated.find_all(Machine):
		if machine.kind != 0:
			continue
		# Into or out of the nook between the forge and its belt: by the end of the belt, if one of the two is in between.
		var long := (BELT_END - MACHINE_Z - MACHINE_HALF) * 0.5
		var belt := Vector3(machine.position.x, 0.0, machine.position.z - MACHINE_HALF - long)
		if not hits_box(from, goal, belt, Vector3(BELT_HALF + pad, 1.0, long + pad)) and not hits_box(from, goal, machine.position, Vector3(MACHINE_HALF + pad, 1.0, MACHINE_HALF + pad)):
			continue
		for spot: Vector3 in [from, goal]:
			if in_nook(spot - belt, long, pad):
				to = Vector3(belt.x + (BELT_HALF + pad + 0.8) * (1.0 if spot.x >= belt.x else -1.0), 0.0, -BELT_END - pad - 0.8)
				break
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
		var size := PLINTH + Vector3(pad, 0.0, pad)
		if from.distance_to(heart.position) < near and in_way(from, to, heart.position, size):
			near = from.distance_to(heart.position)
			center = heart.position
			half = size
		var foot := Vector3(MAST_HALF + pad, 1.0, MAST_HALF + pad)
		for i in range(4):
			var mast := heart.position + mast_at(i)
			if from.distance_to(mast) < near and in_way(from, to, mast, foot):
				near = from.distance_to(mast)
				center = mast
				half = foot
	for machine: Machine in Simulated.find_all(Machine):
		var middle := machine_middle(machine)
		var size := machine_half(machine) + Vector3(pad, 1.0, pad)
		if from.distance_to(middle) < near and in_way(from, to, middle, size):
			near = from.distance_to(middle)
			center = middle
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
	for humvee: Humvee in Simulated.find_all(Humvee):
		# One that stands. Whoever wants to get in walks up to it.
		var size := Vector3(1.35 + pad, 1.0, 1.35 + pad)
		if not humvee is Mlrs and humvee.belt <= 0.0 and humvee.velocity.length() < 0.1 and humvee.flat(from) > 0.5 and from.distance_to(humvee.position) < near and in_way(from, to, humvee.position, size):
			near = from.distance_to(humvee.position)
			center = humvee.position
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
		# Never over a pipe while there is a corner on this side of it, or the unit would cross and have to come back.
		for pipe: Pipe in Simulated.find_all(Pipe):
			if pipe.stands.size() > 1:
				for crossed in pipe_legs(pipe, from, corner):
					d += 5000.0 if crossed < pipe.stands.size() else 0.0
		if d < best_d:
			best_d = d
			best = corner
	return best


func in_nook(off: Vector3, long: float, pad: float) -> bool:
	return absf(off.x) < MACHINE_HALF + pad and absf(off.z) < long + pad


# From the heart to each of its base's masts.
static func mast_at(i: int) -> Vector3:
	return Vector3(MAST.x * (1.0 if i < 2 else -1.0), 0.0, MAST.z * (1.0 if i % 2 == 0 else -1.0))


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


# Whether a vehicle at this spot may stand partly where a trench is, whichever way it is turned. A launcher is the longest.
static func parked_on(at: Vector3, trench: Vector3, facing: Vector2) -> bool:
	var spot := into(Vector3(at.x - trench.x, 0.0, at.z - trench.z), facing)
	return absf(spot.x) < TRENCH_HALF.x + 2.4 and absf(spot.z) < TRENCH_HALF.z + 2.4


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
		centers.append(machine_middle(machine))
		halves.append(machine_half(machine))
	for dome: Dome in Simulated.find_all(Dome):
		centers.append(dome.position)
		halves.append(Vector3(DOME_HALF, 0.0, DOME_HALF))
	for heart: Heart in Simulated.find_all(Heart):
		centers.append(heart.position)
		halves.append(PLINTH)
		for i in range(4):
			centers.append(heart.position + mast_at(i))
			halves.append(Vector3(MAST_HALF, 0.0, MAST_HALF))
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


# Chance for one corner of the noise, 0 to 1. The numbers stay small, so every machine gets the same.
static func chance(col: int, row: int, salt: int) -> float:
	var mix := (col * 157 + row * 2741 + salt * 911 + 500000) % 46337
	mix = (mix * mix + 17) % 46337
	mix = (mix * mix + row + 271) % 46337
	mix = (mix * mix + col + 205) % 46337
	return float(mix) / 46337.0


# Gradient noise: each corner leans its own way, and the leans are blended. About -0.7 to 0.7.
static func noise(x: float, z: float, salt: int) -> float:
	var col := floori(x)
	var row := floori(z)
	var dx := x - float(col)
	var dz := z - float(row)
	var a := chance(col, row, salt) * TAU
	var b := chance(col + 1, row, salt) * TAU
	var c := chance(col, row + 1, salt) * TAU
	var d := chance(col + 1, row + 1, salt) * TAU
	var u := smoothstep(0.0, 1.0, dx)
	var near := lerpf(cos(a) * dx + sin(a) * dz, cos(b) * (dx - 1.0) + sin(b) * dz, u)
	var far := lerpf(cos(c) * dx + sin(c) * (dz - 1.0), cos(d) * (dx - 1.0) + sin(d) * (dz - 1.0), u)
	return lerpf(near, far, smoothstep(0.0, 1.0, dz))


# How high the hills are here: two sizes of noise. It is level along the river, at the bases, the ponds, the buildings and under
# the cable of each heart. Turned half round the middle it is the same, so neither side gets the better ground.
static func hill(x: float, z: float, salt: int) -> float:
	if salt == 0:
		return 0.0
	var off := x - river_x(z)
	if off < 0.0:
		x = -x
		z = -z
	var flat := smoothstep(8.0, 48.0, absf(off))
	flat *= smoothstep(0.0, 38.0, Vector2(maxf(absf(x - BASE_X) - PAD.x - 4.0, 0.0), maxf(absf(z) - PAD.z - 4.0, 0.0)).length())
	flat *= smoothstep(0.0, 30.0, Vector2(maxf(absf(x - 162.0) - 7.0, 0.0), maxf(z, 0.0)).length())
	flat *= level_round(x - 77.0, absf(z) - 35.0, 24.0)
	flat *= level_round(x - 217.0, z, 29.0)
	flat *= level_round(x - 84.0, absf(z) - 120.0, 7.0)
	flat *= level_round(x - 156.0, z - 102.0, 7.0)
	if flat <= 0.0:
		return 0.0
	return flat * HILL_TOP * smoothstep(-0.45, 0.5, noise(x / 70.0, z / 70.0, salt) + 0.35 * noise(x / 29.0, z / 29.0, salt + 7))


# 0 within this reach of a spot, and 1 well outside it.
static func level_round(x: float, z: float, reach: float) -> float:
	return smoothstep(reach, reach + 34.0, sqrt(x * x + z * z))


# How high the ground is here, trenches left out.
func ground(at: Vector3) -> float:
	if ground_seed == 0:
		return 0.0
	var x := clampf((at.x + TABLE_HX) / HILL_CELL, 0.0, float(HILL_COLS) - 0.001)
	var z := clampf((at.z + TABLE_HZ) / HILL_CELL, 0.0, float(HILL_ROWS) - 0.001)
	var col := floori(x)
	var row := floori(z)
	var dx := x - float(col)
	var dz := z - float(row)
	var left := float(col) * HILL_CELL - TABLE_HX
	var top := float(row) * HILL_CELL - TABLE_HZ
	var near := hill(left, top, ground_seed)
	var far := hill(left + HILL_CELL, top + HILL_CELL, ground_seed)
	# Each square is two triangles, split from this corner to the far one.
	if dx > dz:
		var side := hill(left + HILL_CELL, top, ground_seed)
		return near + (side - near) * dx + (far - side) * dz
	var side := hill(left, top + HILL_CELL, ground_seed)
	return near + (side - near) * dz + (far - side) * dx


# A spot on the ground here.
func on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, ground(at), at.z)


# The height something stands at here: on the ground, or down in a trench.
func floor_y(at: Vector3) -> float:
	return ground(at) + dip(at) + deck(at) + climb(at)


# Whether this is inside the case over the table.
static func under_glass(at: Vector3) -> bool:
	return at.y < GLASS_H and absf(at.x) < TABLE_HX and absf(at.z) < TABLE_HZ


# Where the operator of a forge stands, in front of the terminal of machine_view.gd.
static func post(slot: int) -> Vector3:
	return Vector3((BASE_X - 6.3) * (1.0 if slot == 0 else -1.0), 0.0, 5.2 - MACHINE_Z)


# Where a unit on the belt of this side is, with this many seconds left until it stands on the ground.
# The way to the enemy's side.
static func front(slot: int) -> Quaternion:
	return Quaternion(Vector3.UP, PI * 0.5 if slot == 0 else -PI * 0.5)


func belt_spot(slot: int, left: float) -> Vector3:
	var x := BASE_X if slot == 0 else -BASE_X
	if left > BELT_FALL:
		return Vector3(x, BELT_TOP, -BELT_END + (left - BELT_FALL) * BELT_SPEED)
	var fell := 1.0 - maxf(left, 0.0) / BELT_FALL
	var land := floor_y(Vector3(x, 0.0, -BELT_END - BELT_REACH))
	return Vector3(x, lerpf(BELT_TOP, land, fell * fell), -BELT_END - BELT_REACH * fell)


# At a belt or where units drop from it. Nothing is built there.
static func at_belt(at: Vector3, room: float) -> bool:
	return absf(absf(at.x) - BASE_X) < 3.0 + room and at.z < 0.0 and at.z > -BELT_END - BELT_REACH - 3.0 - room


# The middle of what a machine takes up, and half its size. The belt counts as a part of the forge.
func machine_middle(machine: Machine) -> Vector3:
	return machine.position - Vector3(0.0, 0.0, (BELT_END - MACHINE_Z - MACHINE_HALF) * 0.5 if machine.kind == 0 else 0.0)


func machine_half(machine: Machine) -> Vector3:
	return Vector3(MACHINE_HALF, 0.0, MACHINE_HALF + ((BELT_END - MACHINE_Z - MACHINE_HALF) * 0.5 if machine.kind == 0 else 0.0))


# Where a soldier standing here plants its charge at this, and the middle of it: [spot, middle].
func plant_spot(target: Node3D, from: Vector3) -> Array[Vector3]:
	var middle := machine_middle(target as Machine) if target is Machine else target.position
	var half := PLINTH if target is Heart else machine_half(target as Machine) if target is Machine else Vector3(1.0, 0.0, 1.5)
	half += Vector3(1.5, 0.0, 1.5)
	return [Vector3(clampf(from.x, middle.x - half.x, middle.x + half.x), 0.0, clampf(from.z, middle.z - half.z, middle.z + half.z)), middle]


# How far the base's plates and curbs lift what goes over them. There is no curb before the dome and at the ends.
func deck(at: Vector3) -> float:
	var x := absf(absf(at.x) - BASE_X)
	var z := absf(at.z)
	# How far outside the plates, negative inside.
	var out := maxf(maxf(x - PAD.x, z - PAD.z), (x + z - PAD_CUT) * 0.707)
	if out > 1.4:
		return 0.0
	var plate := DECK_Y if out <= 0.0 else 0.0
	if z < 7.0 or x < 6.0:
		return plate
	return maxf(plate, CURB_Y * minf(1.0, minf((1.4 - out) / 0.8, (out + 0.25) / 0.2)))


# How far along a line it first goes into the ground, 0 to 1, or 2 when it never does.
func ground_hit(from: Vector3, to: Vector3) -> float:
	var steps := maxi(1, ceili(from.distance_to(to)))
	for i in range(1, steps + 1):
		var part := float(i) / float(steps)
		var at := from.lerp(to, part)
		if at.y > HILL_TOP or at.y >= ground(at) or at.y >= floor_y(at):
			continue
		var over := float(i - 1) / float(steps)
		for turn in 5:
			var half := (over + part) * 0.5
			at = from.lerp(to, half)
			if at.y < floor_y(at):
				part = half
			else:
				over = half
		return part
	return 2.0


# True when a hill stands between the two points. The last bit at each end does not count, because units stand on the ground there.
func behind_hill(from: Vector3, to: Vector3, last: float) -> bool:
	if ground_seed == 0:
		return false
	var span := slab(Vector2(0.0, 1.0), from.y, to.y - from.y, HILL_TOP)
	var long := Vector2(to.x - from.x, to.z - from.z).length()
	if span.x > span.y or long < 0.1:
		return false
	var first := maxf(span.x, 1.5 / long)
	var end := minf(span.y, 1.0 - last / long)
	if first >= end:
		return false
	var steps := clampi(ceili(long * (end - first) / 3.0), 1, 40)
	for i in steps:
		var at := from.lerp(to, lerpf(first, end, (float(i) + 0.5) / float(steps)))
		if at.y < ground(at):
			return true
	return false


# How far under the ground the floor lies here: 0, or less inside a trench.
func dip(at: Vector3) -> float:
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


# How far apart two spots are on the map, whatever their heights.
static func apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# How far along this way it comes as near as reach to a spot, 0 to 1, or 2 when it never does.
static func passes(from: Vector3, to: Vector3, spot: Vector3, reach: float) -> float:
	var way := to - from
	var part := clampf((spot - from).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
	return part if from.lerp(to, part).distance_to(spot) <= reach else 2.0


# How the ground tips something half this wide and long that stands here and faces this way. WarView.tip() draws the same.
func lean(at: Vector3, turn: Quaternion, half: Vector2) -> Quaternion:
	var ahead := turn * Vector3(0.0, 0.0, half.y)
	var aside := turn * Vector3(half.x, 0.0, 0.0)
	var along := ahead * 2.0 + Vector3.UP * (ground(at + ahead) + climb(at + ahead) - ground(at - ahead) - climb(at - ahead))
	var across := aside * 2.0 + Vector3.UP * (ground(at + aside) + climb(at + aside) - ground(at - aside) - climb(at - aside))
	var up := along.cross(across).normalized()
	var axis := Vector3.UP.cross(up)
	return turn if axis.length() < 0.001 else Quaternion(axis.normalized(), Vector3.UP.angle_to(up)) * turn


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
	return DEPOSIT_NEAR + int(pow(Vector2(at.x - base.x, at.z).length(), 3.0) / DEPOSIT_RISE)


# True when nothing solid and no thick cloud or fog stands between the two points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	return blocker(from, to) == ""


# What stops the line, or "" when it is clear. Building walls, hearts, trees and hills always count. So does the edge of a trench, for what stands in it. Cloud and fog count once they are thick enough.
func blocker(from: Vector3, to: Vector3) -> String:
	var solid := wall(from, to)
	if solid != "":
		return solid
	for air: Air in Simulated.find_all(Air):
		if air.depth(from, to) >= Air.HIDES:
			return "cloud"
	return ""


# The same without the air.
func wall(from: Vector3, to: Vector3) -> String:
	for building: Building in Simulated.find_all(Building):
		if building.blocks_line(from, to, self):
			return "building"
	for heart: Heart in Simulated.find_all(Heart):
		if hits_box(from, to, heart.position + Vector3(0.0, HEART_HALF.y, 0.0), HEART_HALF):
			return "heart"
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if hits_box(from, to, tree.position + Vector3(0.0, TREE_HALF.y, 0.0), TREE_HALF):
			return "tree"
	var low := ground(to)
	if to.y < low and from.y > low:
		# The line has to go down through the opening. From high up it does, from far off along the ground it does not.
		var edge := from.lerp(to, (from.y - low) / (from.y - to.y))
		if dip(edge) >= 0.0:
			return "trench"
	if behind_hill(from, to, 5.0 if to.y < low else 1.0):
		return "hill"
	return ""


func hits_box(from: Vector3, to: Vector3, center: Vector3, half: Vector3) -> bool:
	var dir := to - from
	# Most things are nowhere near the line.
	if absf(from.x + to.x - 2.0 * center.x) > absf(dir.x) + 2.0 * half.x or absf(from.z + to.z - 2.0 * center.z) > absf(dir.z) + 2.0 * half.z:
		return false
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
