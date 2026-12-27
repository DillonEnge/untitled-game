class_name Shell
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
	position = start.lerp(target, t) + Vector3(0.0, sin(t * PI) * Rules.SHELL_ARC, 0.0)
	for dome: Dome in Simulated.find_all(Dome):
		if dome.slot == slot or dome.ammo <= 0:
			continue
		if position.distance_to(dome.position + Vector3(0.0, 0.5, 0.0)) <= Rules.DOME_RANGE:
			dome.ammo -= 1
			dome.intercepts += 1
			queue_free()
			return
	if t < 1.0:
		return
	blast()
	queue_free()


func blast() -> void:
	var at := target
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.position.distance_to(at) <= Rules.SHELL_RADIUS:
			soldier.apply_hurt(Rules.SHELL_SOLDIER)
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot != slot and machine.position.distance_to(at) <= Rules.SHELL_RADIUS:
			machine.hurt(Rules.SHELL_HEAVY)
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot != slot and heart.position.distance_to(at) <= Rules.SHELL_RADIUS:
			heart.hurt(Rules.SHELL_HEAVY)
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.position.distance_to(at) <= Rules.SHELL_RADIUS + Rules.BRIDGE_HZ:
			bridge.hurt(Rules.SHELL_HEAVY)
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.covers(at, Rules.SHELL_RADIUS + Rules.PIPE_HZ):
			pipe.hurt(Rules.SHELL_HEAVY)
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot != slot and mortar.position.distance_to(at) <= Rules.SHELL_RADIUS + 1.5:
			mortar.hurt(Rules.SHELL_HEAVY)
	for building: Building in Simulated.find_all(Building):
		if building.position.distance_to(at) <= Rules.SHELL_RADIUS + 4.0:
			building.queue_free()
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if tree.position.distance_to(at) <= Rules.SHELL_RADIUS + 2.0:
			tree.queue_free()
	for trench: Trench in Simulated.find_all(Trench):
		if trench.position.distance_to(at) <= Rules.SHELL_RADIUS + 5.0:
			trench.queue_free()
