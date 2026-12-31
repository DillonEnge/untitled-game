class_name Rocket
extends SimulatedIdentity

var slot := 0
var start := Vector3.ZERO
var target := Vector3.ZERO
var age := 0.0
var flight := 1.0
# A dome has sent an interceptor at it.
var hunted := false
# Set to go off up in the clouds. It hurts nobody.
var high := false


func _ready() -> void:
	Simulated.on(tick, _tick)


# Where it is this many seconds after it left.
func place(seconds: float) -> Vector3:
	var t := clampf(seconds / maxf(flight, 0.05), 0.0, 1.0)
	return start.lerp(target, t) + Vector3(0.0, sin(t * PI) * Rules.ROCKET_ARC, 0.0)


func _tick(delta: float) -> void:
	age += delta
	position = place(age)
	if age < flight:
		return
	var there := target
	if high:
		for air: Air in Simulated.find_all(Air):
			air.burst(target)
		Simulated.view(func(): Fx.live.airburst(there))
		queue_free()
		return
	blast()
	Simulated.view(func(): Fx.live.boom(there, true))
	queue_free()


# From the blast to the nearest side of something wide, along the ground.
func gap(at: Vector3, center: Vector3, half: Vector3) -> float:
	return Vector2(maxf(absf(at.x - center.x) - half.x, 0.0), maxf(absf(at.z - center.z) - half.z, 0.0)).length()


# It hurts all that is near where it lands, whoever it belongs to.
func blast() -> void:
	var at := target
	for soldier: Soldier in Simulated.find_all(Soldier):
		# The humvee takes the hit for its driver.
		if soldier.ride == null and soldier.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			soldier.apply_hurt(Rules.ROCKET_SOLDIER)
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == null and worker.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			worker.apply_hurt(Rules.ROCKET_SOLDIER)
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			humvee.hurt(Rules.ROCKET_HEAVY)
	for machine: Machine in Simulated.find_all(Machine):
		if gap(at, machine.position, Vector3(Rules.MACHINE_HALF, 0.0, Rules.MACHINE_HALF)) <= Rules.ROCKET_RADIUS:
			machine.hurt(Rules.ROCKET_HEAVY)
	for heart: Heart in Simulated.find_all(Heart):
		if gap(at, heart.position, Rules.HEART_HALF) <= Rules.ROCKET_RADIUS:
			heart.hurt(Rules.ROCKET_HEAVY, at)
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.position.distance_to(at) <= Rules.ROCKET_RADIUS + Rules.BRIDGE_HZ:
			bridge.hurt(Rules.ROCKET_HEAVY)
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.covers(at, Rules.ROCKET_RADIUS + Rules.PIPE_HZ):
			pipe.hurt(Rules.ROCKET_HEAVY, at)
	for building: Building in Simulated.find_all(Building):
		if building.position.distance_to(at) <= Rules.ROCKET_RADIUS + 4.0:
			building.queue_free()
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if tree.position.distance_to(at) <= Rules.ROCKET_RADIUS + 2.0:
			tree.queue_free()
