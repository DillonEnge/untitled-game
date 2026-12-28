class_name Humvee
extends SimulatedCharacterBody3D

# HOLD waits. MOVE drives to a table point. Only a seated soldier of this side can drive.
enum Duty { HOLD, MOVE }

var slot := 0
var hp := 12
var driver: Soldier
var duty: Duty = Duty.HOLD
var goal := Vector3.ZERO


func _ready() -> void:
	Simulated.on(tick, _step)


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)


func order_drive(at: Vector3) -> void:
	goal = at
	duty = Duty.MOVE


func take(soldier: Soldier) -> void:
	if soldier == null or driver != null:
		return
	driver = soldier
	soldier.ride = self
	soldier.board_for = null
	soldier.change_duty(Soldier.Duty.HOLD)


func drop() -> void:
	if driver == null or not is_instance_valid(driver):
		driver = null
		duty = Duty.HOLD
		return
	var seat := driver
	driver = null
	seat.ride = null
	seat.position = position + Vector3(0.0, 0.0, 2.2)
	seat.change_duty(Soldier.Duty.HOLD)
	duty = Duty.HOLD
	velocity = Vector3.ZERO


func _step(delta: float, _input: PlayInput) -> void:
	if driver != null and (not is_instance_valid(driver) or driver.hp <= 0):
		driver = null
		duty = Duty.HOLD
	if driver == null or duty != Duty.MOVE:
		stand(delta)
		return
	if flat(goal) <= 1.6:
		duty = Duty.HOLD
		stand(delta)
		return
	drive_to(goal, delta)


func flat(at: Vector3) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(at.x, at.z))


func stand(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	step_body(delta)


func drive_to(at: Vector3, delta: float) -> void:
	var dest := at
	var speed := Rules.HUMVEE_SPEED
	for rules: Rules in Simulated.find_all(Rules):
		dest = rules.way(position, at, 1.5)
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
