class_name Humvee
extends SimulatedCharacterBody3D

# HOLD waits. MOVE drives to a table point. Only a seated soldier of this side can drive.
# While a player possesses the driver, that player owns the humvee and steers it.
enum Duty { HOLD, MOVE }

var slot := 0
var hp := 12
var driver: Soldier
var duty: Duty = Duty.HOLD
var goal := Vector3.ZERO
# Forward speed while a player steers. The engine sound follows it.
var speed := 0.0
# The way around trenches, where it leads, and how long until it is looked for again.
var path: Array[Vector3] = []
var path_end := Vector3.ZERO
var path_wait := 0.0


func _ready() -> void:
	Simulated.on(tick, _step)


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)


func order_drive(at: Vector3) -> void:
	goal = at
	duty = Duty.MOVE


func boardable() -> bool:
	return driver == null and hp > 0


func top_speed() -> float:
	return Rules.HUMVEE_SPEED


# The driver's view, from the middle of the vehicle. Over the roof.
func eye() -> Vector3:
	return Vector3(0.0, Rules.HUMVEE_EYE, 0.0)


# True while it cannot move. A deployed launcher overrides it.
func rooted() -> bool:
	return false


# Runs before each step. False skips the step. A launcher overrides this and not _step: in a body reached through
# super(), the build calls this class's own functions and not the overrides.
func prepare(_delta: float) -> bool:
	return true


func take(soldier: Soldier) -> void:
	if soldier == null or driver != null:
		return
	driver = soldier
	soldier.ride = self
	soldier.board_for = null
	soldier.change_duty(Soldier.Duty.HOLD)
	if soldier.owner_id != 0:
		give_ownership(soldier.owner_id)


func drop() -> void:
	if owner_id != 0:
		remove_ownership()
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


func _step(delta: float, input: PlayInput) -> void:
	if not prepare(delta):
		return
	if driver != null and (not is_instance_valid(driver) or driver.hp <= 0):
		driver = null
		duty = Duty.HOLD
		if owner_id != 0:
			remove_ownership()
	if rooted():
		stand(delta)
		return
	if driver != null and owner_id != 0:
		steer(input.move, delta)
		return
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
	speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	step_body(delta)


# W and S set the speed, A and D turn it. Reverse is half as fast, and a standing humvee does not turn.
func steer(wheel: Vector2, delta: float) -> void:
	duty = Duty.HOLD
	var fwd := quaternion * Vector3(0.0, 0.0, -1.0)
	var top := top_speed()
	for rules: Rules in Simulated.find_all(Rules):
		top = rules.pace(top, position)
	var want := -wheel.y * top
	if want < 0.0:
		want *= 0.5
	# A wall or the oil has already taken its part of the speed out of the velocity.
	speed = move_toward(velocity.x * fwd.x + velocity.z * fwd.z, want, Rules.HUMVEE_ACCEL * delta)
	var turn := -wheel.x * Rules.HUMVEE_TURN * clampf(speed / 4.0, -1.0, 1.0) * delta
	quaternion = (Quaternion(Vector3.UP, turn) * quaternion).normalized()
	fwd = quaternion * Vector3(0.0, 0.0, -1.0)
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	step_body(delta)


func drive_to(at: Vector3, delta: float) -> void:
	var dest := at
	var rate := top_speed()
	for rules: Rules in Simulated.find_all(Rules):
		dest = rules.cross_goal(position, at)
		path_wait -= delta
		if path_wait <= 0.0 or path_end.distance_to(dest) > 1.0:
			path = rules.drive_route(position, dest)
			path_end = dest
			path_wait = 1.0
		if path.size() > 1 and flat(path[0]) < 0.8:
			path.remove_at(0)
		if not path.is_empty():
			dest = path[0]
		dest = rules.detour(position, dest, 1.5)
		rate = rules.pace(rate, position)
	var to := Vector3(dest.x - position.x, 0.0, dest.z - position.z)
	if to.length() > 0.4:
		var dir := to.normalized()
		velocity.x = dir.x * rate
		velocity.z = dir.z * rate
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
