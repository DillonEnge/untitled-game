class_name Soldier
extends SimulatedCharacterBody3D

# HOLD stands and shoots a near enemy. MOVE walks to a point. ATTACK chases one foe.
enum Duty { HOLD, MOVE, ATTACK }

var possessed_by := 0
var hp := 3
var team_slot := 0
var gun_wait := 0.0
var duty: Duty = Duty.HOLD
var goal := Vector3.ZERO
var prey: Soldier
var prey_worker: Worker
var wind := 0.0
var ride: Humvee
var board_for: Humvee

@onready var shape: CollisionShape3D = $CollisionShape3D

@export var _tracer: PackedScene


func _ready() -> void:
	Simulated.on(tick, _step)


func apply_hurt(amount: int) -> void:
	if amount <= 0:
		return
	hp = maxi(0, hp - amount)


func change_duty(next: Duty) -> void:
	duty = next
	wind = 0.0
	if next != Duty.ATTACK:
		prey = null
		prey_worker = null


func order_move(at: Vector3) -> void:
	board_for = null
	goal = at
	change_duty(Duty.MOVE)


func order_board(humvee: Humvee) -> void:
	if humvee == null or ride != null:
		return
	board_for = humvee
	goal = humvee.position
	change_duty(Duty.MOVE)


func order_attack_soldier(foe: Soldier) -> void:
	if foe == null:
		return
	board_for = null
	prey = foe
	prey_worker = null
	change_duty(Duty.ATTACK)


func order_attack_worker(foe: Worker) -> void:
	if foe == null:
		return
	board_for = null
	prey = null
	prey_worker = foe
	change_duty(Duty.ATTACK)


func _step(delta: float, input: PlayInput) -> void:
	if hp <= 0:
		return
	gun_wait -= delta
	if ride != null and is_instance_valid(ride):
		shape.disabled = true
		position = ride.position
		velocity = Vector3.ZERO
		return
	if ride != null:
		ride = null
	shape.disabled = false
	if board_for != null and (not is_instance_valid(board_for) or board_for.driver != null):
		board_for = null
	elif board_for != null and flat(board_for.position) <= Rules.HUMVEE_BOARD:
		board_for.take(self)
		shape.disabled = true
		position = ride.position
		return
	if owner_id == 0:
		think(delta)
		return
	var speed := Rules.SOLDIER_SPEED
	for rules: Rules in Simulated.find_all(Rules):
		speed = rules.pace(speed)
	var facing := Quaternion(Vector3.UP, input.yaw)
	var fwd := facing * Vector3(0.0, 0.0, -1.0)
	var right := facing * Vector3(1.0, 0.0, 0.0)
	var wish := right * input.move.x + fwd * -input.move.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	step_body(delta)
	quaternion = facing
	if input.fire and gun_wait <= 0.0:
		gun_wait = Rules.GUN_RELOAD
		shoot(facing, input.pitch)


func think(delta: float) -> void:
	match duty:
		Duty.MOVE:
			if board_for != null and is_instance_valid(board_for):
				goal = board_for.position
			if flat(goal) <= 1.2:
				change_duty(Duty.HOLD)
				stand(delta)
			else:
				walk_to(goal, delta)
			try_hold_shot(delta)
		Duty.ATTACK:
			if not prey_alive():
				change_duty(Duty.HOLD)
				stand(delta)
				return
			var at := prey_at()
			if flat(at) > Rules.AI_RANGE * 0.7:
				walk_to(at, delta)
			else:
				face_at(at)
				stand(delta)
			try_shot(at, delta)
		_:
			stand(delta)
			try_hold_shot(delta)


func prey_alive() -> bool:
	if prey != null and is_instance_valid(prey) and prey.hp > 0:
		return true
	if prey_worker != null and is_instance_valid(prey_worker) and prey_worker.hp > 0:
		return true
	return false


func prey_at() -> Vector3:
	if prey != null and is_instance_valid(prey) and prey.hp > 0:
		return prey.position
	if prey_worker != null and is_instance_valid(prey_worker) and prey_worker.hp > 0:
		return prey_worker.position
	return position


func try_hold_shot(delta: float) -> void:
	var found := false
	var at := position
	var best := Rules.HOLD_SIGHT
	for foe: Soldier in Simulated.find_all(Soldier):
		if foe.team_slot == team_slot or foe.hp <= 0:
			continue
		var d := flat(foe.position)
		if d < best and sees(foe.position):
			best = d
			at = foe.position
			found = true
	for hand: Worker in Simulated.find_all(Worker):
		if hand.team_slot == team_slot or hand.hp <= 0:
			continue
		var d := flat(hand.position)
		if d < best and sees(hand.position):
			best = d
			at = hand.position
			found = true
	if not found:
		wind = 0.0
		return
	face_at(at)
	try_shot(at, delta)


func try_shot(at: Vector3, delta: float) -> void:
	if flat(at) > Rules.AI_RANGE or not sees(at):
		wind = 0.0
		return
	wind += delta
	if wind < Rules.AI_WIND or gun_wait > 0.0:
		return
	wind = 0.0
	gun_wait = Rules.AI_RELOAD
	var eye := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var to := at + Vector3(0.0, 0.6, 0.0) - eye
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	shoot(quaternion, pitch)


func sees(at: Vector3) -> bool:
	var eye := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var target := at + Vector3(0.0, 0.6, 0.0)
	for rules: Rules in Simulated.find_all(Rules):
		if rules.weather == Rules.Weather.FOG and eye.distance_to(target) > Rules.FOG_SIGHT:
			return false
		return rules.clear_line(eye, target)
	return true


func face_at(at: Vector3) -> void:
	var to := Vector3(at.x - position.x, 0.0, at.z - position.z)
	if to.length() < 0.05:
		return
	quaternion = Quaternion(Vector3.UP, atan2(-to.x, -to.z))


func flat(at: Vector3) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(at.x, at.z))


func stand(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	step_body(delta)


func walk_to(at: Vector3, delta: float) -> void:
	var dest := at
	var speed := Rules.SOLDIER_SPEED
	for rules: Rules in Simulated.find_all(Rules):
		dest = rules.way(position, at, 0.4)
		speed = rules.pace(speed)
	var to := Vector3(dest.x - position.x, 0.0, dest.z - position.z)
	if to.length() > 0.4:
		var dir := to.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		quaternion = Quaternion(Vector3.UP, atan2(-dir.x, -dir.z))
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	step_body(delta)


func step_body(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.dry_spot(position)
		velocity = rules.dry_velocity(position, velocity, delta)
	move_and_slide()
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.on_table(position)


# The first thing on the crosshair's line stops the shot: an enemy is hurt, anything else is cover.
func shoot(facing: Quaternion, pitch: float) -> void:
	# The world as the shooter saw it, so a moving target is hit where it was aimed at.
	var space := Simulated.rewind_3d()
	if space == null:
		return
	var from := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var to := from + facing * Quaternion(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, -Rules.GUN_RANGE)
	var query := PhysicsRayQueryParameters3D.create(from, to, 3)
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		to = hit.position
		if hit.collider is Soldier:
			if (hit.collider as Soldier).team_slot != team_slot:
				(hit.collider as Soldier).apply_hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Machine:
			if (hit.collider as Machine).slot != team_slot:
				(hit.collider as Machine).hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Heart:
			if (hit.collider as Heart).slot != team_slot:
				(hit.collider as Heart).hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Bridge:
			(hit.collider as Bridge).hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Pipe:
			(hit.collider as Pipe).hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Mortar:
			(hit.collider as Mortar).hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Worker:
			if (hit.collider as Worker).team_slot != team_slot:
				(hit.collider as Worker).apply_hurt(Rules.GUN_DAMAGE)
		elif hit.collider is Humvee:
			if (hit.collider as Humvee).slot != team_slot:
				(hit.collider as Humvee).hurt(Rules.GUN_DAMAGE)
	var muzzle := position + facing * Vector3(0.26, 0.88, -0.8)
	Simulated.view(func():
		var streak := _tracer.instantiate() as Tracer
		get_tree().current_scene.add_child(streak)
		streak.show_shot(muzzle, to)
	)


func _process(_delta: float) -> void:
	var glow := get_node_or_null("Glow") as Node3D
	if glow:
		glow.visible = possessed_by != 0
