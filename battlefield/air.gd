class_name Air
extends SimulatedIdentity

# The water cycle under the glass. It decides who is hidden and what is slowed. See WEATHER_PLAN.md.
# Each match has its own wind and its own clouds. Neither side is favored: the ponds, the lamp's heat and the odds of the
# wind are the same for both, and only chance decides who stands under a cloud.
const COLS := 30
const ROWS := 16
const CELL := 18.0
const STEP := 0.2
const DAY := 360.0
const LIGHT := 240.0
const NOON := 120.0
const LAMP_R := 360.0
# All the water: ponds, wet ground, vapor, cloud and fog. More water makes a stormier table.
const WATER := 360.0
const POND_FULL := 240.0
const POND_COUNT := 6
# How far out toward its edge the water of a pond stands when it is all but dry, and how far it could ever rise. With POND_HALF
# of water it stands midway. Most days a pond holds about that, so a little rain shows and it never sticks at either end.
const POND_LOW := 0.4
const POND_HIGH := 1.02
const POND_HALF := 12.0
# How deep the bowl of a pond is.
const POND_DEEP := 1.2
# How long it is from one spell of clouds to the next, in seconds. Between them the sky clears.
const SPELL := 160.0
# The part of the fog that turns to dew each second.
const DEW := 0.03
const RAIN_START := 0.95
const RAIN_STOP := 0.4
# The part of a raining cloud that falls each second.
const RAIN_FALL := 0.35
# The part of the way to its full strength that rain gains or loses in one step.
const RAIN_EASE := 0.12
# How long rain takes to reach the ground, in seconds. The wind carries it that long.
const RAIN_LAG := 1.1
# Rain this strong slows.
const RAIN_FELT := 0.3
# Charge builds only where a cloud is this thick and its rain this strong. Everywhere else it leaks away.
const STORM_CLOUD := 1.0
const STORM_POUR := 0.6
const CHARGE := 0.2
const LEAK := 0.4
# Rain this strong can bring a bolt down to the ground. Weaker rain keeps it in the cloud.
const STORM_GROUND := 0.72
# The shortest time between two bolts, in seconds. It also keeps the screen from strobing.
const BOLT_GAP := 1.6
# How far a bolt drains the charge round it, in cells.
const DRAIN := 3.0
# How fast thick cloud pulls more cloud in, at most.
const PULL := 3.0
# The strongest wind, in meters a second.
const WIND := 14.0
# How much cloud evens out between neighbor cells in one step.
const CLOUD_BLUR := 0.04
# How much of the slope inside a cell a moving cloud keeps. 0 smears it on the way, and 1 breaks it into crumbs.
const CRISP := 0.5
# How far a rocket that goes off in the clouds reaches.
const BURST := 55.0
# How much sight one meter takes away, for each unit of cloud or fog. A line that loses HIDES sees nothing.
# air.gdshader has the same numbers and heights, so what is drawn as solid is what blocks.
const CLOUD_THICK := 0.48
const FOG_THICK := 0.2
# Where clouds begin. They reach up to 20 m above it, to the lid.
const CLOUD_LOW := 38.0
const HIDES := 2.0

# Seconds since the first sunrise. It never wraps: a view blends it between ticks, and a wrap would flash through noon.
var hour := NOON
var wait := 0.0
# This match's chance. The wind and the first clouds follow from it, so every machine has the same ones.
var luck := 0.0
# The water in each pond: those of pond_spots(), each on the +X half and then on the other.
var store: PackedFloat32Array = []
# The pond that the rain on each cell runs to: the nearest.
var basin: PackedInt32Array = []
var warm: PackedFloat32Array = []
var wet: PackedFloat32Array = []
var vapor: PackedFloat32Array = []
var cloud: PackedFloat32Array = []
var fog: PackedFloat32Array = []
var raining: PackedInt32Array = []
# How hard it rains out of each cell, 0 to 1. And the charge there: at 1 it strikes.
var pour: PackedFloat32Array = []
var charge: PackedFloat32Array = []
# Bolts so far, where the last one struck, and whether it reached the ground.
var bolts := 0
# In whole tenths of a meter: a view blends vectors between ticks, and would show the bolt halfway from the last one.
var bolt_spot := Vector2i.ZERO
var bolt_down := false
var calm := 0.0
# Each cell's part of the evaporation. The parts add up to 1.
var share: PackedFloat32Array = []


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(delta: float) -> void:
	if warm.is_empty():
		fill_air()
	hour += delta
	wait += delta
	if wait >= STEP:
		wait -= STEP
		react()
		blow()
		discharge()


# Cells run along +X, then along Z.
func cell_at(at: Vector3) -> int:
	var col := clampi(int((at.x + Rules.TABLE_HX) / CELL), 0, COLS - 1)
	var row := clampi(int((at.z + Rules.TABLE_HZ) / CELL), 0, ROWS - 1)
	return row * COLS + col


func rains(at: Vector3) -> bool:
	return downpour(at) > RAIN_FELT


# How hard it rains on the ground here, 0 to 1. The wind brought it from a little way off.
func downpour(at: Vector3) -> float:
	if pour.is_empty():
		return 0.0
	var push := wind(at) * RAIN_LAG
	return amount(pour, at - Vector3(push.x, 0.0, push.y))


func in_pond(at: Vector3) -> bool:
	return pond_at(at) < brim(pond_near(at))


# How far under the ground a unit goes here: down the bank of a pond, and no farther than the top of its water.
func sink(at: Vector3) -> float:
	var out := maxf(pond_at(at), brim(pond_near(at)))
	return 0.0 if out >= 1.0 else POND_DEEP * (1.0 - out * out)


# How far out toward its edge the water of a pond stands now. Rain raises it, and the lamp dries it.
func brim(pond: int) -> float:
	var water := POND_FULL / float(POND_COUNT) if store.is_empty() else store[pond]
	return minf(0.98, lerpf(POND_LOW, POND_HIGH, water / (water + POND_HALF)))


# Which pond is nearest, as store counts them.
static func pond_near(at: Vector3) -> int:
	var best := 0
	var least := 1000000.0
	var spots := pond_spots()
	for i in spots.size():
		var x := absf(at.x) - spots[i].x
		var z := at.z - spots[i].z
		if x * x + z * z < least:
			least = x * x + z * z
			best = i * 2 + (0 if at.x >= 0.0 else 1)
	return best


# How far out of the nearest pond's middle a spot is: 0 in the middle, 1 on its edge, and 9 away from all of them.
static func pond_at(at: Vector3) -> float:
	for spot in pond_spots():
		var x := absf(at.x) - spot.x
		var z := at.z - spot.z
		var far := sqrt(x * x + z * z)
		if far < spot.y:
			return far / (spot.y * shore(atan2(z, x), spot))
	return 9.0


# No pond is round. This is the part of the full radius its edge has in one direction, never above 1. ponds.gdshaderinc has the same.
static func shore(turn: float, spot: Vector3) -> float:
	var salt := spot.x * 0.13 + spot.z * 0.07
	return 0.78 + 0.12 * sin(turn * 2.0 + salt) + 0.07 * sin(turn * 3.0 + salt * 1.7) + 0.03 * sin(turn * 5.0 + salt * 2.3)


func start_hour(at: float) -> void:
	hour = at


func set_near(at: Vector3, reach: float, new_cloud: float, new_fog: float) -> void:
	for i in cloud.size():
		var x := (float(i % COLS) + 0.5) * CELL - Rules.TABLE_HX - at.x
		var z := (float(i / COLS) + 0.5) * CELL - Rules.TABLE_HZ - at.z
		if x * x + z * z <= reach * reach:
			cloud[i] = new_cloud
			fog[i] = new_fog
			# Warm ground would burn the fog straight off.
			if new_fog > 0.0:
				warm[i] = 0.3
			raining[i] = 0
			if new_cloud < RAIN_STOP:
				pour[i] = 0.0
				charge[i] = 0.0


# The amount at a place, blended from the four nearest cells.
func amount(from: PackedFloat32Array, at: Vector3) -> float:
	var x := clampf((at.x + Rules.TABLE_HX) / CELL - 0.5, 0.0, float(COLS - 1))
	var z := clampf((at.z + Rules.TABLE_HZ) / CELL - 0.5, 0.0, float(ROWS - 1))
	var col := mini(int(x), COLS - 2)
	var row := mini(int(z), ROWS - 2)
	var i := row * COLS + col
	var near := lerpf(from[i], from[i + 1], x - float(col))
	var far := lerpf(from[i + COLS], from[i + COLS + 1], x - float(col))
	return lerpf(near, far, z - float(row))


# How much sight a meter of air takes away here. Fog lies on the ground, and thicker cloud stands taller.
func thickness(at: Vector3) -> float:
	var out := 0.0
	if at.y < 16.0:
		out = FOG_THICK * amount(fog, at) * (1.0 - smoothstep(8.0, 16.0, at.y))
	elif at.y > CLOUD_LOW:
		var here := maxf(0.0, amount(cloud, at) - 0.15)
		var top := CLOUD_LOW + 6.0 + 10.0 * minf(1.0, here)
		out = CLOUD_THICK * here * smoothstep(CLOUD_LOW, CLOUD_LOW + 3.0, at.y) * (1.0 - smoothstep(top, top + 4.0, at.y))
	return out


# The sight lost between two points. It stops counting once nothing can be seen.
func depth(from: Vector3, to: Vector3) -> float:
	if warm.is_empty():
		return 0.0
	# Only the part under the lid counts.
	var first := 0.0
	var last := 1.0
	if from.y > Rules.GLASS_H and to.y > Rules.GLASS_H:
		return 0.0
	if from.y > Rules.GLASS_H:
		first = (from.y - Rules.GLASS_H) / (from.y - to.y)
	elif to.y > Rules.GLASS_H:
		last = (Rules.GLASS_H - from.y) / (to.y - from.y)
	var length := from.distance_to(to) * (last - first)
	var steps := clampi(ceili(length / 3.0), 1, 60)
	var lost := 0.0
	for i in steps:
		lost += thickness(from.lerp(to, lerpf(first, last, (float(i) + 0.5) / float(steps)))) * length / float(steps)
		if lost >= HIDES:
			break
	return lost


# About how much sight a player at the table loses over a cell, for the small map. It is depth() worked out
# for a line that climbs at 45 degrees and stays over the cell.
func cover(i: int) -> float:
	var here := maxf(0.0, cloud[i] - 0.15)
	return 1.4 * (FOG_THICK * 12.0 * fog[i] + CLOUD_THICK * here * (6.5 + 10.0 * minf(1.0, here)))


# The lamp circles from slot 0's side over the river to slot 1's. Below the table it gives no light.
func lamp() -> Vector3:
	var today := fmod(hour, DAY)
	var turn := PI * today / LIGHT if today < LIGHT else PI * (1.0 + (today - LIGHT) / (DAY - LIGHT))
	return Vector3(cos(turn) * LAMP_R, sin(turn) * LAMP_R, 0.0)


# The one of the two lamps that is up. The moon sits across from the heat lamp, and rises as that one sets.
func shine() -> Vector3:
	return lamp() if lamp().y > 0.0 else -lamp()


# Each pond on the +X half, with its full radius in y. They sit clear of buildings, cover, bases and deposits.
static func pond_spots() -> Array[Vector3]:
	return [Vector3(77.0, 20.0, 35.0), Vector3(77.0, 20.0, -35.0), Vector3(217.0, 25.0, 0.0)]


# The ponds hold whatever water is nowhere else, so rounding never makes or loses any.
func ponds() -> float:
	var left := WATER
	for i in COLS * ROWS:
		left -= wet[i] + vapor[i] + cloud[i] + fog[i]
	return maxf(left, 0.0)


func fill_air() -> void:
	var size := COLS * ROWS
	warm.resize(size)
	wet.resize(size)
	vapor.resize(size)
	cloud.resize(size)
	fog.resize(size)
	raining.resize(size)
	pour.resize(size)
	charge.resize(size)
	share.resize(size)
	basin.resize(size)
	store.resize(POND_COUNT)
	warm.fill(0.6)
	luck = randf() * 1000.0
	var spots := pond_spots()
	var total := 0.0
	for i in size:
		var x := (float(i % COLS) + 0.5) * CELL - Rules.TABLE_HX
		var z := (float(i / COLS) + 0.5) * CELL - Rules.TABLE_HZ
		# Damp here and dry there, in patches, or the first clouds would be the same on both sides.
		vapor[i] = 0.25 + 0.12 * sin(x * 0.021 + luck) * sin(z * 0.034 + luck * 1.7) + 0.1 * sin(x * 0.047 - z * 0.029 + luck * 2.3)
		basin[i] = pond_near(Vector3(x, 0.0, z))
		for spot in spots:
			var dx := absf(x) - spot.x
			var dz := z - spot.z
			# Ponds do not steam alike.
			var steams := 1.0 + 0.7 * sin(luck * (3.1 + spot.x * 0.01) + spot.z + (2.0 if x > 0.0 else 0.0))
			share[i] += steams * exp(-(dx * dx + dz * dz) / (2.0 * spot.y * spot.y))
		total += share[i]
	for i in size:
		share[i] /= total
	store.fill(ponds() / float(POND_COUNT))


# What happens inside each cell: heat, evaporation, cloud, fog and rain. Water only changes place.
func react() -> void:
	var at := lamp()
	var full := POND_FULL / float(POND_COUNT)
	# A match starts at the beginning of a clear spell, so both players see their bases for the first 80 seconds.
	var brewing := smoothstep(-0.1, 0.7, sin(TAU * (hour - NOON) / SPELL - 3.4))
	var gain: PackedFloat32Array = []
	gain.resize(POND_COUNT)
	for i in COLS * ROWS:
		var sun := 0.0
		if at.y > 0.0:
			var x := (float(i % COLS) + 0.5) * CELL - Rules.TABLE_HX
			var z := (float(i / COLS) + 0.5) * CELL - Rules.TABLE_HZ
			var flat := z * z + at.y * at.y
			# The lamp crosses from one bank to the other. Both get the mean of its two mirrored places, so
			# neither base is warmed first.
			var near := (x - at.x) * (x - at.x) + flat
			var far := (x + at.x) * (x + at.x) + flat
			sun = at.y * LAMP_R * 0.5 * (1.0 / near + 1.0 / far)
		var heat := warm[i]
		heat += STEP * (0.06 * sun * exp(-1.1 * cloud[i] - 0.5 * fog[i]) - 0.04 * (heat - 0.12))
		warm[i] = heat
		var damp := wet[i]
		var steam := vapor[i]
		var high := cloud[i]
		var low := fog[i]
		var home := basin[i]
		var pond := store[home]
		# Nothing dries in the rain.
		var lifted := minf(0.9 * STEP * minf(1.0, pond / full) * 12.0 * heat, pond) * share[i] * (1.0 - pour[i])
		steam += lifted
		gain[home] -= lifted
		var dry := minf(damp, 0.048 * STEP * heat)
		damp -= dry
		steam += dry
		# Warm air lifts vapor into cloud. Cool ground turns it to fog, and warm ground burns fog off.
		# Both happen in patches that wander, so no two mornings look alike.
		var up := steam * 0.3 * patch(i, 0.0) * STEP * clampf(heat - 0.42, 0.0, 1.0) * brewing
		steam -= up
		high += up
		var down := steam * 0.45 * patch(i, 40.0) * STEP * clampf(0.46 - heat, 0.0, 1.0)
		steam -= down
		low += down
		var burn := low * minf(1.0, 2.2 * STEP * clampf(heat - 0.34, 0.0, 1.0))
		low -= burn
		steam += burn
		# Fog settles as dew, or a long night would fill the whole table.
		var dew := low * DEW * STEP
		low -= dew
		damp += dew
		if high > RAIN_START:
			raining[i] = 1
		elif high <= RAIN_STOP:
			raining[i] = 0
		# Rain swells and tails off. It is as strong as its cloud is thick.
		var strength := pour[i]
		strength += ((smoothstep(0.3, 1.4, high) if raining[i] == 1 else 0.0) - strength) * RAIN_EASE
		pour[i] = strength
		if high > STORM_CLOUD and strength > STORM_POUR:
			charge[i] += CHARGE * STEP * strength * high
		else:
			charge[i] -= charge[i] * LEAK * STEP
		if strength > 0.01:
			# Most of the rain runs to the nearest pond.
			var drop := high * RAIN_FALL * STEP * strength
			high -= drop
			damp += drop * 0.45
			gain[home] += drop * 0.55
		var seep := damp * 0.02 * STEP
		damp -= seep
		gain[home] += seep
		wet[i] = damp
		vapor[i] = steam
		cloud[i] = high
		fog[i] = low
	var held := 0.0
	for i in POND_COUNT:
		store[i] = maxf(0.0, store[i] + gain[i])
		held += store[i]
	# What rounding made or lost is made up here.
	var off := (ponds() - held) / float(POND_COUNT)
	for i in POND_COUNT:
		store[i] = maxf(0.0, store[i] + off)


# Boils this much of a pond away. The steam is hot, so it rises straight up and is cloud at once.
func boil(pond: int, much: float) -> void:
	if store.is_empty():
		return
	var spot := pond_spots()[pond / 2]
	var at := Vector3(spot.x if pond % 2 == 0 else -spot.x, 0.0, spot.z)
	var lifted := minf(much, store[pond])
	store[pond] -= lifted
	cloud[cell_at(at)] += lifted


# A blast up in the clouds. Its heat turns part of them back to vapor, and it shakes the rain out of the rest.
func burst(at: Vector3) -> void:
	for i in cloud.size():
		var x := (float(i % COLS) + 0.5) * CELL - Rules.TABLE_HX - at.x
		var z := (float(i / COLS) + 0.5) * CELL - Rules.TABLE_HZ - at.z
		var near := 1.0 - smoothstep(BURST * 0.5, BURST, sqrt(x * x + z * z))
		if near > 0.0:
			var gone := cloud[i] * 0.6 * near
			cloud[i] -= gone
			vapor[i] += gone
			raining[i] = 1
			pour[i] = maxf(pour[i], near)


func bolt_at() -> Vector3:
	return Vector3(float(bolt_spot.x) * 0.1, 0.0, float(bolt_spot.y) * 0.1)


# The heart of a storm strikes once enough charge is there. No heavy rain, no charge, no bolt.
func discharge() -> void:
	calm += STEP
	if calm < BOLT_GAP:
		return
	var best := -1
	var most := 1.0
	for i in COLS * ROWS:
		# The charge can drift out from under its storm. It has to be back in heavy rain to strike.
		if charge[i] >= most and pour[i] > STORM_POUR and cloud[i] > STORM_CLOUD * 0.8:
			most = charge[i]
			best = i
	if best < 0:
		return
	calm = 0.0
	bolts += 1
	bolt_down = pour[best] > STORM_GROUND and randf() < 0.6
	var col := float(best % COLS)
	var row := float(best / COLS)
	bolt_spot = Vector2i(int(((col + randf_range(0.2, 0.8)) * CELL - Rules.TABLE_HX) * 10.0), int(((row + randf_range(0.2, 0.8)) * CELL - Rules.TABLE_HZ) * 10.0))
	for i in COLS * ROWS:
		var x := float(i % COLS) - col
		var z := float(i / COLS) - row
		if x * x + z * z <= DRAIN * DRAIN:
			charge[i] *= 0.15


# How hard each swirl of the wind turns now, -1 to 1. Their beats never line up, so the wind never repeats.
# They are slow, minutes long: whoever makes a cloud can count on where the wind takes it.
func swirl(kind: int) -> float:
	var beat := 0.0122
	if kind == 1:
		beat = 0.0166
	elif kind == 2:
		beat = 0.0094
	elif kind == 3:
		beat = 0.0214
	return sin(hour * beat + luck * (1.0 + 0.61 * float(kind)))


# The wind blows along the lines where this is level, faster where they are close. It is 0 at the glass, so no wind
# blows into a wall and cloud does not pile up there. x and z run from 0 to 1 over the table.
# It is one swirl over the whole table, two side by side each way, and four. Its slope is at most 6 PI.
static func stream(x: float, z: float, a: float, b: float, c: float, d: float) -> float:
	return sin(PI * x) * (a * sin(PI * z) + c * sin(TAU * z)) + sin(TAU * x) * (b * sin(PI * z) + d * sin(TAU * z))


# Meters a second at a place, with the wind along Z in y.
func wind(at: Vector3) -> Vector2:
	return gust(at, swirl(0), swirl(1), swirl(2), swirl(3))


# The same for swirls that turn this hard.
static func gust(at: Vector3, a: float, b: float, c: float, d: float) -> Vector2:
	var x := clampf(at.x / (2.0 * Rules.TABLE_HX) + 0.5, 0.0, 1.0)
	var z := clampf(at.z / (2.0 * Rules.TABLE_HZ) + 0.5, 0.0, 1.0)
	var here := stream(x, z, a, b, c, d)
	var force := WIND / 6.0 * Rules.TABLE_HZ / PI
	return Vector2(stream(x, z + 0.01, a, b, c, d) - here, 0.0) * force * 100.0 / Rules.TABLE_HZ + Vector2(0.0, here - stream(x + 0.01, z, a, b, c, d)) * force * 100.0 / Rules.TABLE_HX


# How readily air turns to cloud or fog in a cell now: from almost never to three times as much, 1 on average.
func patch(i: int, other: float) -> float:
	var x := float(i % COLS)
	var z := float(i / COLS)
	var t := hour * 0.03 + luck + other
	var wave := sin(x * 0.42 + 1.3 * sin(z * 0.31 + t) + luck * 2.0) + sin(z * 0.58 - x * 0.19 + 1.1 * sin(x * 0.27 - t * 1.3) + luck * 3.0 + other)
	return 0.05 + 0.95 * maxf(0.0, wave) * 1.23


# The stream at each corner of the cells. The wind through a side is the difference between its ends.
func gusts() -> PackedFloat32Array:
	var a := swirl(0)
	var b := swirl(1)
	var c := swirl(2)
	var d := swirl(3)
	var flows: PackedFloat32Array = []
	flows.resize((COLS + 1) * (ROWS + 1))
	var force := WIND / 6.0 * Rules.TABLE_HZ / PI * 2.0 / CELL
	for i in (COLS + 1) * (ROWS + 1):
		flows[i] = force * stream(float(i % (COLS + 1)) / float(COLS), float(i / (COLS + 1)) / float(ROWS), a, b, c, d)
	return flows


# What moves between cells. Wind carries cloud, vapor and a little of the fog, and thick cloud pulls more cloud in.
func blow() -> void:
	# An eighth cancels a checkerboard exactly. Any other part leaves some, and the pull would feed it.
	var mass := spread(spread(cloud, 0.125), 0.125)
	var flows := gusts()
	cloud = spread(carry(cloud, mass, flows, 1.0), CLOUD_BLUR)
	vapor = spread(carry(vapor, mass, flows, 0.5), 0.05)
	fog = spread(carry(fog, mass, flows, 0.35), 0.01)
	charge = carry(charge, mass, flows, 1.0)
	warm = spread(warm, 0.02)


# Evens out neighbors. The walls let nothing through.
func spread(from: PackedFloat32Array, part: float) -> PackedFloat32Array:
	var to := from.duplicate()
	for i in COLS * ROWS:
		if i % COLS < COLS - 1:
			var flow := (from[i] - from[i + 1]) * part
			to[i] -= flow
			to[i + 1] += flow
		if i < COLS * (ROWS - 1):
			var flow := (from[i] - from[i + COLS]) * part
			to[i] -= flow
			to[i + COLS] += flow
	return to


# What crosses a side comes from the cell behind it, sharpened by the slope there. Plain cells would smear a cloud that travels.
func carry(from: PackedFloat32Array, mass: PackedFloat32Array, flows: PackedFloat32Array, ease_by: float) -> PackedFloat32Array:
	var to := from.duplicate()
	var part := ease_by * STEP / CELL
	for i in COLS * ROWS:
		var col := i % COLS
		var row := i / COLS
		var corner := row * (COLS + 1) + col
		if col < COLS - 1:
			var speed := flows[corner + COLS + 2] - flows[corner + 1] + clampf(14.0 * (mass[i + 1] - mass[i]), -PULL, PULL)
			var back := from[i - 1] if col > 0 else from[i]
			var ahead := from[i + 2] if col < COLS - 2 else from[i + 1]
			var flow := speed * part * (edge(back, from[i], from[i + 1]) if speed > 0.0 else edge(ahead, from[i + 1], from[i]))
			to[i] -= flow
			to[i + 1] += flow
		if row < ROWS - 1:
			var speed := flows[corner + COLS + 1] - flows[corner + COLS + 2] + clampf(14.0 * (mass[i + COLS] - mass[i]), -PULL, PULL)
			var back := from[i - COLS] if row > 0 else from[i]
			var ahead := from[i + 2 * COLS] if row < ROWS - 2 else from[i + COLS]
			var flow := speed * part * (edge(back, from[i], from[i + COLS]) if speed > 0.0 else edge(ahead, from[i + COLS], from[i]))
			to[i] -= flow
			to[i + COLS] += flow
	return to


# The amount at the side of the middle cell that faces next. On a peak or in a dip it stays the cell's own.
func edge(back: float, middle: float, next: float) -> float:
	var rise := middle - back
	var on := next - middle
	if rise * on <= 0.0:
		return middle
	return middle + CRISP * rise * on / (rise + on)
