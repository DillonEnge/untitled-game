class_name Worker
extends SimulatedCharacterBody3D

# IDLE picks ore. TO_ORE walks there. MINING takes one metal. TO_BANK carries it home.
# TO_PIPE and TO_BRIDGE carry metal to an unfinished structure of this side.
enum Job { IDLE, TO_ORE, MINING, TO_BANK, TO_PIPE, TO_BRIDGE, TO_MORTAR }

var hp := 3
var team_slot := 0
var job: Job = Job.IDLE
var carry_metal := 0
var ore: Deposit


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
			if carry_metal < Rules.CARRY_CAP and ore != null and is_instance_valid(ore) and ore.remaining > 0 and flat(ore.position) <= Rules.MINE_RANGE:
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
				if carry_metal > 0:
					change_job(Job.TO_BANK)
				else:
					change_job(Job.IDLE)
				stand(delta)
				return
			var spot := pipe.near_point(position)
			if flat(spot) <= Rules.MINE_RANGE:
				lay_pipe(pipe)
				change_job(Job.IDLE)
				stand(delta)
				return
			walk_to(spot, delta)
		Job.TO_BRIDGE:
			var bridge := bridge_job()
			if bridge == null:
				if carry_metal > 0:
					change_job(Job.TO_BANK)
				else:
					change_job(Job.IDLE)
				stand(delta)
				return
			var bank := bridge_spot(bridge)
			if flat(bank) <= Rules.MINE_RANGE:
				lay_bridge(bridge)
				change_job(Job.IDLE)
				stand(delta)
				return
			walk_to(bank, delta)
		Job.TO_MORTAR:
			var mortar := mortar_job()
			if mortar == null:
				if carry_metal > 0:
					change_job(Job.TO_BANK)
				else:
					change_job(Job.IDLE)
				stand(delta)
				return
			if flat(mortar.position) <= Rules.MINE_RANGE + 1.5:
				lay_mortar(mortar)
				change_job(Job.IDLE)
				stand(delta)
				return
			walk_to(mortar.position, delta)


# A carried load goes to the nearer unfinished bridge, pipe, or mortar. Ties go to the bridge, then the pipe.
func start_haul() -> bool:
	var bridge := bridge_job()
	var pipe := pipe_job()
	var mortar := mortar_job()
	if bridge == null and pipe == null and mortar == null:
		return false
	var best := Job.TO_BRIDGE
	var best_d := 10000.0
	if bridge != null:
		best_d = flat(bridge_spot(bridge))
	if pipe != null and (bridge == null or flat(pipe.near_point(position)) < best_d):
		best = Job.TO_PIPE
		best_d = flat(pipe.near_point(position))
	if mortar != null and ((bridge == null and pipe == null) or flat(mortar.position) < best_d):
		best = Job.TO_MORTAR
	change_job(best)
	return true


func mortar_job() -> Mortar:
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot == team_slot and not mortar.built() and mortar.hp > 0:
			return mortar
	return null


func lay_mortar(mortar: Mortar) -> void:
	if carry_metal <= 0 or mortar == null or not is_instance_valid(mortar) or mortar.built():
		return
	mortar.add_metal(carry_metal)
	carry_metal = 0
	ore = null


func bridge_job() -> Bridge:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == team_slot and not bridge.built():
			return bridge
	return null


func bridge_spot(bridge: Bridge) -> Vector3:
	var side := 1.0 if team_slot == 0 else -1.0
	return Vector3(side * (Rules.RIVER_HX + 1.2), 0.0, bridge.position.z)


func lay_bridge(bridge: Bridge) -> void:
	if carry_metal <= 0 or bridge == null or not is_instance_valid(bridge) or bridge.built():
		return
	bridge.add_metal(carry_metal)
	carry_metal = 0
	ore = null


func pipe_job() -> Pipe:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == team_slot and pipe.needs() and pipe.hp > 0:
			return pipe
	return null


func lay_pipe(pipe: Pipe) -> void:
	if carry_metal <= 0 or pipe == null or not is_instance_valid(pipe):
		return
	if not pipe.built():
		pipe.add_metal(carry_metal)
	elif pipe.hp < Rules.PIPE_HP:
		pipe.patch()
	carry_metal = 0
	ore = null


func pick_ore() -> void:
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
	carry_metal = 0
	ore = null


# Straight walks stick on trenches, trees, and buildings. Step aside when the next stride is blocked.
func detour(goal: Vector3) -> Vector3:
	var to := Vector3(goal.x - position.x, 0.0, goal.z - position.z)
	if to.length() < 0.4:
		return goal
	var ahead := position + to.normalized() * 1.4
	if not blocked(ahead):
		return goal
	var side := Vector3(-to.z, 0.0, to.x).normalized() * 3.0
	if not blocked(position + side):
		return position + side
	return position - side


func blocked(at: Vector3) -> bool:
	for trench: Trench in Simulated.find_all(Trench):
		if absf(at.x - trench.position.x) < 5.4 and absf(at.z - trench.position.z) < 1.4:
			return true
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if absf(at.x - tree.position.x) < 2.0 and absf(at.z - tree.position.z) < 2.0:
			return true
	for building: Building in Simulated.find_all(Building):
		if absf(at.x - building.position.x) < 4.4 and absf(at.z - building.position.z) < 3.4:
			return true
	for mortar: Mortar in Simulated.find_all(Mortar):
		if absf(at.x - mortar.position.x) < 1.5 and absf(at.z - mortar.position.z) < 1.5:
			return true
	return false


func flat(at: Vector3) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(at.x, at.z))


func stand(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	step_body(delta)


func walk_to(at: Vector3, delta: float) -> void:
	var goal := at
	for rules: Rules in Simulated.find_all(Rules):
		goal = rules.cross_goal(position, at)
	goal = detour(goal)
	var to := Vector3(goal.x - position.x, 0.0, goal.z - position.z)
	var speed := Rules.SOLDIER_SPEED
	for rules: Rules in Simulated.find_all(Rules):
		if rules.weather == Rules.Weather.RAIN:
			speed *= Rules.RAIN_SLOW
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
	stay_dry(delta)
	move_and_slide()
	position.x = clampf(position.x, -Rules.TABLE_HX + 0.3, Rules.TABLE_HX - 0.3)
	position.z = clampf(position.z, -Rules.TABLE_HZ + 0.3, Rules.TABLE_HZ - 0.3)


func stay_dry(delta: float) -> void:
	var edge := Rules.RIVER_HX + 0.3
	if over_oil(position, 0.0):
		if over_oil(position, 0.5):
			position.x = edge if position.x >= 0.0 else -edge
		else:
			for bridge: Bridge in Simulated.find_all(Bridge):
				if bridge.built() and absf(position.z - bridge.position.z) <= Rules.BRIDGE_HZ + 0.5:
					position.z = clampf(position.z, bridge.position.z - Rules.BRIDGE_HZ, bridge.position.z + Rules.BRIDGE_HZ)
	if over_oil(position + velocity * delta, 0.0):
		if absf(position.x) < edge:
			velocity.z = 0.0
		else:
			velocity.x = 0.0


func over_oil(at: Vector3, slack: float) -> bool:
	if absf(at.x) >= Rules.RIVER_HX + 0.3:
		return false
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= Rules.BRIDGE_HZ + slack:
			return false
	return true
