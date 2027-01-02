class_name Humvee
extends SimulatedCharacterBody3D

# HOLD waits. MOVE drives to a table point. Only a seated soldier of this side can drive. Whoever has it as their ride sits in it.
# While a player possesses the driver, that player owns the humvee and steers it.
enum Duty { HOLD, MOVE }

# How many steps of AHEAD seconds it looks ahead for others, and how far off it looks for them.
const LOOKS := 10
const AHEAD := 0.25
const LOOK_FAR := 60.0
# How far from the middle of a bridge it waits for one that comes over it.
const WAITS_FROM := 13.0
# The ways it can turn to get past them, in radians. To the right first, so that two who meet do not dodge to the same side.
const DODGES: Array[float] = [0.0, -0.3, 0.3, -0.6, 0.6, -0.9, 0.9, -1.3, 1.3]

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
# The tyres that are shot flat, a bit for each: left and right of the first axle, then of the next. They are changed at its base.
var flats := 0
# The launcher it brings arms to, back and forth, until it is sent somewhere else.
var serves: Humvee
# Where it hauls metal from, zero for nowhere. Workers aboard get out there, dig one each and get back in, and it takes them home and
# comes back. Workers who came on foot load what they dig as cargo. Without a crew of its own it waits until that is full.
var cargo := 0
var haul := Vector3.ZERO
# The letter of the plan its workers build, see Worker.task, or "". They fetch metal with it, get out at the plan, put the metal in and
# get back in, until the plan is done.
var builds := ""
# Where it stops for that.
var yard := Vector3.ZERO
# How many loads it has brought since its last order.
var loads := 0
var duty: Duty = Duty.HOLD
var goal := Vector3.ZERO
# Forward speed while a player steers. The engine sound follows it.
var speed := 0.0
# How fast it really went in the last step, from where it was then, and what its last move left of its speed.
var ran := Vector3.ZERO
var stood := Vector3.ZERO
var slid := Vector3.ZERO
# The way around trenches, where it leads, and how long until it is looked for again.
var path: Array[Vector3] = []
var path_end := Vector3.ZERO
var path_wait := 0.0


func _ready() -> void:
	Simulated.on(tick, _step)


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)


# Every order ends the run it was on.
func end_run() -> void:
	serves = null
	haul = Vector3.ZERO
	builds = ""
	loads = 0


# Builds the plan of this kind with the workers aboard.
func order_build(kind: String) -> void:
	end_run()
	builds = kind
	duty = Duty.HOLD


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


# Whether there is metal to fetch beside this spot. Orders are at the height of the table, and metal may lie on a hill.
func metal_near(at: Vector3) -> bool:
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and Rules.apart(deposit.position, at) <= Rules.HAUL_REACH:
			return true
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal > 0 and Rules.apart(drop.position, at) <= Rules.HAUL_REACH:
			return true
	return false


func top_speed() -> float:
	return Rules.HUMVEE_SPEED


# How much arms it takes on.
func hold() -> int:
	return Rules.HUMVEE_ARMS


# A dry engine still limps home, and so does one on its rims.
func pull(rate: float) -> float:
	return (rate if tank > 0.0 else rate * Rules.LIMP) * maxf(Rules.FLAT_LEAST, 1.0 - Rules.FLAT * float(flat_tyres()))


func flat_tyres() -> int:
	var count := 0
	for i in range(axles().size() * 2):
		count += flats >> i & 1
	return count


# How far out the tyres reach and how large they are, and where the axles lie.
func wheel() -> Vector2:
	return Vector2(0.59, 0.3)


func axles() -> Array[float]:
	return [-0.72, 0.76]


# The soldiers who stand in its hatch and shoot. The driver has the wheel, and one without rounds sits down.
func gunners() -> Array[Soldier]:
	var up: Array[Soldier] = []
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == self and soldier != driver and soldier.possessed_by != 0:
			up.append(soldier)
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == self and soldier != driver and soldier.possessed_by == 0 and soldier.rounds > 0 and up.size() < Rules.HATCH:
			up.append(soldier)
	return up


# Where the feet of one in the hatch are, from the middle of the humvee.
func hatch(soldier: Soldier) -> Vector3:
	var up := gunners()
	var side := 0.0 if up.size() < 2 else -0.5 if up[0] == soldier else 0.5
	return Rules.HATCH_AT + Vector3(side, 0.0, side) * Rules.HATCH_GAP


# How it stands on the ground.
func frame() -> Quaternion:
	for rules: Rules in Simulated.find_all(Rules):
		return rules.lean(position, quaternion, Vector2(0.6, 1.2))
	return quaternion


# Where the head of somebody who sits in it is, from the middle of the humvee. seat 0 is the driver's.
func head(seat: int) -> Vector3:
	return eye() * Vector3(1.0 if seat % 2 == 0 else -1.0, 1.0, 1.0) + Vector3(0.0, 0.0, 0.47 if seat > 1 else 0.0)


# The soldiers who sit, the driver first. The workers have the seats after them.
func sitters() -> Array[Soldier]:
	var up := gunners()
	var sits: Array[Soldier] = []
	if driver != null and is_instance_valid(driver):
		sits.append(driver)
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == self and soldier != driver and not up.has(soldier):
			sits.append(soldier)
	return sits


func hands() -> Array[Worker]:
	var sits: Array[Worker] = []
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self:
			sits.append(worker)
	return sits


# How far along this way a loaded rocket is hit, 0 to 1, or 2. Both ends as seen from the vehicle. A launcher overrides it.
func rack(_from: Vector3, _to: Vector3) -> float:
	return 2.0


func set_off() -> void:
	pass


# The same for somebody in the hatch: the head, or the chest above the roof.
func above(from: Vector3, to: Vector3) -> float:
	if Rules.passes(from, to, position + Vector3(0.0, 1.5, 0.0), 3.0) > 1.0:
		return 2.0
	var turn := frame().inverse()
	var a := turn * (from - position)
	var b := turn * (to - position)
	var part := rack(a, b)
	for soldier in gunners():
		var feet := hatch(soldier)
		part = minf(part, minf(Rules.passes(a, b, feet + Vector3(0.0, 1.1, 0.0), 0.17), Rules.passes(a, b, feet + Vector3(0.0, 0.82, 0.0), 0.24)))
	return part


# A round from there met it here. What lies behind counts too: a tyre, a loaded tube, or a head behind the glass. Anything else is the hull.
func take_shot(from: Vector3, at: Vector3) -> Soldier.Hit:
	var turn := frame().inverse()
	var a := turn * (from - position)
	var b := turn * (at + from.direction_to(at) * 2.5 - position)
	var part := rack(a, b)
	var tube := part <= 1.0
	var tyre := -1
	var edge := wheel()
	if absf(a.x) > edge.x and absf(b.x - a.x) > 0.001:
		var out := (signf(a.x) * edge.x - a.x) / (b.x - a.x)
		var meets := a.lerp(b, out)
		for i in range(axles().size()):
			if out >= 0.0 and out < part and Vector2(meets.y - edge.y, meets.z - axles()[i]).length() <= edge.y:
				part = out
				tube = false
				tyre = i * 2 + (1 if a.x > 0.0 else 0)
	var who: Soldier = null
	var hand: Worker = null
	var high := 0.0
	for soldier in gunners():
		var feet := hatch(soldier)
		for spot: float in [1.1, 0.82]:
			var near := Rules.passes(a, b, feet + Vector3(0.0, spot, 0.0), 0.17 if spot > 1.0 else 0.24)
			if near < part:
				part = near
				who = soldier
				high = spot
	var inside := sitters()
	for i in range(inside.size()):
		var near := Rules.passes(a, b, head(i), 0.17)
		if near < part:
			part = near
			who = inside[i]
			high = Rules.HEAD_Y
	var crew := hands()
	for i in range(crew.size()):
		var near := Rules.passes(a, b, head(inside.size() + i), 0.17)
		if near < part:
			part = near
			hand = crew[i]
	if hand != null:
		hand.apply_hurt(Rules.GUN_DAMAGE)
		return Soldier.Hit.HURT
	if who != null:
		return who.take_shot(high)
	if tube:
		set_off()
		return Soldier.Hit.DEEP
	hurt(Rules.GUN_DAMAGE)
	if tyre >= 0 and flats >> tyre & 1 == 0:
		flats |= 1 << tyre
		return Soldier.Hit.TYRE
	return Soldier.Hit.HURT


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


# Lets out those with empty hands to mine, or those with metal to put it into the plan.
func send_hands(at: Vector3, kind: String) -> void:
	# On that side, next to each other, so that the humvee is not in their way.
	var to := at - position
	for deposit: Deposit in Simulated.find_all(Deposit):
		if kind == "O" and deposit.remaining > 0 and Rules.apart(deposit.position, at) <= Rules.HAUL_REACH:
			to = deposit.position - position
	to.y = 0.0
	to = to.normalized() if to.length() > 0.1 else quaternion * Vector3(0.0, 0.0, -1.0)
	var next := 0
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == self and (worker.carry_metal == 0) == (kind == "O"):
			worker.ride = null
			var along := 1.2 * float(next % 3 - 1)
			worker.position = position + to * 1.9 + Vector3(-to.z * along, 0.0, to.x * along)
			worker.give_task(kind)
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
		end_run()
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
	if hands_out() > 0 or (haul != Vector3.ZERO or builds != "") and coming() > 0:
		# It leaves nobody behind.
		stand(delta)
		return
	# Beside the metal or the plan, not on top of it.
	if flat(goal) <= (3.2 if haul != Vector3.ZERO and goal == haul else 7.0 if builds != "" and goal == yard else 1.6):
		duty = Duty.HOLD
		rolls = false
		stand(delta)
		return
	drive_to(goal, delta)


# Between its base, where the crate fills, and the launcher it serves. Both fill by themselves, see MatchDirector.tick_supply().
func supply() -> void:
	if builds != "":
		build()
		return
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
		stop = serves_from()
	if flat(stop) > 3.0:
		order_drive(stop)


# Beside the launcher it serves, on the side of its base. Where a moving one is going, and not in front of it.
func serves_from() -> Vector3:
	return (serves.goal if serves.duty == Duty.MOVE else serves.position) + Vector3(5.0 if slot == 0 else -5.0, 0.0, 0.0)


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
		send_hands(haul, "O")


# Between the plan and the metal that makes the shortest trip, in the ground or at the base.
func build() -> void:
	var hand: Worker = null
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp > 0 and (worker.ride == self or worker.truck == self):
			hand = worker
	if hand == null:
		# Nobody is left to build it, unless they are on their way.
		if coming() == 0:
			end_run()
		return
	if hands_out() > 0:
		return
	var home := Vector3((Rules.BASE_X - 32.0) * (1.0 if slot == 0 else -1.0), 0.0, 12.0)
	var full := hauled() > cargo
	if not hand.plan_open(builds):
		end_run()
		if full:
			order_drive(home)
		return
	yard = hand.site(builds)
	var from := Vector3.ZERO
	var best := 10000.0
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and hand.can_reach(deposit.position) and hand.trip(deposit.position, yard) < best:
			best = hand.trip(deposit.position, yard)
			from = deposit.position
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal > 0 and hand.can_reach(drop.position) and hand.trip(drop.position, yard) < best:
			best = hand.trip(drop.position, yard)
			from = drop.position
	if hand.stock() > 0 and hand.can_reach(home) and hand.trip(home, yard) < best:
		from = home
	# With some metal aboard it takes on more only where it stands.
	if idle_hands() and from != Vector3.ZERO and (not full or flat(from) <= 3.5):
		haul = from if from != home else Vector3.ZERO
		if flat(from) > 3.5:
			order_drive(from)
		elif from != home:
			send_hands(from, "O")
		else:
			for worker: Worker in Simulated.find_all(Worker):
				if worker.ride == self and worker.carry_metal == 0 and worker.stock() > 0:
					worker.carry_metal = Rules.CARRY_CAP
					for director: MatchDirector in Simulated.find_all(MatchDirector):
						director.store(slot, -Rules.CARRY_CAP, 0)
	elif full:
		haul = Vector3.ZERO
		if flat(yard) > 8.5:
			order_drive(yard)
		else:
			send_hands(yard, builds)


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
		var lost := rules.stuck(rest)
		if lost:
			dest = rules.way(position, rules.aside(rest, at), 1.5)
		rate = pull(rules.pace(rate, position))
		var to := Vector3(dest.x - position.x, 0.0, dest.z - position.z)
		var go := to.normalized() * rate if to.length() > 0.4 else Vector3.ZERO
		# A ramp leaves no room to turn, and who is stuck gets out first.
		if go != Vector3.ZERO and over == Vector3.ZERO and not lost:
			go = Vector3.ZERO if gives_way(at, rules) else past(go, at, rules)
		velocity.x = go.x
		velocity.z = go.z
		if go != Vector3.ZERO:
			quaternion = Quaternion(Vector3.UP, atan2(-go.x, -go.z))
	step_body(delta)


# Where it will be in so many seconds: along its way while it drives, and no further than where it goes.
func later(seconds: float) -> Vector3:
	var left := velocity.length() * seconds
	if left < 0.05:
		return position
	if owner_id != 0 or duty != Duty.MOVE:
		return position + velocity * seconds
	var at := position
	for i in range(path.size() + 2):
		var stop := path[i] if i < path.size() else path_end if i == path.size() else goal
		var leg := Vector2(stop.x - at.x, stop.z - at.z).length()
		if leg >= left:
			return at + Vector3(stop.x - at.x, 0.0, stop.z - at.z) * (left / leg)
		left -= leg
		at = stop
	return at


# The speed that gets it past whoever is in its way, now or by the time it gets there: the least turn or the least braking that does.
func past(go: Vector3, at: Vector3, rules: Rules) -> Vector3:
	# Where each of them will be at every look, one after the other, and how near it may come to them.
	var spots: Array[Vector3] = []
	var rooms: Array[float] = []
	var on_deck := absf(rules.bank(position)) < Rules.BRIDGE_HX
	for other: Humvee in Simulated.find_all(Humvee):
		# Who is on a bridge goes on, and the others wait for it. Parked ones are cover, see Rules.detour().
		if other == self or other.hp <= 0 or other.velocity.length() < 0.1 or flat(other.position) > LOOK_FAR or on_deck and absf(rules.bank(other.position)) >= Rules.BRIDGE_HX:
			continue
		for i in range(LOOKS):
			spots.append(other.later(float(i + 1) * AHEAD))
		rooms.append(room(3.4, other.position, at))
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.hp > 0 and soldier.ride == null and soldier.board_for != self and flat(soldier.position) <= LOOK_FAR:
			for i in range(LOOKS):
				spots.append(soldier.position + soldier.velocity * (float(i + 1) * AHEAD))
			rooms.append(room(1.1 if on_deck else 2.0, soldier.position, at))
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp > 0 and worker.ride == null and worker.board_for != self and flat(worker.position) <= LOOK_FAR:
			for i in range(LOOKS):
				spots.append(worker.position + worker.velocity * (float(i + 1) * AHEAD))
			rooms.append(room(1.1 if on_deck else 2.0, worker.position, at))
	var least := trouble(go, at, spots, rooms)
	if least <= 0.0:
		return go
	var best := go
	for brake in range(3):
		for turn in DODGES:
			# Standing still has no heading.
			if brake == 2 and turn != 0.0:
				continue
			var way := Quaternion(Vector3.UP, turn) * go * (1.0 - 0.5 * float(brake))
			var cost := absf(turn) + 0.7 * float(brake)
			if cost >= least:
				continue
			cost += trouble(way, at, spots, rooms)
			if cost < least and (turn == 0.0 or on_deck and absf(turn) < 0.7 or open_way(way, rules)):
				least = cost
				best = way
	return best


# A bridge is too narrow for two. Of those who come from both banks the nearest goes first, and the others wait clear of its end.
func gives_way(at: Vector3, rules: Rules) -> bool:
	var ahead := 1.0 if rules.bank(at) >= 0.0 else -1.0
	if rules.bank(position) * ahead >= 0.0:
		return false
	for bridge: Bridge in Simulated.find_all(Bridge):
		var mine := flat(bridge.position)
		if not bridge.built() or mine < WAITS_FROM or mine > WAITS_FROM + 4.0:
			continue
		for other: Humvee in Simulated.find_all(Humvee):
			var heads := other.velocity.x if other.owner_id != 0 else rules.bank(other.goal) - rules.bank(other.position)
			var theirs := other.flat(bridge.position)
			if other != self and other.hp > 0 and other.velocity.length() > 0.1 and heads * ahead < 0.0 and theirs < mine and rules.bank(other.position) * ahead > -Rules.BRIDGE_HX - 1.5:
				return true
	return false


# How near it may come to somebody. Less when they are that near already, or stand where it goes.
func room(most: float, who: Vector3, at: Vector3) -> float:
	return minf(most, minf(flat(who), Vector2(who.x - at.x, who.z - at.z).length()) - 0.1)


# 0 when it meets nobody this way, and more the sooner it does.
func trouble(way: Vector3, at: Vector3, spots: Array[Vector3], rooms: Array[float]) -> float:
	var worst := 0.0
	var stop := flat(at)
	for i in range(LOOKS):
		var after := float(i + 1) * AHEAD
		# It does not drive on past where it goes.
		var mine := position + way * minf(after, stop / maxf(way.length(), 0.1))
		for j in range(rooms.size()):
			var spot := spots[j * LOOKS + i]
			if Vector2(spot.x - mine.x, spot.z - mine.z).length() < rooms[j]:
				worst = maxf(worst, 6.0 - after)
	return worst


# Whether there is nothing but open ground that way for a moment.
func open_way(way: Vector3, rules: Rules) -> bool:
	var to := position + way.normalized() * 6.0
	return rules.way(position, to, 1.5).distance_to(to) < 0.1 and absf(rules.bank(to)) > Rules.RIVER_HX + 1.5 and rules.on_table(to).distance_to(to) < 0.1 and rules.drive_route(position, to).is_empty()


func step_body(delta: float) -> void:
	velocity.y = 0.0
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.dry_spot(position)
		velocity = rules.dry_velocity(position, velocity, delta)
	var was := position
	var went := velocity
	move_and_slide()
	tank = maxf(0.0, tank - Vector2(velocity.x, velocity.z).length() * delta * Rules.BURN)
	for rules: Rules in Simulated.find_all(Rules):
		var free := rules.off_pipes(was, position, 1.5)
		ram_pipe(free - position)
		# The engine moves it only after this step, so this is what the last one did. A jump is not a run-up.
		ran = (free - stood) / delta
		ran.y = 0.0
		if ran.length() > top_speed() * 1.5:
			ran = Vector3.ZERO
		stood = free
		position = rules.on_table(rules.off_rails(was, free, 0.8))
		position.y = rules.ground(position) + rules.deck(position) + rules.climb(position)
	# What breaks does not stop it.
	if ram():
		velocity = went
	slid = velocity


# Hurts the enemy's units and structures it met in this step, the more the faster it ran into them. True when that broke all of them.
func ram() -> bool:
	var broke := 0
	var met := get_slide_collision_count()
	var struck := false
	for i in range(met):
		var hit := get_slide_collision(i)
		var into := -hit.get_normal()
		# Once it has been stopped there is no speed left, however hard it pushes.
		var hard := minf(ran.dot(into), slid.dot(into))
		var gone := false
		if hit.get_collider() is Soldier:
			var soldier := hit.get_collider() as Soldier
			var blow := impact(hard, soldier.velocity.dot(into))
			if soldier.team_slot != slot and soldier.hp > 0 and blow > 0:
				soldier.apply_hurt(blow)
				struck = true
			gone = soldier.hp <= 0
		elif hit.get_collider() is Worker:
			var worker := hit.get_collider() as Worker
			var blow := impact(hard, worker.velocity.dot(into))
			if worker.team_slot != slot and worker.hp > 0 and blow > 0:
				worker.apply_hurt(blow)
				struck = true
			gone = worker.hp <= 0
		elif struck:
			# It has given its blow already.
			pass
		elif hit.get_collider() is Humvee:
			var other := hit.get_collider() as Humvee
			var blow := impact(hard, other.ran.dot(into))
			if other.slot != slot and blow > 0:
				other.hurt(blow)
				struck = true
		elif hit.get_collider() is Machine:
			var machine := hit.get_collider() as Machine
			if machine.slot != slot and impact(hard, 0.0) > 0:
				machine.hurt(impact(hard, 0.0))
				struck = true
		else:
			# The case of the heart stands on a plinth, which takes the blow for it.
			for heart: Heart in Simulated.find_all(Heart):
				var off := hit.get_position() - heart.position
				if heart.slot != slot and impact(hard, 0.0) > 0 and absf(off.x) < Rules.HEART_HALF.x + 1.5 and absf(off.z) < Rules.HEART_HALF.z + 1.5:
					heart.hurt(impact(hard, 0.0), hit.get_position())
					struck = true
		if gone:
			broke += 1
	if struck:
		clang()
	return met > 0 and broke == met


# A pipe has no body, so it only shows in how far it pushed this back.
func ram_pipe(back: Vector3) -> void:
	back.y = 0.0
	if back.length() < 0.001:
		return
	var blow := impact(ran.dot(-back.normalized()), 0.0)
	if blow <= 0:
		return
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot != slot and pipe.stands.size() > 1 and flat(pipe.near_point(position)) < 3.0:
			pipe.hurt(blow, position)
			clang()


# hard is how fast this ran into it, and flees how fast that got away.
func impact(hard: float, flees: float) -> int:
	return int(maxf(0.0, hard - maxf(0.0, flees)) * Rules.RAM)


func clang() -> void:
	var at := position + ran.normalized() * 1.5 + Vector3(0.0, 0.8, 0.0)
	Simulated.view(func(): Fx.live.play("thud", at, 0.0))
