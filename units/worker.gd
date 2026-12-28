class_name Worker
extends SimulatedCharacterBody3D

# IDLE picks ore. TO_ORE walks there. MINING takes one metal. TO_BANK carries it home.
# TO_PIPE, TO_BRIDGE, TO_MORTAR, and TO_TRENCH carry metal to an unfinished structure of this side.
enum Job { IDLE, TO_ORE, MINING, TO_BANK, TO_PIPE, TO_BRIDGE, TO_MORTAR, TO_TRENCH }

var hp := 3
var team_slot := 0
var job: Job = Job.IDLE
var carry_metal := 0
var ore: Deposit
var pile: Pickup


func apply_hurt(amount: int) -> void:
	if amount <= 0:
		return
	hp = maxi(0, hp - amount)


func _ready() -> void:
	Simulated.on(tick, _step)


func change_job(next: Job) -> void:
	job = next


func _step(delta: float, _input: PlayInput) -> void:
	if hp <= 0:
		return
	match job:
		Job.IDLE:
			if carry_metal > 0 and start_haul():
				stand(delta)
				return
			pick_ore()
			stand(delta)
		Job.TO_ORE:
			if pile != null:
				if not is_instance_valid(pile) or pile.metal <= 0:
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
			if ore == null or not is_instance_valid(ore) or ore.remaining <= 0:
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
			if pile != null:
				if carry_metal < Rules.CARRY_CAP and is_instance_valid(pile) and pile.metal > 0 and flat(pile.position) <= Rules.MINE_RANGE:
					pile.metal -= 1
					carry_metal += 1
				pile = null
			elif carry_metal < Rules.CARRY_CAP and ore != null and is_instance_valid(ore) and ore.remaining > 0 and flat(ore.position) <= Rules.MINE_RANGE:
				ore.remaining -= 1
				carry_metal += 1
			if carry_metal > 0 and start_haul():
				stand(delta)
				return
			if carry_metal > 0:
				change_job(Job.TO_BANK)
			else:
				ore = null
				change_job(Job.IDLE)
			stand(delta)
		Job.TO_BANK:
			var home := Vector3(Rules.BASE_X if team_slot == 0 else -Rules.BASE_X, 0.0, 0.0)
			if position.distance_to(home) <= Rules.BASE_RANGE:
				deliver()
				change_job(Job.IDLE)
				stand(delta)
				return
			walk_to(home, delta)
		Job.TO_PIPE:
			var pipe := pipe_job()
			if pipe == null:
				no_job(delta)
			elif reached(pipe.near_point(position), Rules.MINE_RANGE, delta):
				if pipe.built():
					pipe.patch()
				else:
					pipe.add_metal(carry_metal)
				drop_load()
		Job.TO_BRIDGE:
			var bridge := bridge_job()
			if bridge == null:
				no_job(delta)
			elif reached(bridge_spot(bridge), Rules.MINE_RANGE, delta):
				bridge.add_metal(carry_metal)
				drop_load()
		Job.TO_MORTAR:
			var mortar := mortar_job()
			if mortar == null:
				no_job(delta)
			elif reached(mortar.position, Rules.MINE_RANGE + 1.5, delta):
				mortar.add_metal(carry_metal)
				drop_load()
		Job.TO_TRENCH:
			var trench := trench_job()
			if trench == null:
				no_job(delta)
			elif reached(trench.position, Rules.MINE_RANGE, delta):
				trench.add_metal(carry_metal)
				drop_load()


# Someone else finished it, or it is gone: a carried load goes to the bank.
func no_job(delta: float) -> void:
	change_job(Job.TO_BANK if carry_metal > 0 else Job.IDLE)
	stand(delta)


# Walks to a spot. True on the step it gets there, and the worker is then free for its next job.
func reached(at: Vector3, close: float, delta: float) -> bool:
	if flat(at) > close:
		walk_to(at, delta)
		return false
	change_job(Job.IDLE)
	stand(delta)
	return true


func drop_load() -> void:
	carry_metal = 0
	ore = null
	pile = null


# A carried load follows the player's haul rank. Default is bridge, pipe, mortar, trench.
func start_haul() -> bool:
	var rank := "BPMT"
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		rank = director.haul_order(team_slot)
	for i in range(rank.length()):
		var kind := rank.substr(i, 1)
		if kind == "B" and bridge_job() != null:
			change_job(Job.TO_BRIDGE)
			return true
		if kind == "P" and pipe_job() != null:
			change_job(Job.TO_PIPE)
			return true
		if kind == "M" and mortar_job() != null:
			change_job(Job.TO_MORTAR)
			return true
		if kind == "T" and trench_job() != null:
			change_job(Job.TO_TRENCH)
			return true
	return false


func trench_job() -> Trench:
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == team_slot and not trench.built():
			return trench
	return null


func mortar_job() -> Mortar:
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot == team_slot and not mortar.built() and mortar.hp > 0:
			return mortar
	return null


func bridge_job() -> Bridge:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == team_slot and not bridge.built():
			return bridge
	return null


func bridge_spot(bridge: Bridge) -> Vector3:
	var side := 1.0 if team_slot == 0 else -1.0
	return Vector3(side * (Rules.RIVER_HX + 1.2), 0.0, bridge.position.z)


func pipe_job() -> Pipe:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == team_slot and pipe.needs() and pipe.hp > 0:
			return pipe
	return null


func pick_ore() -> void:
	var best_pile: Pickup = null
	var pile_d := 1000.0
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal <= 0:
			continue
		if not can_reach(drop.position):
			continue
		var d := flat(drop.position)
		if d < pile_d:
			pile_d = d
			best_pile = drop
	if best_pile != null:
		pile = best_pile
		ore = null
		change_job(Job.TO_ORE)
		return
	pile = null
	var best: Deposit = null
	var best_d := 1000.0
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining <= 0:
			continue
		if not can_reach(deposit.position):
			continue
		var d := flat(deposit.position)
		if d < best_d:
			best_d = d
			best = deposit
	if best == null:
		return
	ore = best
	change_job(Job.TO_ORE)


func can_reach(at: Vector3) -> bool:
	if (position.x >= 0.0) == (at.x >= 0.0):
		return true
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built():
			return true
	return false


func deliver() -> void:
	if carry_metal <= 0:
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.store(team_slot, carry_metal, 0)
	drop_load()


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
