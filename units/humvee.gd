class_name Humvee
extends SimulatedCharacterBody3D

# HOLD waits. MOVE drives to a table point. Only a seated soldier of this side can drive. Whoever has it as their ride sits in it.
# While a player possesses the driver, that player owns the humvee and steers it.
enum Duty { HOLD, MOVE }

var slot := 0
# The far foot of the pipe ramp it is on its way over, see Rules.crossing().
var over := Vector3.ZERO
# See Rules.rested().
var rest := Vector3.ZERO
var hp := 12
var driver: Soldier
# Seconds left on the belt out of the forge, see Rules.belt_spot().
var belt := 0.0
# True while a new one rolls clear of the belt on its own.
var rolls := false
# Where it rolls last, so that it ends up facing the enemy. Zero once it is on the way there.
var onward := Vector3.ZERO
# Rounds in its crate, for the soldiers and the launcher beside it. A launcher keeps those for its own rockets here.
var arms := 0
# Liters.
var tank: float = Rules.TANK
# The launcher it brings arms to, back and forth, until it is sent somewhere else.
var serves: Humvee
# Where it hauls metal from, zero for nowhere. Workers aboard get out there, dig one each and get back in, and it takes them home and
# comes back. Workers who came on foot load what they dig as cargo. Without a crew of its own it waits until that is full.
var cargo := 0
var haul := Vector3.ZERO
# How many loads it has brought since its last order.
var loads := 0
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


func seats() -> int:
	return Rules.HUMVEE_SEATS


func people() -> int:
	var count := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == self:
			count += 1
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self:
			count += 1
	return count


# Those on their way to get in.
func coming() -> int:
	var count := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.board_for == self:
			count += 1
	for worker: Worker in Simulated.find_all(Worker):
		if worker.board_for == self:
			count += 1
	return count


func boardable() -> bool:
	return hp > 0 and people() < seats()


# Whether there is metal to fetch beside this spot.
func metal_near(at: Vector3) -> bool:
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and deposit.position.distance_to(at) <= Rules.HAUL_REACH:
			return true
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal > 0 and drop.position.distance_to(at) <= Rules.HAUL_REACH:
			return true
	return false


func top_speed() -> float:
	return Rules.HUMVEE_SPEED


# How much arms it takes on.
func hold() -> int:
	return Rules.HUMVEE_ARMS


# A dry engine still limps home.
func pull(rate: float) -> float:
	return rate if tank > 0.0 else rate * Rules.LIMP


# The driver's eyes, on the left seat.
func eye() -> Vector3:
	return Vector3(-0.27, 1.13, 0.08)


# How much smaller than cab.sculta its cab is.
func cab() -> float:
	return 0.56


# True while it cannot move. A deployed launcher overrides it.
func rooted() -> bool:
	return false


# Runs before each step. False skips the step. A launcher overrides this and not _step: in a body reached through
# super(), the build calls this class's own functions and not the overrides.
func prepare(_delta: float) -> bool:
	return true


func take(soldier: Soldier) -> void:
	if soldier == null or belt > 0.0 or not boardable():
		return
	soldier.ride = self
	soldier.board_for = null
	soldier.change_duty(Soldier.Duty.HOLD)
	if rolls:
		rolls = false
		duty = Duty.HOLD
	if driver == null:
		seat_driver(soldier)


func take_worker(worker: Worker) -> void:
	if belt > 0.0 or not boardable():
		return
	worker.ride = self
	worker.board_for = null


# Metal in its bed and in the hands of those aboard.
func hauled() -> int:
	var sum := cargo
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self:
			sum += worker.carry_metal
	return sum


# Those who got out to dig, and are not back yet.
func hands_out() -> int:
	var count := 0
	for worker: Worker in Simulated.find_all(Worker):
		if worker.truck == self and worker.ride == null:
			count += 1
	return count


# Whether those who dig should get back in, with metal or without.
func done_here() -> bool:
	return haul == Vector3.ZERO or duty == Duty.MOVE or not metal_near(haul)


# Whether somebody aboard could still dig.
func idle_hands() -> bool:
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self and worker.carry_metal == 0:
			return true
	return false


func send_hands() -> void:
	# On the side of the metal, next to each other, so that the humvee is not in their way.
	var to := haul - position
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and deposit.position.distance_to(haul) <= Rules.HAUL_REACH:
			to = deposit.position - position
	to.y = 0.0
	to = to.normalized() if to.length() > 0.1 else quaternion * Vector3(0.0, 0.0, -1.0)
	var next := 0
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self and worker.carry_metal == 0:
			worker.ride = null
			var along := 1.2 * float(next % 3 - 1)
			worker.position = position + to * 1.9 + Vector3(-to.z * along, 0.0, to.x * along)
			worker.give_task("O")
			worker.truck = self
			next += 1


func seat_driver(soldier: Soldier) -> void:
	driver = soldier
	if soldier.owner_id != 0:
		give_ownership(soldier.owner_id)


# Lets one out. The next soldier aboard takes the wheel, see _step().
func let_out(soldier: Soldier, spot: Vector3) -> void:
	soldier.ride = null
	soldier.position = position + spot
	soldier.change_duty(Soldier.Duty.HOLD)
	if driver == soldier:
		if owner_id != 0:
			remove_ownership()
		driver = null
		duty = Duty.HOLD
		velocity = Vector3.ZERO


# Everybody gets out, each on a side of their own.
func drop() -> void:
	var spots: Array[Vector3] = [Vector3(0.0, 0.0, 2.2), Vector3(0.0, 0.0, -2.2), Vector3(2.2, 0.0, 0.0), Vector3(-2.2, 0.0, 0.0)]
	var next := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == self:
			let_out(soldier, spots[next % 4])
			next += 1
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self:
			worker.ride = null
			worker.position = position + spots[next % 4]
			worker.give_task("")
			if worker.carry_metal > 0:
				worker.change_job(Worker.Job.TO_BANK)
			next += 1
	if owner_id != 0:
		remove_ownership()
	driver = null
	duty = Duty.HOLD


func _step(delta: float, input: PlayInput) -> void:
	if not prepare(delta):
		return
	if belt > 0.0:
		ride_belt(delta)
		return
	if driver != null and (not is_instance_valid(driver) or driver.hp <= 0):
		driver = null
		duty = Duty.HOLD
		if owner_id != 0:
			remove_ownership()
	if driver == null:
		for soldier: Soldier in Simulated.find_all(Soldier):
			if soldier.ride == self and driver == null:
				seat_driver(soldier)
	if rooted():
		stand(delta)
		return
	if driver != null and owner_id != 0:
		serves = null
		haul = position if metal_near(position) else Vector3.ZERO
		steer(input.move, delta)
		return
	if driver != null and duty == Duty.HOLD:
		supply()
	if (driver == null and not rolls) or duty != Duty.MOVE:
		stand(delta)
		return
	if rolls and onward != Vector3.ZERO and flat(goal) <= 1.6:
		goal = onward
		onward = Vector3.ZERO
	if hands_out() > 0 or haul != Vector3.ZERO and coming() > 0:
		# It leaves nobody behind.
		stand(delta)
		return
	# Beside the metal, not on top of it.
	if flat(goal) <= (3.2 if haul != Vector3.ZERO and goal == haul else 1.6):
		duty = Duty.HOLD
		rolls = false
		stand(delta)
		return
	drive_to(goal, delta)


# Between its base, where the crate fills, and the launcher it serves. Both fill by themselves, see MatchDirector.tick_supply().
func supply() -> void:
	if haul != Vector3.ZERO:
		fetch()
		return
	if serves == null:
		return
	if not is_instance_valid(serves) or serves.hp <= 0:
		serves = null
		return
	var home := 1.0 if slot == 0 else -1.0
	var stop := Vector3((Rules.BASE_X - 32.0) * home, 0.0, 12.0)
	# It goes with whatever the base had, if that is a rocket at least.
	if arms >= Rules.ROCKET_ARMS:
		stop = serves.position + Vector3(5.0 * home, 0.0, 0.0)
	if flat(stop) > 3.0:
		order_drive(stop)


# Between the metal and its base. Workers load it, and MatchDirector.tick_supply() unloads it.
func fetch() -> void:
	var left := metal_near(haul)
	if hauled() <= 0 and hands_out() == 0 and not left:
		haul = Vector3.ZERO
		return
	var stop := haul
	if cargo >= Rules.HUMVEE_CARGO or not left or hauled() > cargo and not idle_hands():
		stop = Vector3((Rules.BASE_X - 32.0) * (1.0 if slot == 0 else -1.0), 0.0, 12.0)
	if flat(stop) > 3.5:
		if hands_out() == 0:
			order_drive(stop)
	elif stop == haul:
		send_hands()


# On the belt of its forge. Orders wait until it stands on the ground.
func ride_belt(delta: float) -> void:
	belt = maxf(0.0, belt - delta)
	velocity = Vector3.ZERO
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.belt_spot(slot, belt)
	if belt <= 0.0:
		var at := position
		Simulated.view(func(): Fx.live.play("thud", at, -9.0))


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
	speed = move_toward(velocity.x * fwd.x + velocity.z * fwd.z, pull(want), Rules.HUMVEE_ACCEL * delta)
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
		dest = rules.over_pipe(position, rules.cross_goal(position, at), 1.5)
		path_wait -= delta
		if path_wait <= 0.0 or path_end.distance_to(dest) > 1.0:
			path = rules.drive_route(position, dest)
			path_end = dest
			path_wait = 1.0
		if path.size() > 1 and flat(path[0]) < 0.8:
			path.remove_at(0)
		if not path.is_empty():
			dest = path[0]
		dest = rules.over_pipe(position, rules.detour(position, dest, 1.5), 1.5)
		over = rules.crossing(position, dest, over, 1.5)
		if over != Vector3.ZERO:
			dest = over
		rest = rules.rested(rest, position, at, delta)
		if rules.stuck(rest):
			dest = rules.way(position, rules.aside(rest, at), 1.5)
		rate = pull(rules.pace(rate, position))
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
	velocity.y = 0.0
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.dry_spot(position)
		velocity = rules.dry_velocity(position, velocity, delta)
	var was := position
	move_and_slide()
	tank = maxf(0.0, tank - Vector2(velocity.x, velocity.z).length() * delta * Rules.BURN)
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.on_table(rules.off_rails(was, rules.off_pipes(was, position, 1.5), 0.8))
		position.y = rules.ground(position) + rules.deck(position) + rules.climb(position)
