class_name Rocket
extends SimulatedIdentity

var slot := 0
var start := Vector3.ZERO
var target := Vector3.ZERO
var age := 0.0
var flight := 1.0


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(delta: float) -> void:
	age += delta
	var t := clampf(age / maxf(flight, 0.05), 0.0, 1.0)
	position = start.lerp(target, t) + Vector3(0.0, sin(t * PI) * Rules.ROCKET_ARC, 0.0)
	for dome: Dome in Simulated.find_all(Dome):
		if dome.slot == slot or dome.ammo <= 0:
			continue
		if position.distance_to(dome.position + Vector3(0.0, 0.5, 0.0)) <= Rules.DOME_RANGE:
			dome.ammo -= 1
			dome.intercepts += 1
			var there := position
			Simulated.view(func(): Fx.live.boom(there, false))
			queue_free()
			return
	if t < 1.0:
		return
	blast()
	var there := target
	Simulated.view(func(): Fx.live.boom(there, true))
	queue_free()


# From the blast to the nearest side of something wide, along the ground.
func gap(at: Vector3, center: Vector3, half: Vector3) -> float:
	return Vector2(maxf(absf(at.x - center.x) - half.x, 0.0), maxf(absf(at.z - center.z) - half.z, 0.0)).length()


func blast() -> void:
	var at := target
	for soldier: Soldier in Simulated.find_all(Soldier):
		# The humvee takes the hit for its driver.
		if soldier.ride == null and soldier.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			soldier.apply_hurt(Rules.ROCKET_SOLDIER)
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot != slot and worker.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			worker.apply_hurt(Rules.ROCKET_SOLDIER)
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot != slot and humvee.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			humvee.hurt(Rules.ROCKET_HEAVY)
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot != slot and gap(at, machine.position, Vector3(Rules.MACHINE_HALF, 0.0, Rules.MACHINE_HALF)) <= Rules.ROCKET_RADIUS:
			machine.hurt(Rules.ROCKET_HEAVY)
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot != slot and gap(at, heart.position, Rules.HEART_HALF) <= Rules.ROCKET_RADIUS:
			heart.hurt(Rules.ROCKET_HEAVY)
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.position.distance_to(at) <= Rules.ROCKET_RADIUS + Rules.BRIDGE_HZ:
			bridge.hurt(Rules.ROCKET_HEAVY)
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.covers(at, Rules.ROCKET_RADIUS + Rules.PIPE_HZ):
			pipe.hurt(Rules.ROCKET_HEAVY)
	for building: Building in Simulated.find_all(Building):
		if building.position.distance_to(at) <= Rules.ROCKET_RADIUS + 4.0:
			building.queue_free()
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if tree.position.distance_to(at) <= Rules.ROCKET_RADIUS + 2.0:
			tree.queue_free()
