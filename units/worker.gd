class_name Worker
extends SimulatedCharacterBody3D

# A worker does nothing until its player gives it a task, and keeps at it until the task is done or replaced.
# IDLE takes the next step of the task, or waits for one. WALK goes to a spot on the table. TO_ORE walks to metal and
# MINING takes one. TO_BANK carries it home. TO_PLAN carries it to an unfinished structure of this side. OPERATE goes to the
# terminal of the forge and stays there. TO_STOCK fetches metal for a plan from the base.
# BOARD walks to a humvee and gets in. TO_OIL fetches a can of oil from the base, TO_POND carries it to a pond, and BOIL burns it there.
enum Job { IDLE, WALK, TO_ORE, MINING, TO_BANK, TO_PLAN, OPERATE, TO_STOCK, BOARD, TO_OIL, TO_POND, BOIL }

# "" for none, "O" to mine, "F" to operate the forge, "S" to make steam at a pond, or the letter of a plan to build: B, P, M or T. A side has one unfinished plan of each, but any number of trenches.
var task := ""
var goal := Vector3.ZERO
var hp := 3
var team_slot := 0
# The far foot of the pipe ramp it is on its way over, see Rules.crossing().
var over := Vector3.ZERO
# See Rules.rested().
var rest := Vector3.ZERO
# Seconds left on the belt out of the forge, see Rules.belt_spot().
var belt := 0.0
# True until the first order of a new one, which walks clear of the belt by itself.
var fresh := false
var job: Job = Job.IDLE
var carry_metal := 0
var carry_oil := 0
# The middle of the pond it boils, and how long this can still burns.
var pond := Vector3.ZERO
var burns := 0.0
var ore: Deposit
var pile: Pickup
# The trench it was sent to. Without one it digs them in the order they were planned.
var dig: Trench
# The humvee it sits in, and the one it is on its way to.
var ride: Humvee
var board_for: Humvee
# The humvee it hauls with: it gets out at the metal, digs one, gets back in with it, and hands it in at the base.
var truck: Humvee
# How many loads it has brought since its last order, and how long it still digs for this one.
var loads := 0
var digs := 0.0

@onready var shape: CollisionShape3D = $CollisionShape3D


func apply_hurt(amount: int) -> void:
	if amount <= 0:
		return
	hp = maxi(0, hp - amount)


func _ready() -> void:
	Simulated.on(tick, _step)


func change_job(next: Job) -> void:
	job = next
	if next == Job.MINING:
		digs = Rules.MINE_SEC


func idle() -> bool:
	return ride == null and task == "" and (job == Job.IDLE or fresh or (job == Job.TO_BANK and carry_metal == 0))


# Every order replaces the last one. Metal in hand is kept, and goes where the new task needs it.
func give_task(next: String) -> void:
	task = next
	fresh = false
	ore = null
	pile = null
	dig = null
	board_for = null
	truck = null
	loads = 0
	change_job(Job.IDLE)


# Digs this one first, then the rest.
func order_dig(trench: Trench) -> void:
	give_task("T")
	dig = trench


# Mines here until it runs out, then at the nearest metal that is left.
func order_mine(deposit: Deposit) -> void:
	give_task("O")
	ore = deposit


# Burns oil at this pond, one can after the other, for as long as the base has some.
func order_boil(at: Vector3) -> void:
	give_task("S")
	pond = at


# Takes dropped metal home first, then mines.
func order_take(drop: Pickup) -> void:
	give_task("O")
	pile = drop


# Runs the forge, which stands still without somebody at its terminal.
func operates() -> bool:
	return hp > 0 and job == Job.OPERATE and flat(Rules.post(team_slot)) <= Rules.POST_REACH


func order_walk(at: Vector3) -> void:
	give_task("")
	goal = at
	change_job(Job.WALK)


func order_board(humvee: Humvee) -> void:
	give_task("")
	board_for = humvee
	change_job(Job.BOARD)


func _step(delta: float, _input: PlayInput) -> void:
	if hp <= 0:
		return
	if belt > 0.0:
		ride_belt(delta)
		return
	if ride != null and not is_instance_valid(ride):
		ride = null
	shape.disabled = ride != null
	if ride != null:
		position = ride.position
		velocity = Vector3.ZERO
		for director: MatchDirector in Simulated.find_all(MatchDirector):
			if carry_metal > 0 and ride.builds == "" and director.near_base(team_slot, position):
				deliver()
				ride.loads += 1
		return
	if truck != null and job == Job.TO_ORE and (not is_instance_valid(truck) or truck.done_here()):
		change_job(Job.IDLE)
	match job:
		Job.IDLE:
			next_step()
			stand(delta)
		Job.WALK:
			var close := 0.6
			for rules: Rules in Simulated.find_all(Rules):
				close = rules.arrives(goal, close)
			reached(goal, close, delta)
		Job.TO_ORE:
			if pile != null:
				if not is_instance_valid(pile) or pile.metal <= 0 or not can_reach(pile.position):
					pile = null
					change_job(Job.IDLE)
					stand(delta)
					return
				if flat(pile.position) <= Rules.MINE_RANGE:
					change_job(Job.MINING)
					stand(delta)
					return
				walk_to(pile.position, delta)
				return
			if ore == null or not is_instance_valid(ore) or ore.remaining <= 0 or not can_reach(ore.position):
				ore = null
				change_job(Job.IDLE)
				stand(delta)
				return
			if flat(ore.position) <= Rules.MINE_RANGE:
				change_job(Job.MINING)
				stand(delta)
				return
			walk_to(ore.position, delta)
		Job.MINING:
			digs -= delta
			if digs > 0.0:
				stand(delta)
				return
			if pile != null:
				if carry_metal < Rules.CARRY_CAP and is_instance_valid(pile) and pile.metal > 0 and flat(pile.position) <= Rules.MINE_RANGE:
					pile.metal -= 1
					carry_metal += 1
				pile = null
			elif carry_metal < Rules.CARRY_CAP and ore != null and is_instance_valid(ore) and ore.remaining > 0 and flat(ore.position) <= Rules.MINE_RANGE:
				ore.remaining -= 1
				carry_metal += 1
			if carry_metal == 0:
				ore = null
			change_job(Job.IDLE)
			stand(delta)
		Job.BOARD:
			if board_for == null or not is_instance_valid(board_for) or not board_for.boardable():
				board_for = null
				change_job(Job.IDLE)
				stand(delta)
			elif board_for.belt <= 0.0 and flat(board_for.position) <= Rules.HUMVEE_BOARD:
				var seat := board_for
				change_job(Job.IDLE)
				seat.take_worker(self)
				stand(delta)
			else:
				walk_to(board_for.position, delta)
		Job.TO_BANK:
			var near := truck_here()
			if near != null:
				load_onto(near, delta)
				return
			var home := home_spot()
			if position.distance_to(home) <= Rules.BASE_RANGE:
				deliver()
				change_job(Job.IDLE)
				stand(delta)
				return
			walk_to(home, delta)
		Job.TO_STOCK:
			if stock() <= 0 or not plan_open(task):
				change_job(Job.IDLE)
				stand(delta)
			elif reached(home_spot(), Rules.BASE_RANGE, delta):
				for director: MatchDirector in Simulated.find_all(MatchDirector):
					director.store(team_slot, -Rules.CARRY_CAP, 0)
				carry_metal = Rules.CARRY_CAP
		Job.TO_PLAN:
			carry_to_plan(delta)
		Job.TO_OIL:
			if oil_left() <= 0:
				change_job(Job.IDLE)
				stand(delta)
			elif reached(home_spot(), Rules.BASE_RANGE, delta):
				# What there is, if that does not fill the can.
				carry_oil = mini(oil_left(), Rules.CAN)
				for director: MatchDirector in Simulated.find_all(MatchDirector):
					director.store(team_slot, 0, -carry_oil)
		Job.TO_POND:
			if not can_reach(pond):
				task = ""
				change_job(Job.IDLE)
				stand(delta)
			elif Air.pond_at(position) <= 1.0 and flat(pond) < 30.0:
				burns = Rules.BOIL_SEC * float(carry_oil) / float(Rules.CAN)
				carry_oil = 0
				change_job(Job.BOIL)
				stand(delta)
			else:
				walk_to(pond, delta)
		Job.BOIL:
			boil(delta)
			stand(delta)
		Job.OPERATE:
			var post := Rules.post(team_slot)
			# Beside somebody who already stands there.
			if flat(post) > 0.6 and (flat(post) > Rules.POST_REACH - 0.2 or Vector2(velocity.x, velocity.z).length() > 0.5):
				walk_to(post, delta)
				return
			quaternion = Rules.front(1 - team_slot)
			stand(delta)


# On the belt of its forge. Orders wait until it stands on the ground.
func ride_belt(delta: float) -> void:
	belt = maxf(0.0, belt - delta)
	velocity = Vector3.ZERO
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.belt_spot(team_slot, belt)
	if belt <= 0.0:
		var at := position
		Simulated.view(func(): Fx.live.play("thud", at, -9.0))


# What the task asks for now. A finished or lost plan ends its task.
func next_step() -> void:
	if truck != null and (not is_instance_valid(truck) or truck.hp <= 0 or truck.driver == null):
		truck = null
	# Back into the humvee: with metal from where it was dug, and without from the plan.
	if truck != null and (carry_metal > 0 or truck.done_here() if task == "O" else carry_metal == 0 or not plan_open(task)):
		board_for = truck
		change_job(Job.BOARD)
		return
	if task != "" and task != "O" and task != "F" and task != "S" and not plan_open(task):
		# Home again, out of the way of what it built.
		task = ""
		change_job(Job.TO_BANK)
	elif task != "" and carry_metal > 0:
		change_job(Job.TO_BANK if task == "O" or task == "F" or task == "S" else Job.TO_PLAN)
	elif task == "F":
		change_job(Job.OPERATE)
	elif task == "S":
		if carry_oil > 0:
			change_job(Job.TO_POND)
		elif oil_left() > 0:
			change_job(Job.TO_OIL)
	elif task != "":
		pick_ore()


# The oil at its base.
func oil_left() -> int:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		return int(director.oil_bank.get(team_slot, 0))
	return 0


func boil(delta: float) -> void:
	var was := ceili(burns)
	burns -= delta
	for air: Air in Simulated.find_all(Air):
		air.boil(Air.pond_near(pond), Rules.BOIL_WATER * delta / Rules.BOIL_SEC)
	if ceili(burns) != was:
		var from := pond
		var fire := position
		Simulated.view(func(): Fx.live.steam(from, fire))
	if burns <= 0.0:
		loads += 1
		change_job(Job.IDLE)


func plan_open(kind: String) -> bool:
	match kind:
		"B":
			return bridge_job() != null
		"P":
			return pipe_job() != null
		"M":
			return mlrs_job() != null
		"T":
			return trench_job() != null
	return false


func carry_to_plan(delta: float) -> void:
	# Someone else finished it, or it is gone.
	if carry_metal <= 0 or not plan_open(task):
		change_job(Job.IDLE)
		stand(delta)
		return
	if not reached(site(task), Rules.MINE_RANGE + (1.5 if task == "M" else 0.0), delta):
		return
	match task:
		"P":
			var pipe := pipe_job()
			if pipe.built():
				pipe.patch()
			else:
				pipe.add_metal(carry_metal)
		"B":
			bridge_job().add_metal(carry_metal)
		"M":
			mlrs_job().add_metal(carry_metal)
		"T":
			trench_job().add_metal(carry_metal)
	carry_metal = 0


# Walks to a spot. True on the step it gets there, and the worker then takes its next step.
func reached(at: Vector3, close: float, delta: float) -> bool:
	if flat(at) > close:
		walk_to(at, delta)
		return false
	if fresh and job == Job.WALK:
		quaternion = Rules.front(team_slot)
	change_job(Job.IDLE)
	stand(delta)
	return true


func trench_job() -> Trench:
	if dig != null and is_instance_valid(dig) and not dig.built():
		return dig
	var first: Trench = null
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == team_slot and not trench.built() and (first == null or trench.number < first.number):
			first = trench
	return first


func mlrs_job() -> Mlrs:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == team_slot and not mlrs.built() and mlrs.hp > 0:
			return mlrs
	return null


func bridge_job() -> Bridge:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == team_slot and not bridge.built():
			return bridge
	return null


func bridge_spot(bridge: Bridge) -> Vector3:
	var side := 1.0 if team_slot == 0 else -1.0
	return Vector3(bridge.position.x + side * (Rules.BRIDGE_HX + 0.4), 0.0, bridge.position.z)


func pipe_job() -> Pipe:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == team_slot and pipe.needs() and pipe.hp > 0:
			return pipe
	return null


func home_spot() -> Vector3:
	return Vector3(Rules.BASE_X if team_slot == 0 else -Rules.BASE_X, 0.0, 0.0)


# The metal at its base.
func stock() -> int:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		return int(director.metal_bank.get(team_slot, 0))
	return 0


# Where to bring metal for a plan of this kind. A miner has none, and only counts its own way.
func site(kind: String) -> Vector3:
	match kind:
		"P":
			var pipe := pipe_job()
			return pipe.tear if pipe.built() else pipe.near_point(position)
		"B":
			return bridge_spot(bridge_job())
		"M":
			return mlrs_job().position
		"T":
			return trench_job().position
	return position


# How far it is to metal there, and on to the plan.
func trip(at: Vector3, to: Vector3) -> float:
	return flat(at) + (0.0 if task == "O" else Vector2(at.x - to.x, at.z - to.z).length())


# Keeps to the metal it was sent to while there is some. Else what makes the shortest trip of all it can walk to, dropped or in the
# ground, and for a plan also what lies at the base. With none in reach it waits, and goes on when a bridge opens the way.
func pick_ore() -> void:
	if task != "O":
		ore = null
		pile = null
	if pile != null and is_instance_valid(pile) and pile.metal > 0 and can_reach(pile.position):
		change_job(Job.TO_ORE)
		return
	pile = null
	if ore != null and is_instance_valid(ore) and ore.remaining > 0 and can_reach(ore.position):
		change_job(Job.TO_ORE)
		return
	ore = null
	var to := site(task)
	var best := 10000.0
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and can_reach(deposit.position) and trip(deposit.position, to) < best:
			best = trip(deposit.position, to)
			ore = deposit
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal > 0 and can_reach(drop.position) and trip(drop.position, to) < best:
			best = trip(drop.position, to)
			pile = drop
	# It gets its metal at the edge of the base.
	if task != "O" and stock() > 0 and can_reach(home_spot()) and maxf(0.0, trip(home_spot(), to) - Rules.BASE_RANGE * 2.0) < best:
		ore = null
		pile = null
		change_job(Job.TO_STOCK)
	elif ore != null or pile != null:
		change_job(Job.TO_ORE)


func can_reach(at: Vector3) -> bool:
	if (Rules.bank(position) >= 0.0) == (Rules.bank(at) >= 0.0):
		return true
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built():
			return true
	return false


# A humvee of its side that hauls from nearer than the base is. It may be on its way home and back.
func truck_here() -> Humvee:
	if task != "O" or carry_metal <= 0:
		return null
	var best: Humvee = null
	var near := flat(home_spot())
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot == team_slot and humvee.hp > 0 and humvee.driver != null and humvee.haul != Vector3.ZERO and humvee.builds == "" and flat(humvee.haul) < near and (Rules.bank(position) >= 0.0) == (Rules.bank(humvee.haul) >= 0.0):
			near = flat(humvee.haul)
			best = humvee
	return best


# Puts its metal in, or waits where the humvee stops until there is room.
func load_onto(near: Humvee, delta: float) -> void:
	var there := near.flat(near.haul) <= Rules.HAUL_REACH
	if flat(near.position if there else near.haul) > Rules.LOAD_REACH - 0.4:
		walk_to(near.position if there else near.haul, delta)
		return
	stand(delta)
	if there and near.cargo < Rules.HUMVEE_CARGO:
		near.cargo += carry_metal
		carry_metal = 0
		loads += 1
		change_job(Job.IDLE)


func deliver() -> void:
	if carry_metal <= 0:
		return
	loads += 1
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.store(team_slot, carry_metal, 0)
	carry_metal = 0


func flat(at: Vector3) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(at.x, at.z))


func stand(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	step_body(delta)


func walk_to(at: Vector3, delta: float) -> void:
	var dest := at
	var speed := Rules.WORKER_SPEED * (Rules.LOADED if carry_metal > 0 or carry_oil > 0 else 1.0)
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
