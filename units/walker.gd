class_name Walker
extends SimulatedCharacterBody3D

# What soldiers and workers have in common: how they get about on foot.

# The far foot of the pipe ramp it is on its way over, see Rules.crossing().
var over := Vector3.ZERO
# See Rules.rested().
var rest := Vector3.ZERO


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


# How fast it walks over open ground.
func gait() -> float:
	return Rules.SOLDIER_SPEED


func walk_to(at: Vector3, delta: float) -> void:
	var dest := at
	var speed := gait()
	for rules: Rules in Simulated.find_all(Rules):
		dest = rules.way(position, at, 0.4)
		over = rules.crossing(position, dest, over, 0.4)
		if over != Vector3.ZERO:
			dest = over
		rest = rules.rested(rest, position, at, delta)
		if rules.stuck(rest):
			dest = rules.way(position, rules.aside(rest, at), 0.4)
		speed = rules.pace(speed, position)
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
	velocity.y = 0.0
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.dry_spot(position)
		velocity = rules.dry_velocity(position, velocity, delta)
	var was := position
	move_and_slide()
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.on_table(rules.off_rails(was, rules.off_pipes(was, position, 0.4), 0.22))
		# The ground has no body. Nothing leaves it, so its height is all there is to it.
		position.y = rules.floor_y(position)
