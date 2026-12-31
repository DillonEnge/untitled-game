class_name Soldier
extends SimulatedCharacterBody3D

# HOLD stands and shoots a near enemy. MOVE walks to a point. ATTACK chases one foe.
# FOLLOW stays beside a possessed soldier and shoots what that soldier hit last.
# FETCH goes for rounds, and back to where it stood. A soldier that runs dry on its own does so by itself.
# STEERED is a soldier a bot is in. It walks and shoots by the rules of a possessed one, see Commander.steer().
enum Duty { HOLD, MOVE, ATTACK, FOLLOW, FETCH, STEERED }
# What a shot met. The effects read it.
# What a round struck, for the sound of it.
enum On { DIRT, METAL, WOOD, STONE, GLASS, WET }
enum Hit { NOTHING, COVER, HURT, HELMET }

# How long after its next shot is ready a soldier still gives itself away: its muzzle flash, and its head if it is in a trench.
const SHOWS := 1.0

var possessed_by := 0
# True until a new one from the forge has arrived or got an order. It then turns to the enemy.
var fresh := false
var hp := 3
var team_slot := 0
# The far foot of the pipe ramp it is on its way over, see Rules.crossing().
var over := Vector3.ZERO
# See Rules.rested().
var rest := Vector3.ZERO
var gun_wait := -SHOWS
# How long it takes to aim at what it finds, as a share of AI_WIND. New for each shot.
var nerve := 1.0
var rounds: int = Rules.ROUNDS
# Where it goes back to with fresh rounds.
var post := Vector3.ZERO
# Seconds left on the belt out of the forge, see Rules.belt_spot().
var belt := 0.0
var duty: Duty = Duty.HOLD
var goal := Vector3.ZERO
var prey: Soldier
var prey_worker: Worker
var wind := 0.0
var ride: Humvee
var board_for: Humvee
var helmet := true
var leader: Soldier
# Soldiers with the same number are one squad, picked and ordered together. 0 for none.
var squad := 0
# Place in the squad's line, in meters to the side of the leader.
var file := 0.0
# The spot the leader hit, and how long it stays the target.
var mark := Vector3.ZERO
var mark_left := 0.0
# Whether a steered soldier shoots at the mark.
var firing := false
# How far its shots stray at most, in radians each way.
var stray := 0.0

@onready var shape: CollisionShape3D = $CollisionShape3D

@export var _tracer: PackedScene


func _ready() -> void:
	Simulated.on(tick, _step)


func apply_hurt(amount: int) -> void:
	if amount <= 0:
		return
	hp = maxi(0, hp - amount)


# A head shot knocks the helmet off. On a bare head it kills.
func take_shot(height: float) -> Hit:
	if height < Rules.HEAD_Y:
		apply_hurt(Rules.GUN_DAMAGE)
		return Hit.HURT
	if helmet:
		helmet = false
		return Hit.HELMET
	apply_hurt(Rules.HEAD_DAMAGE)
	return Hit.HURT


# On the belt of its forge. Orders wait until it stands on the ground.
func ride_belt(delta: float) -> void:
	belt = maxf(0.0, belt - delta)
	velocity = Vector3.ZERO
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.belt_spot(team_slot, belt)
	if belt <= 0.0:
		var at := position
		Simulated.view(func(): Fx.live.play("thud", at, -9.0))


func follow(who: Soldier, side: float) -> void:
	board_for = null
	leader = who
	file = side
	mark_left = 0.0
	change_duty(Duty.FOLLOW)


# The squad shoots this next. A unit is tracked as it moves, anything else is a spot.
func call_target(foe: Soldier, hand: Worker, at: Vector3) -> void:
	for other: Soldier in Simulated.find_all(Soldier):
		if other.duty != Duty.FOLLOW or other.leader != self:
			continue
		other.prey = foe
		other.prey_worker = hand
		# Shots aim a little above the point they are given.
		other.mark = at - Vector3(0.0, 0.6, 0.0)
		other.mark_left = Rules.MARK_SEC


func change_duty(next: Duty) -> void:
	duty = next
	fresh = false
	wind = 0.0
	if next != Duty.ATTACK:
		prey = null
		prey_worker = null
	if next != Duty.FOLLOW:
		leader = null


# A soldier that stands at the terminal of its forge operates it, and still shoots what comes near.
func operates() -> bool:
	return hp > 0 and ride == null and belt <= 0.0 and (duty == Duty.HOLD or possessed_by != 0) and flat(Rules.post(team_slot)) <= Rules.POST_REACH


func order_move(at: Vector3) -> void:
	board_for = null
	goal = at
	for rules: Rules in Simulated.find_all(Rules):
		goal = rules.settle(at)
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
	if belt > 0.0:
		ride_belt(delta)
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
	if board_for != null and (not is_instance_valid(board_for) or not board_for.boardable()):
		# Somebody else took the last seat. It would only push against the side.
		board_for = null
		if duty == Duty.MOVE:
			change_duty(Duty.HOLD)
	elif board_for != null and board_for.belt <= 0.0 and flat(board_for.position) <= Rules.HUMVEE_BOARD:
		board_for.take(self)
		if ride != null:
			shape.disabled = true
			position = ride.position
			return
	if owner_id == 0:
		think(delta)
		return
	var speed := Rules.SOLDIER_SPEED * (Rules.LOADED if loaded() else 1.0)
	for rules: Rules in Simulated.find_all(Rules):
		speed = rules.pace(speed, position)
	var facing := Quaternion(Vector3.UP, input.yaw)
	var fwd := facing * Vector3(0.0, 0.0, -1.0)
	var right := facing * Vector3(1.0, 0.0, 0.0)
	var wish := right * input.move.x + fwd * -input.move.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	var glide := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish * speed, Rules.SOLDIER_ACCEL * delta)
	velocity.x = glide.x
	velocity.z = glide.z
	step_body(delta)
	quaternion = facing
	if input.fire and gun_wait <= 0.0:
		gun_wait = Rules.GUN_RELOAD
		if rounds > 0:
			shoot(facing, input.pitch)
		else:
			var here := position
			Simulated.view(func(): Fx.live.dry(here))


func think(delta: float) -> void:
	if rounds <= 0 and (duty == Duty.HOLD or duty == Duty.ATTACK) and flat(supply()) > 0.0:
		post = position
		change_duty(Duty.FETCH)
	match duty:
		Duty.MOVE:
			if board_for != null and is_instance_valid(board_for):
				goal = board_for.position
			var close := 1.2
			for rules: Rules in Simulated.find_all(Rules):
				close = rules.arrives(goal, close)
			if flat(goal) <= close and is_down(goal):
				if fresh:
					quaternion = Rules.front(team_slot)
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
			if flat(at) > Rules.AI_RANGE * 0.7 or not sees(at):
				walk_to(at, delta)
			else:
				face_at(at)
				stand(delta)
			try_shot(at, Rules.AI_RANGE, delta)
		Duty.FOLLOW:
			if leader == null or not is_instance_valid(leader) or leader.hp <= 0 or leader.possessed_by == 0:
				change_duty(Duty.HOLD)
				stand(delta)
				return
			var spot := leader.position + Vector3(0.0, 0.0, file)
			if flat(spot) > 1.0:
				walk_to(spot, delta)
			else:
				stand(delta)
			mark_left = maxf(0.0, mark_left - delta)
			if mark_left <= 0.0:
				try_hold_shot(delta)
				return
			var aim := prey_at() if prey_alive() else mark
			face_at(aim)
			try_shot(aim, Rules.GUN_RANGE, delta)
		Duty.FETCH:
			if rounds > 0:
				goal = post
				change_duty(Duty.MOVE)
				stand(delta)
				return
			var from := supply()
			if flat(from) <= 0.0:
				change_duty(Duty.HOLD)
				stand(delta)
			else:
				walk_to(from, delta)
		Duty.STEERED:
			if possessed_by == 0:
				change_duty(Duty.HOLD)
				stand(delta)
				return
			if flat(goal) > 1.0:
				walk_to(goal, delta)
			else:
				stand(delta)
			if firing:
				snipe(mark)
		_:
			if operates():
				quaternion = Rules.front(1 - team_slot)
			stand(delta)
			try_hold_shot(delta)


# The nearest place of its side that has rounds and that it can walk to: the base, or a humvee with some in its crate.
# Its own spot for none.
func supply() -> Vector3:
	var best := position
	var near := 10000.0
	var open := false
	for bridge: Bridge in Simulated.find_all(Bridge):
		open = open or bridge.built()
	var home := Vector3(Rules.BASE_X if team_slot == 0 else -Rules.BASE_X, 0.0, 0.0)
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if int(director.arms_bank.get(team_slot, 0)) > 0 and (open or (Rules.bank(home) >= 0.0) == (Rules.bank(position) >= 0.0)):
			near = flat(home)
			best = home
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee is Mlrs or humvee.slot != team_slot or humvee.arms <= 0 or flat(humvee.position) >= near:
			continue
		if open or (Rules.bank(humvee.position) >= 0.0) == (Rules.bank(position) >= 0.0):
			near = flat(humvee.position)
			best = humvee.position
	return best


# A goal in a trench is reached at the bottom, not on its rim.
func is_down(at: Vector3) -> bool:
	for rules: Rules in Simulated.find_all(Rules):
		return rules.dip(position) <= rules.dip(at) + 0.1
	return true


# Its shots show others where it is, as far as a gun reaches.
func fires() -> bool:
	return gun_wait > -SHOWS


# Where others look for it. Down in a trench it is out of sight along the ground, until it shoots and its head shows.
func seen_at() -> Vector3:
	for rules: Rules in Simulated.find_all(Rules):
		if fires() and rules.dip(position) < -0.4:
			return position + Vector3(0.0, 0.35, 0.0)
	return position


func prey_alive() -> bool:
	if prey != null and is_instance_valid(prey) and prey.hp > 0:
		return true
	if prey_worker != null and is_instance_valid(prey_worker) and prey_worker.hp > 0:
		return true
	return false


func prey_at() -> Vector3:
	if prey != null and is_instance_valid(prey) and prey.hp > 0:
		return prey.seen_at()
	if prey_worker != null and is_instance_valid(prey_worker) and prey_worker.hp > 0:
		return prey_worker.position
	return position


# It shoots the nearest enemy it notices: any that comes close, and one farther off that shoots.
func try_hold_shot(delta: float) -> void:
	var found := false
	var at := position
	var best := Rules.GUN_RANGE
	for foe: Soldier in Simulated.find_all(Soldier):
		if foe.team_slot == team_slot or foe.hp <= 0:
			continue
		var d := flat(foe.position)
		if d < best and (d < Rules.HOLD_SIGHT or foe.fires()) and sees(foe.seen_at()):
			best = d
			at = foe.seen_at()
			found = true
	for hand: Worker in Simulated.find_all(Worker):
		if hand.team_slot == team_slot or hand.hp <= 0:
			continue
		var d := flat(hand.position)
		if d < minf(best, Rules.HOLD_SIGHT) and sees(hand.position):
			best = d
			at = hand.position
			found = true
	if not found:
		wind = 0.0
		return
	face_at(at)
	try_shot(at, Rules.GUN_RANGE, delta)


func try_shot(at: Vector3, reach: float, delta: float) -> void:
	if rounds <= 0 or flat(at) > reach or not sees(at):
		wind = 0.0
		return
	if wind <= 0.0:
		nerve = randf_range(0.4, 1.6)
	wind += delta
	if wind < Rules.AI_WIND * nerve or gun_wait > 0.0:
		return
	wind = 0.0
	# Nobody is as quick as the next one, nor as quick as the last time, so a squad does not shoot as one.
	gun_wait = Rules.AI_RELOAD * randf_range(0.6, 1.4)
	var eye := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var to := at + Vector3(0.0, 0.6, 0.0) - eye
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	shoot(quaternion, pitch)


# A shot at an exact spot, as fast and as far as a player shoots, but never quite true.
func snipe(at: Vector3) -> void:
	face_at(at)
	if gun_wait > 0.0 or rounds <= 0 or flat(at) > Rules.GUN_RANGE:
		return
	gun_wait = Rules.GUN_RELOAD
	var to := at - position - Vector3(0.0, Rules.EYE_H, 0.0)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length()) + randf_range(-stray, stray)
	shoot(Quaternion(Vector3.UP, randf_range(-stray, stray)) * quaternion, pitch)


func sees(at: Vector3) -> bool:
	var eye := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var target := at + Vector3(0.0, 0.6, 0.0)
	for rules: Rules in Simulated.find_all(Rules):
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


# What a soldier carries is with the player inside it.
func loaded() -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.possessed == self:
			return commander.carry_metal > 0 or commander.carry_oil > 0
	return false


func walk_to(at: Vector3, delta: float) -> void:
	var dest := at
	var speed := Rules.SOLDIER_SPEED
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


# The first thing on the crosshair's line stops the shot: an enemy is hurt, anything else is cover.
func shoot(facing: Quaternion, pitch: float) -> void:
	# The world as the shooter saw it, so a moving target is hit where it was aimed at.
	var space := Simulated.rewind_3d()
	if space == null:
		return
	rounds -= 1
	var from := position + Vector3(0.0, Rules.EYE_H, 0.0)
	var to := from + facing * Quaternion(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, -Rules.GUN_RANGE)
	var query := PhysicsRayQueryParameters3D.create(from, to, 3)
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	var met := Hit.NOTHING
	var on := On.METAL
	if not hit.is_empty():
		to = hit.position
	# Neither has the ground.
	var dug := 2.0
	for rules: Rules in Simulated.find_all(Rules):
		dug = rules.ground_hit(from, to)
	if dug <= 1.0:
		to = from.lerp(to, dug)
	# A pipe has no body, because it lies at any angle.
	var pipe: Pipe = null
	var nearest := 1.0
	for one: Pipe in Simulated.find_all(Pipe):
		var part := one.struck(from, to)
		if part <= nearest:
			nearest = part
			pipe = one
	if pipe != null:
		to = from.lerp(to, nearest)
		pipe.hurt(Rules.GUN_DAMAGE, to)
		met = Hit.COVER if pipe.slot == team_slot else Hit.HURT
		on = On.GLASS
	elif dug <= 1.0:
		met = Hit.COVER
		on = On.DIRT
	elif not hit.is_empty():
		met = Hit.COVER
		var foe: Soldier = null
		var hand: Worker = null
		if hit.collider is Building or hit.collider is Deposit:
			on = On.STONE
		elif hit.collider is BoardTree or hit.collider is Bridge or hit.collider is Pickup:
			on = On.WOOD
		elif hit.collider is Heart:
			on = On.GLASS
		if hit.collider is Soldier:
			if (hit.collider as Soldier).team_slot != team_slot:
				foe = hit.collider as Soldier
				met = foe.take_shot(to.y - foe.position.y)
		elif hit.collider is Worker:
			if (hit.collider as Worker).team_slot != team_slot:
				hand = hit.collider as Worker
				hand.apply_hurt(Rules.GUN_DAMAGE)
				met = Hit.HURT
		elif hit.collider is Machine:
			if (hit.collider as Machine).slot != team_slot:
				(hit.collider as Machine).hurt(Rules.GUN_DAMAGE)
				met = Hit.HURT
		elif hit.collider is Heart:
			if (hit.collider as Heart).slot != team_slot:
				(hit.collider as Heart).hurt(Rules.GUN_DAMAGE, to)
				met = Hit.HURT
		elif hit.collider is Humvee:
			if (hit.collider as Humvee).slot != team_slot:
				(hit.collider as Humvee).hurt(Rules.GUN_DAMAGE)
				met = Hit.HURT
		elif hit.collider is Bridge:
			(hit.collider as Bridge).hurt(Rules.GUN_DAMAGE)
			if (hit.collider as Bridge).slot != team_slot:
				met = Hit.HURT
		if possessed_by != 0 and (met == Hit.HURT or met == Hit.HELMET):
			call_target(foe, hand, to)
	var muzzle := position + facing * Vector3(0.26, 0.88, -0.8)
	var shooter := owner_id
	Simulated.view(func():
		var streak := _tracer.instantiate() as Tracer
		get_tree().current_scene.add_child(streak)
		streak.show_shot(Fx.live.leaves.bind(self, muzzle, shooter), to)
		Fx.live._count("tracer")
		Fx.live.shot(muzzle, to, met, shooter, on)
	)


func _process(_delta: float) -> void:
	var glow := get_node_or_null("Glow") as Node3D
	if glow:
		# Not for the player inside it, whose view it would fill.
		glow.visible = possessed_by != 0 and not is_owner
