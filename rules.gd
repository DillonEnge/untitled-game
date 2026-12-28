class_name Rules
extends SimulatedIdentity

# Working defaults for values PLAN.md left open. Change here.
# A soldier is 1.2 tall. The table is 450 soldiers long.
# The table, glass, river and base pads are also sized in assets/sculta and main.tscn.
const TABLE_HX := 270.0
const TABLE_HZ := 144.0
const GLASS_H := 14.0
# The river runs from edge to edge, so nothing walks around it.
const RIVER_HX := 4.0
const BASE_X := 234.0
# Each player's head and table camera share one seat outside the glass.
const CAM_H := 201.0
const CAM_OUT := 225.0
const CAM_FOV := 50.0
const SOLDIER_FOV := 70.0
const EYE_H := 1.15
# How near the pointer or crosshair a soldier must be to possess it.
const PICK_RANGE := 6.0
const HOP_ANGLE := 0.12
# Half the giant head's width. A hop aimed at your own head returns you to the table.
const HEAD_HALF := 12.0
const RESPAWN := 5.0
# How long the camera takes to fly from the table, or another body, into a soldier.
const POSSESS_SEC := 0.8
const START_SOLDIERS := 2
const DEPOSIT_COUNT := 8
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
const DOME_RANGE := 16.0
const DOME_AMMO := 8
# Clear is long enough to plan. Rain and fog are the times a hop is worth the risk of a hard way out.
const CLEAR_SEC := 45.0
const RAIN_SEC := 30.0
const FOG_SEC := 15.0
# In fog a soldier sees this far. Past it, the other soldier is hidden.
const FOG_SIGHT := 16.0
const RAIN_CLOUDS := 8
const FOG_CLOUDS := 6
const RAIN_SLOW := 0.8
const SOLDIER_SPEED := 7.0
# Forge humvee. One seat. Driving spends no fuel. Speed is twice a walking soldier.
const HUMVEE_METAL := 3
const HUMVEE_SPEED := 14.0
const HUMVEE_BOARD := 3.0
# One shell or 12 shots. The driver steps out alive.
const HUMVEE_HP := 12
const SOLDIER_HP := 3
# Unordered soldiers shoot only this far, slower than a possessed gun, after a short pause.
const HOLD_SIGHT := 16.0
const AI_RANGE := 18.0
const AI_RELOAD := 1.2
const AI_WIND := 0.45
const MINE_RANGE := 2.5
const BASE_RANGE := 8.0
const GUN_DAMAGE := 1
const GUN_RELOAD := 0.4
# Under a quarter of the table: a fight has to close in before it starts.
const GUN_RANGE := 40.0
# Metal a bridge takes, carried to it one load at a time, and the hits that bring it down.
const BRIDGE_COST := 4
const BRIDGE_HP := 20
const BRIDGE_HZ := 2.0
# Trenches cannot be destroyed, so none may stand this close to a bridge and wall off its exit.
const EXIT_HX := 16.0
const EXIT_HZ := 6.0
# Surface pipe from the river bank to the base. Workers carry the metal. A finished pipe adds oil on this beat.
const PIPE_COST := 4
const PIPE_HP := 12
const PIPE_HZ := 0.4
const PIPE_FLOW := 4.0
# Mortar: planned on the own bank, built by workers, fired by a nearby assigned soldier.
# A reticle on enemy territory sets the aim. The shell lands inside that radius. A dome with ammo can still shoot it down.
const TRENCH_COST := 4
const MORTAR_COST := 4
const MORTAR_HP := 16
const MORTAR_CREW := 3.5
const MORTAR_SCATTER := 10.0
const MORTAR_RELOAD := 8.0
# One shell spends this much metal from the bank.
const SHELL_METAL := 1
const SHELL_SPEED := 28.0
const SHELL_ARC := 10.0
const SHELL_RADIUS := 6.0
const SHELL_SOLDIER := 2
const SHELL_HEAVY := 12

enum Weather { CLEAR, RAIN, FOG }

var weather: Weather = Weather.CLEAR
var weather_left := 45.0
var setup_done := false


# The only place the weather changes.
func change_weather(next: Weather) -> void:
	weather = next
	weather_left = seconds(next)


# A walk across the oil goes to a built bridge first. With no bridge, it stops on this bank.
func cross_goal(from: Vector3, to: Vector3) -> Vector3:
	if (from.x >= 0.0) == (to.x >= 0.0):
		return to
	var best: Bridge = null
	var best_d := 1000.0
	for bridge: Bridge in Simulated.find_all(Bridge):
		if not bridge.built():
			continue
		var d := absf(bridge.position.z - from.z)
		if d < best_d:
			best_d = d
			best = bridge
	if best == null:
		var edge := RIVER_HX + 0.6
		return Vector3(edge if from.x >= 0.0 else -edge, 0.0, from.z)
	if absf(from.x) > RIVER_HX + 1.0 or absf(from.z - best.position.z) > BRIDGE_HZ:
		return Vector3(best.position.x, 0.0, best.position.z)
	return to


# Where a walk heads next: over a bridge when the oil is in the way, then around solid cover.
func way(from: Vector3, to: Vector3, pad: float) -> Vector3:
	return detour(from, cross_goal(from, to), pad)


# Straight walks stick on trenches, trees, buildings, and mortars. Head for a corner of the nearest one in the way.
# pad is half the walker's width plus a little room. Cover that holds the goal is walked up to, not around.
func detour(from: Vector3, to: Vector3, pad: float) -> Vector3:
	var center := Vector3.ZERO
	var half := Vector3.ZERO
	var near := 1000.0
	for trench: Trench in Simulated.find_all(Trench):
		var size := Vector3(5.0 + pad, 1.0, 1.0 + pad)
		if trench.built() and from.distance_to(trench.position) < near and in_way(from, to, trench.position, size):
			near = from.distance_to(trench.position)
			center = trench.position
			half = size
	for tree: BoardTree in Simulated.find_all(BoardTree):
		var size := Vector3(1.6 + pad, 1.0, 1.6 + pad)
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
	for mortar: Mortar in Simulated.find_all(Mortar):
		var size := Vector3(1.1 + pad, 1.0, 1.1 + pad)
		if mortar.built() and from.distance_to(mortar.position) < near and in_way(from, to, mortar.position, size):
			near = from.distance_to(mortar.position)
			center = mortar.position
			half = size
	if near >= 1000.0:
		return to
	var best := to
	var best_d := 100000.0
	for i in range(4):
		var corner := Vector3(center.x + (half.x + 0.8) * (1.0 if i < 2 else -1.0), 0.0, center.z + (half.z + 0.8) * (1.0 if i % 2 == 0 else -1.0))
		if absf(corner.x) < RIVER_HX + 0.5 or absf(corner.x) > TABLE_HX - 0.5 or absf(corner.z) > TABLE_HZ - 0.5:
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


# Rain slows everything that moves on the table.
func pace(speed: float) -> float:
	return speed * RAIN_SLOW if weather == Weather.RAIN else speed


# The casing walls: nothing leaves the table.
func on_table(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -TABLE_HX + 0.3, TABLE_HX - 0.3), at.y, clampf(at.z, -TABLE_HZ + 0.3, TABLE_HZ - 0.3))


# Only a finished bridge crosses the oil.
func over_oil(at: Vector3, slack: float) -> bool:
	if absf(at.x) >= RIVER_HX + 0.3:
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
		return Vector3(RIVER_HX + 0.3 if at.x >= 0.0 else -RIVER_HX - 0.3, at.y, at.z)
	var spot := at
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= BRIDGE_HZ + 0.5:
			spot.z = clampf(at.z, bridge.position.z - BRIDGE_HZ, bridge.position.z + BRIDGE_HZ)
	return spot


# Stops the part of a move that would end over the oil. Runs before move_and_slide(), whose move lands after this step.
func dry_velocity(at: Vector3, speed: Vector3, delta: float) -> Vector3:
	if not over_oil(at + speed * delta, 0.0):
		return speed
	if absf(at.x) < RIVER_HX + 0.3:
		return Vector3(speed.x, speed.y, 0.0)
	return Vector3(0.0, speed.y, speed.z)


# Metal in a deposit. Farther from the nearer base holds more.
func deposit_metal(at: Vector3) -> int:
	var base := Vector3(BASE_X if at.x >= 0.0 else -BASE_X, 0.0, 0.0)
	return DEPOSIT_NEAR + int(at.distance_to(base) * DEPOSIT_STEP)


func seconds(which: Weather) -> float:
	match which:
		Weather.RAIN:
			return RAIN_SEC
		Weather.FOG:
			return FOG_SEC
		_:
			return CLEAR_SEC


# True when nothing solid and no cloud stands between the two points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	return blocker(from, to) == ""


# What stops the line, or "" when it is clear. Building walls, trees, and trenches always count. Clouds count in rain and fog.
func blocker(from: Vector3, to: Vector3) -> String:
	for building: Building in Simulated.find_all(Building):
		if building.blocks_line(from, to, self):
			return "building"
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if hits_box(from, to, tree.position + Vector3(0.0, 2.3, 0.0), Vector3(1.6, 2.3, 1.6)):
			return "tree"
	for trench: Trench in Simulated.find_all(Trench):
		if trench.built() and hits_box(from, to, trench.position + Vector3(0.0, 0.75, 0.0), Vector3(5.0, 0.75, 1.0)):
			return "trench"
	if weather == Weather.CLEAR:
		return ""
	var fog := weather == Weather.FOG
	for cloud: Cloud in Simulated.find_all(Cloud):
		if cloud.low != fog:
			continue
		# Fog hides the table. A soldier inside it still sees a short way.
		if fog and from.y <= cloud.position.y + cloud.half.y:
			continue
		if hits_box(from, to, cloud.position, cloud.half):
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
