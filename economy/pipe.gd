class_name Pipe
extends SimulatedIdentity

# A plan until workers carry enough metal, then a surface run from the river to the still, round whatever is in the way.
# It stands at its pump. Damage stops the flow until a worker patches it. Zero hp takes the pipe down.
var slot := 0
var metal := 0
var hp := 12
var flow_left: float = Rules.PIPE_FLOW
# The liters in it now.
var oil := 0
# Where the first hit since it was last whole tore it open. pipe_view.gd shows it on the nearest length without a ramp.
var tear := Vector3.ZERO
# The line it follows, on the ground: the pump, each turn, and the still. Rules.pipe_route() finds it.
var line: Array[Vector3] = []
# Where units can go over it once it is finished, see Rules.pipe_ramps().
var ramps: Array[Vector3] = []
# How each of them lies on the ground, see Rules.ramp_bed().
var beds: Array[Vector3] = []
# The part of the line that is laid, from the pump on, and the ramps on it. That part is as solid as a finished pipe.
var stands: Array[Vector3] = []
var open: Array[Vector3] = []


func built() -> bool:
	return metal >= Rules.PIPE_COST


func flowing() -> bool:
	return built() and hp >= Rules.PIPE_HP


# The liters it holds when it is full.
func holds() -> int:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i - 1].distance_to(line[i])
	return roundi(long * Rules.PIPE_HOLDS)


func needs() -> bool:
	return not built() or hp < Rules.PIPE_HP


func add_metal(amount: int) -> void:
	metal = mini(Rules.PIPE_COST, metal + amount)
	raise()
	if built():
		hp = Rules.PIPE_HP
		flow_left = Rules.PIPE_FLOW


# Each load of metal lays the next lengths, as pipe_view.gd shows them.
func raise() -> void:
	stands = []
	open = []
	if metal <= 0 or line.size() < 2:
		return
	if built():
		stands.append_array(line)
		open.append_array(ramps)
		return
	var last := line.size() - 1
	var count := 0
	for leg in range(1, last - 1):
		count += lengths(leg)
	var left := count * metal / Rules.PIPE_COST
	stands.append(line[0])
	stands.append(line[1])
	for leg in range(1, last - 1):
		if left <= 0:
			break
		var laid := mini(left, lengths(leg))
		var end := line[leg].lerp(line[leg + 1], float(laid) / lengths(leg))
		for ramp in ramps:
			if open.size() < ramps.size() and ramp == ramps[open.size()] and on_leg(ramp, line[leg], end):
				open.append(ramp)
		stands.append(end)
		left -= laid


func lengths(leg: int) -> int:
	return maxi(1, roundi(line[leg].distance_to(line[leg + 1]) / Rules.PIPE_PIECE))


func on_leg(ramp: Vector3, from: Vector3, to: Vector3) -> bool:
	var way := to - from
	var off := Vector3(ramp.x, 0.0, ramp.z) - from
	var part := off.dot(way) / way.length_squared()
	return part >= 0.0 and part <= 1.0 and off.distance_to(way * part) < 0.5


func patch() -> void:
	if not built() or hp <= 0:
		return
	hp = Rules.PIPE_HP
	flow_left = Rules.PIPE_FLOW


func hurt(amount: int, at: Vector3) -> void:
	if stands.size() < 2:
		return
	if built() and hp >= Rules.PIPE_HP:
		# Its first and last legs are the pump and the tank, and those do not tear.
		tear = near_point(at, 1)
	hp = maxi(0, hp - amount)


# The nearest spot on its line. It can leave out this many legs at each end.
func near_point(from: Vector3, less := 0) -> Vector3:
	var flat := Vector3(from.x, 0.0, from.z)
	var best := line[less] if line.size() > less else position
	for i in range(1 + less, line.size() - less):
		var leg := line[i] - line[i - 1]
		var part := clampf((flat - line[i - 1]).dot(leg) / leg.length_squared(), 0.0, 1.0)
		var spot := line[i - 1] + leg * part
		if spot.distance_to(flat) < best.distance_to(flat):
			best = spot
	return best


func covers(at: Vector3, reach: float) -> bool:
	var spot := near_point(at)
	return Vector2(at.x - spot.x, at.z - spot.z).length() <= reach


# How far along a shot it meets the pipe, from 0 to 1, or 2 when it misses. The pipe lies at any angle, so each leg turns the shot into its own frame.
func struck(from: Vector3, to: Vector3) -> float:
	var first := 2.0
	for i in range(1, stands.size()):
		var leg := stands[i] - stands[i - 1]
		var long := leg.length()
		var along := leg / long
		var across := Vector3(-along.z, 0.0, along.x)
		var a := from - stands[i - 1]
		var b := to - stands[i - 1]
		var start := Vector3(a.dot(along), a.y, a.dot(across))
		var way := Vector3(b.dot(along), b.y, b.dot(across)) - start
		for rules: Rules in Simulated.find_all(Rules):
			# It lies on the hills, so its height is that of the ground where the shot passes over it.
			var over := 0.0 if absf(way.z) < 0.001 else clampf(-start.z / way.z, 0.0, 1.0)
			start.y -= rules.ground(from.lerp(to, over))
			var span := rules.slab(Vector2(0.0, 1.0), start.x - long * 0.5, way.x, long * 0.5)
			span = rules.slab(span, start.y - Rules.PIPE_HZ, way.y, Rules.PIPE_HZ)
			span = rules.slab(span, start.z, way.z, Rules.PIPE_HZ)
			if span.x <= span.y:
				first = minf(first, span.x)
	return first
