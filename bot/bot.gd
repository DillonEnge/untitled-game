class_name Bot
extends Node

# Plays the other seat in a match on this machine. It is no part of the match: it looks at the table and sends the same commands
# as orders.gd, through its own Commander. The strategist picks a plan, this carries it out, and the army leads the raids.

# name, about how many seconds between two orders, how long it takes until something new to do comes to its mind, seconds until it notices something new, how far its shots stray in radians, how often it takes
# the second best plan, whether it uses the launcher, how much stronger an enemy may be before it runs, whether it hunts
# while it raids, the most soldiers it keeps, how many it has before it lays a pipe, and whether it holds its line with trenches
# and from inside a soldier.
const LEVELS: Array[Dictionary] = [
	{"name": "Easy", "pace": 3.0, "thinks": Vector2(4.0, 8.0), "delay": 2.5, "stray": 0.06, "slips": 0.5, "siege": false, "fear": 99.0, "hunts": false, "guns": 6, "pipe": 6, "digs": false},
	{"name": "Normal", "pace": 1.2, "thinks": Vector2(2.5, 5.0), "delay": 1.2, "stray": 0.025, "slips": 0.15, "siege": true, "fear": 2.0, "hunts": false, "guns": 10, "pipe": 4, "digs": true},
	{"name": "Hard", "pace": 0.5, "thinks": Vector2(1.5, 3.0), "delay": 0.5, "stray": 0.012, "slips": 0.0, "siege": true, "fear": 1.5, "hunts": true, "guns": 12, "pipe": 2, "digs": true},
]
# Seconds between two looks around while it is in a soldier.
const GLANCE := 0.25
# More workers than this at one deposit get in each other's way, and none goes to one with an enemy this near.
const CREW := 2
const DANGER := 25.0
# Metal farther from its base than this is fetched with a humvee, and so many workers ride along.
const HAUL_FROM := 65.0
const HAULERS := 3
# It orders a box of arms when the stock is under this. A siege needs more.
const ARMS_LOW := 24
const ARMS_SIEGE := 48
# Foes this near its heart are attacked, or this near its launcher or pump. The line its soldiers stand on lies inside.
const GUARD := 75.0
const GUARD_WORK := 28.0
const LINE := 34.0
const LINE_GAP := 6.0
const SHELTER := 40.0
# A soldier this far from its place is sent back.
const STRAY := 8.0
# Half its line of trenches, three of them. It digs with this many soldiers, once it has this much metal to spare. On the defense the
# lower amount is enough, but with less than that soldiers come first.
const DUG := 12.3
const DIG_GUNS := 4
const DIG_METAL := 8
const DIG_LEAST := 4
# It steps into a guard when an enemy soldier is this near its base, a little before that one is in range of the line.
const MANNED := 65.0
# How many soldiers hunt at a time.
const HUNTERS := 3
# Hunters keep this far from the enemy heart, and guards alone this near their own.
const LAIR := 70.0
const CLOSE := 48.0
# How far a guard may follow an enemy from its base, and how near others count in a fight.
const LEASH := 85.0
const AROUND := 30.0
# Where a launcher may stand: this far from the river, on its own side.
const LAUNCH: Array[float] = [14.0, 18.0, 10.0]
# How many workers build a bridge, and where along the river it may lie.
const BUILDERS := 2
const CROSSINGS: Array[float] = [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]
# Seconds between two rockets into the clouds, and how long a hole in them lasts.
const BURST_GAP := 8.0
# The steam of a pond is a cloud after so many seconds, and useful until so many. It has to pass this near a line of sight to
# block it, and this far from one to leave it open.
const STEAM_FROM := 8.0
const STEAM_TO := 26.0
const STEAM_NEAR := 22.0
const STEAM_CLEAR := 45.0
# Whether matches on this machine are against the bot. It outlives the match, so New match is a rematch.
static var on := false

var knowledge := BotKnowledge.new()
var army := BotArmy.new()
# What it is up to, for the debug overlay.
static var note := ""
# Which of LEVELS it plays at.
static var level := 1

# The seat this one plays, or -1 for any that has a bot, and its own level, or -1 for the one from the menu. Tests set them.
var seat := -1
var skill := -1
var strategist := BotStrategist.new()
var says := ""
# Soldiers it sent after enemies far from its base.
var _hunters: Array = []
# The soldier that operates the forge while there is no worker, or null.
var _clerk: Variant = null
var _burst_at := -100.0
# For each part of think() with something to do, when that comes to its mind.
var _minds := {}
var _wait := 0.0
# Until it looks at something else.
var _look_left := 0.0
# The match it plays, so what it knew of the last one is forgotten.
var _match: MatchDirector


func _process(delta: float) -> void:
	_wait -= delta
	_glance(delta)
	if not on or _wait > 0.0 or Session.room != "":
		return
	var me := side(seat)
	var how := LEVELS[level if skill < 0 else skill]
	_wait = GLANCE if me != null and me.mode != Commander.Mode.TABLE else float(how.pace) * randf_range(0.7, 1.5)
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if me == null:
			# The match refuses this until its player is in, and once the seat is taken.
			Simulated.send_command(director.add_bot, [how.stray])
		elif MatchDirector.winner == 0:
			if _match != director:
				_match = director
				knowledge = BotKnowledge.new()
				army = BotArmy.new()
				strategist = BotStrategist.new()
				_burst_at = -100.0
				_minds = {}
			knowledge.delay = how.delay
			army.fear = how.fear
			knowledge.look(me)
			strategist.think(facts(me, director), how)
			says = "bot %s %s, %s, army %s %s" % [how.name, BotStrategist.Temper.keys()[strategist.temper], BotStrategist.Posture.keys()[strategist.posture], BotArmy.State.keys()[army.state], strategist.scores]
			note = says
			var order := think(me, director) if me.mode == Commander.Mode.TABLE else army.lead(me, knowledge)
			if not order.is_empty():
				Simulated.send_command(order[0], order[1])
				_look_at(me, order[1])


# It watches the table as a player does: an enemy it knows of, or one of its own at work, a moment each.
func _glance(delta: float) -> void:
	_look_left -= delta
	var me := side(seat)
	if _look_left > 0.0 or me == null or me.mode != Commander.Mode.TABLE:
		return
	var sights: Array = knowledge.near(Vector3.ZERO, 1000.0).map(func(foe: Node3D) -> Vector3: return knowledge.last(foe))
	if sights.is_empty() or randf() < 0.5:
		sights = soldiers(me).map(func(one: Soldier) -> Vector3: return one.position) + workers(me).map(func(one: Worker) -> Vector3: return one.position)
	if not sights.is_empty():
		_look_at(me, [sights.pick_random()])


# At what it gives an order about, too.
func _look_at(me: Commander, about: Array) -> void:
	for thing: Variant in about:
		if thing is Node3D or thing is Vector3:
			Simulated.send_command(me.gaze, [thing if thing is Vector3 else (thing as Node3D).position])
			_look_left = randf_range(0.8, 3.5)


# The bot's commander, or null.
static func side(slot := -1) -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.bot_of != 0 and (slot < 0 or commander.slot == slot):
			return commander
	return null


# The next order as [command, values], or [] when all is well. A fight is as quick as it notices the enemy. Everything else, like a
# bridge that broke or a forge that ran empty, takes a moment to come to its mind, and once it has, the orders for it follow each other.
func think(me: Commander, director: MatchDirector) -> Array:
	for part: Callable in [_recall, _man_line, _defend, _operate, _haul, _put_to_work, _pipe, _bridge, _train, _dig, _clear_sky, _attack, _siege, _steam, _hunt, _line_up]:
		var order: Array = part.call(me, director)
		var kind := part.get_method()
		if order.is_empty():
			_minds.erase(kind)
			continue
		if not part in [_recall, _man_line, _defend, _clear_sky, _attack, _hunt]:
			var thinks: Vector2 = LEVELS[level if skill < 0 else skill].thinks
			if Match.time < float(_minds.get_or_add(kind, Match.time + randf_range(thinks.x, thinks.y))):
				continue
		return order
	return []


# Whether it can pick this one out from its seat. A player cannot give a new order to a unit in thick cloud or fog either.
func _shown(one: Node3D) -> bool:
	return not side(seat).in_fog(one)


# All the strategist goes by: plain words and numbers, and nothing the bot may not know.
func facts(me: Commander, director: MatchDirector) -> Dictionary:
	var known := knowledge.near(Vector3.ZERO, 1000.0)
	var near := _threats(me)
	var guns := soldiers(me).size()
	var enemy := BotArmy.heart(1 - me.slot)
	var own := BotArmy.heart(me.slot)
	var hidden := 0
	for soldier in soldiers(me):
		hidden += 1 if me.in_fog(soldier) else 0
	return {
		"time": int(Match.time),
		"metal": int(director.metal_bank.get(me.slot, 0)),
		"arms": int(director.arms_bank.get(me.slot, 0)),
		"hands": workers(me).size() - 1,
		"guns": guns,
		"far": _is_far(me, _metal(me)),
		"foes": known.filter(func(foe: Node3D) -> bool: return foe is Soldier).size(),
		"prey": known.filter(func(foe: Node3D) -> bool: return foe is Worker).size(),
		"near": near.size(),
		"alarm": near.size() > _guards(me).size(),
		"fog": float(hidden) / maxf(guns, 1.0),
		"failed": army.failed,
		"bridge": army.way_over() != null,
		"launcher": director.built_mlrs(me.slot) != null,
		"enemy_launcher": knowledge.launcher() != null,
		"glass": own.glass_hp if own != null else 0,
		"left": int(director.time_left),
		"ahead": (own.hp + own.glass_hp if own != null else 0) - (enemy.hp + enemy.glass_hp if enemy != null else 0),
		"enemy_glass": enemy.glass_hp if enemy != null else 0,
	}


# Enemies on foot that it sees near anything it has to keep.
func _threats(me: Commander) -> Array:
	var foes := knowledge.near(me.base_position(), GUARD)
	for kind: Script in [Mlrs, Pipe]:
		for work: Node3D in Simulated.find_all(kind):
			if work.slot == me.slot and work.built():
				for foe: Node3D in knowledge.near(work.position, GUARD_WORK):
					if not foe in foes:
						foes.append(foe)
	return foes.filter(func(foe: Node3D) -> bool: return not foe is Humvee and knowledge.sees(foe))


# An attack order follows its target anywhere. This calls back a guard that is led too far off, and anyone who fights against the odds.
func _recall(me: Commander, _director: MatchDirector) -> Array:
	var all := _guards(me)
	for i in all.size():
		var one := all[i]
		if one.duty != Soldier.Duty.ATTACK or one.flat(me.base_position()) <= CLOSE or not _shown(one):
			continue
		var hunts := one in _hunters
		var foes := knowledge.near(one.position, AROUND).filter(func(foe: Node3D) -> bool: return foe is Soldier)
		var mates := all.filter(func(other: Soldier) -> bool: return other.flat(one.position) <= AROUND)
		if BotKnowledge.strength(foes) > BotKnowledge.strength(mates) or not hunts and one.flat(me.base_position()) > LEASH and _threats(me).is_empty():
			_hunters.erase(one)
			return [me.send_move, [one, place(me, i)]]
	return []


# Into the fittest guard at the base, to shoot as far and as fast as a player does.
func _man_line(me: Commander, _director: MatchDirector) -> Array:
	if not LEVELS[level if skill < 0 else skill].digs or army.state in [BotArmy.State.GATHER, BotArmy.State.RAID] or me.cut_left > 0.0:
		return []
	if not _threats(me).any(func(foe: Node3D) -> bool: return foe is Soldier and foe.position.distance_to(me.base_position()) <= MANNED):
		return []
	var best: Soldier = null
	for one in _guards(me):
		if one.rounds > 0 and one.belt <= 0.0 and one.flat(me.base_position()) <= CLOSE and not me.in_fog(one) and (best == null or one.rounds * one.hp > best.rounds * best.hp):
			best = one
	return [] if best == null else army.guard(me, best, place(me, 0))


# Trenches along its line, dug out of metal it can spare.
func _dig(me: Commander, director: MatchDirector) -> Array:
	var mine := Simulated.find_all(Trench).filter(func(one: Trench) -> bool: return one.slot == me.slot)
	if mine.any(func(one: Trench) -> bool: return not one.built()):
		return _builder(me, "T", BUILDERS)
	if not mine.is_empty() or not LEVELS[level if skill < 0 else skill].digs or soldiers(me).size() < DIG_GUNS:
		return []
	if int(director.metal_bank.get(me.slot, 0)) < (DIG_LEAST if strategist.posture == BotStrategist.Posture.DEFEND else DIG_METAL):
		return []
	var from := place(me, 0) * Vector3(1.0, 0.0, 0.0) - Vector3(0.0, 0.0, DUG)
	var to := from + Vector3(0.0, 0.0, DUG * 2.0)
	var fits := director.trench_run(me.slot, from, to).any(func(spot: Vector3) -> bool: return director.trench_error(me.slot, spot, director.trench_facing(from, to)) == "")
	return [me.order_trench, [from, to]] if fits else []


# Whether this spot is in a trench of its own that is dug.
func _dug(me: Commander, at: Vector3) -> bool:
	return Simulated.find_all(Trench).any(func(one: Trench) -> bool: return one.slot == me.slot and one.built() and one.middle(at).distance_to(at) < 1.0)


func _defend(me: Commander, _director: MatchDirector) -> Array:
	var foes := _threats(me)
	# The army comes home when those who stayed are too few.
	if army.state == BotArmy.State.GATHER and foes.size() > _guards(me).size():
		army.go_home()
	# Too few to go out and meet them: hold the line by the base, where new ones join.
	# From trenches it never does.
	if _dug(me, place(me, 0)) or BotKnowledge.strength(_guards(me)) < BotKnowledge.strength(foes):
		foes = foes.filter(func(foe: Node3D) -> bool: return foe.position.distance_to(me.base_position()) <= CLOSE)
	if foes.is_empty():
		return []
	for soldier in _guards(me):
		# One without rounds fetches some by itself.
		if soldier.rounds <= 0 or soldier.duty == Soldier.Duty.MOVE and soldier.flat(me.base_position()) > CLOSE or soldier.board_for != null or soldier.duty == Soldier.Duty.ATTACK and soldier.prey_alive() or not _shown(soldier):
			continue
		foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return soldier.flat(a.position) < soldier.flat(b.position))
		return [me.send_attack if foes[0] is Soldier else me.send_attack_worker, [soldier, foes[0]]]
	return []


# Keeps somebody at the forge. The last worker leaves it to mine when the bank is empty, and comes back for the next unit.
func _operate(me: Commander, director: MatchDirector) -> Array:
	var hands := workers(me).filter(func(worker: Worker) -> bool: return worker.belt <= 0.0 and worker.ride == null)
	var broke := int(director.metal_bank.get(me.slot, 0)) < 1
	if not workers(me).is_empty():
		_clerk = null
	for worker: Worker in hands:
		if worker.task == "F":
			return [me.send_rest, [worker]] if broke and hands.size() == 1 and _shown(worker) else []
	if hands.is_empty() and workers(me).is_empty():
		return _send_clerk(me)
	if hands.is_empty() or broke and hands.size() == 1:
		return []
	hands = hands.filter(_shown)
	if hands.is_empty():
		return []
	hands.sort_custom(func(a: Worker, b: Worker) -> bool: return a.flat(Rules.post(me.slot)) < b.flat(Rules.post(me.slot)))
	return [me.send_operate, [hands[0]]]


func _send_clerk(me: Commander) -> Array:
	var post := Rules.post(me.slot)
	if not is_instance_valid(_clerk) or _clerk.hp <= 0:
		var free := _guards(me).filter(func(one: Soldier) -> bool: return one.belt <= 0.0 and one.board_for == null and _shown(one))
		if free.is_empty():
			return []
		free.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.flat(post) < b.flat(post))
		_clerk = free[0]
	return [me.send_move, [_clerk, post]] if _clerk.duty == Soldier.Duty.HOLD and not _clerk.operates() and _shown(_clerk) else []


func _put_to_work(me: Commander, _director: MatchDirector) -> Array:
	for worker in workers(me):
		if not worker.idle() or worker.belt > 0.0 or worker.board_for != null or not _shown(worker):
			continue
		var best := _metal(me, worker)
		if best != null:
			return [me.send_mine, [worker, best]]
	return []


# The nearest metal to its base with no enemy soldier about, for this worker or for anybody who stays on this side of the river.
func _metal(me: Commander, worker: Worker = null) -> Deposit:
	var best: Deposit = null
	var least := 10000.0
	for deposit: Deposit in Simulated.find_all(Deposit):
		var there := worker.can_reach(deposit.position) if worker != null else (Rules.bank(deposit.position) >= 0.0) == (me.slot == 0)
		if deposit.remaining <= 0 or not there or knowledge.near(deposit.position, DANGER).any(func(foe: Node3D) -> bool: return foe is Soldier):
			continue
		var crew := 0 if worker == null else workers(me).filter(func(other: Worker) -> bool: return other.ore == deposit).size()
		var far := deposit.position.distance_to(me.base_position()) + (1000.0 if crew >= CREW else 0.0)
		if far < least:
			least = far
			best = deposit
	return best


func _is_far(me: Commander, metal: Deposit) -> bool:
	return metal != null and metal.position.distance_to(me.base_position()) > HAUL_FROM


# Metal that is far off comes home by humvee: a soldier for the wheel, then workers, then off to the metal.
func _haul(me: Commander, _director: MatchDirector) -> Array:
	for ride: Humvee in Simulated.find_all(Humvee):
		if ride is Mlrs or ride.slot != me.slot or ride.hp <= 0 or ride.belt > 0.0 or ride.rolls:
			continue
		var crew := workers(me).filter(func(one: Worker) -> bool: return one.ride == ride or one.truck == ride or one.board_for == ride)
		if ride.serves != null:
			# It brings arms now, and has no use for them.
			return [me.send_leave_ride, [ride]] if not crew.is_empty() and _shown(ride) else []
		var metal := _metal(me)
		if not _is_far(me, metal) or ride.haul != Vector3.ZERO:
			return []
		if ride.driver == null:
			var free := _guards(me).filter(func(one: Soldier) -> bool: return one.duty == Soldier.Duty.HOLD and one.belt <= 0.0 and one.board_for == null and _shown(one))
			if free.is_empty() or ride.coming() > 0:
				return []
			free.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.flat(ride.position) < b.flat(ride.position))
			return [me.send_board, [free[0], ride]]
		var hands := workers(me).filter(func(one: Worker) -> bool: return not one in crew and one.belt <= 0.0 and one.carry_metal == 0 and (one.task == "O" or one.idle()) and _shown(one))
		if crew.size() < HAULERS and not hands.is_empty():
			hands.sort_custom(func(a: Worker, b: Worker) -> bool: return a.flat(ride.position) < b.flat(ride.position))
			return [me.send_board_worker, [hands[0], ride]]
		if not crew.is_empty() and ride.duty == Humvee.Duty.HOLD and _shown(ride):
			return [Callable(me, "send_drive"), [ride, metal.position]]
		return []
	return []


# A way over the river, once there are soldiers to use it. Anybody's bridge will do.
func _bridge(me: Commander, director: MatchDirector) -> Array:
	var plan: Bridge = null
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built():
			return []
		if bridge.slot == me.slot:
			plan = bridge
	if soldiers(me).size() < 3:
		return []
	if plan == null:
		var spots := CROSSINGS.filter(func(z: float) -> bool: return director.plan_error(me.slot, "B", Vector3(0.0, 0.0, z)) == "")
		return [] if spots.is_empty() else [me.order_plan, ["B", Vector3(0.0, 0.0, spots.pick_random())]]
	return _builder(me, "B", BUILDERS)


# Sends the next worker to this kind of work, until so many are at it.
func _builder(me: Commander, kind: String, most: int) -> Array:
	var hands := workers(me)
	if hands.filter(func(worker: Worker) -> bool: return worker.task == kind).size() >= most:
		return []
	for worker in hands:
		if (worker.task == "O" or worker.task == "") and worker.belt <= 0.0 and worker.ride == null and _shown(worker):
			return [me.send_build, [worker, kind]]
	return []


# A rocket into the clouds that hide its raid.
func _clear_sky(me: Commander, director: MatchDirector) -> Array:
	var plan := director.built_mlrs(me.slot)
	var at := _overcast(me, plan)
	if at == Vector3.INF or plan.due > 0 or Match.time - _burst_at < BURST_GAP:
		return []
	if not plan.high:
		return [me.send_fuse, [plan, true]]
	if not plan.aimed or Vector2(plan.aim.x - at.x, plan.aim.z - at.z).length() > 6.0:
		return [me.order_aim, [at]]
	_burst_at = Match.time
	return [me.send_fire, [plan, false]]


# Where its launcher has to open the sky, or INF.
func _overcast(me: Commander, plan: Mlrs) -> Vector3:
	if plan == null or plan.driver == null or not plan.rooted() or plan.left <= 0 and plan.arms < Rules.ROCKET_ARMS:
		return Vector3.INF
	var at := army.hidden(me)
	return at if at != Vector3.INF and plan.in_range(at) else Vector3.INF


# Burns oil at a pond when the wind will take the steam between its launcher and the other player, and not in its own way.
func _steam(me: Commander, director: MatchDirector) -> Array:
	for worker in workers(me):
		if worker.task == "S":
			# One can, and then back to the metal.
			return [me.send_rest, [worker]] if worker.loads > 0 and worker.job != Worker.Job.BOIL and _shown(worker) else []
	var plan := director.built_mlrs(me.slot)
	if not LEVELS[level if skill < 0 else skill].digs or plan == null or not plan.rooted() or int(director.oil_bank.get(me.slot, 0)) < Rules.CAN:
		return []
	var hands := workers(me).filter(func(one: Worker) -> bool: return one.task == "O" and one.belt <= 0.0 and one.carry_metal == 0 and _shown(one))
	if hands.size() < 2:
		return []
	var air: Air = Simulated.find_all(Air)[0]
	for spot in Air.pond_spots():
		var pond := Vector3(spot.x if me.slot == 0 else -spot.x, 0.0, spot.z)
		if air.brim(Air.pond_near(pond)) > 0.5 and _shades(air, pond, plan.position, me.slot):
			hands.sort_custom(func(a: Worker, b: Worker) -> bool: return a.flat(pond) < b.flat(pond))
			return [me.send_boil, [hands[0], pond]]
	return []


# Whether a cloud from this pond comes between a spot and the enemy's seat, but not between it and the own one.
static func _shades(air: Air, pond: Vector3, spot: Vector3, slot: int) -> bool:
	var theirs := FocusHead.seat(1 - slot)
	var ours := FocusHead.seat(slot)
	theirs = spot.lerp(theirs, Rules.ROCKET_HIGH / theirs.y) * Vector3(1.0, 0.0, 1.0)
	ours = spot.lerp(ours, Rules.ROCKET_HIGH / ours.y) * Vector3(1.0, 0.0, 1.0)
	var at := pond
	var after := 0.0
	while after < STEAM_TO:
		var push := air.wind(at)
		at += Vector3(push.x, 0.0, push.y) * 2.0
		after += 2.0
		if after >= STEAM_FROM and at.distance_to(theirs) < STEAM_NEAR and at.distance_to(ours) > STEAM_CLEAR:
			return true
	return false


func _attack(me: Commander, _director: MatchDirector) -> Array:
	return army.order(me, knowledge, soldiers(me), strategist.posture == BotStrategist.Posture.RAID)


# The launcher: built by the river, crewed, aimed at the heart, and fed by a humvee. It drives home while enemies are on it.
# send_drive() is named by text for the reason told at BotArmy.lead().
func _siege(me: Commander, director: MatchDirector) -> Array:
	var target := BotArmy.heart(1 - me.slot)
	var plan: Mlrs = null
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == me.slot and (mlrs.hp > 0 or not mlrs.built()):
			plan = mlrs
	if plan == null or not plan.built():
		if strategist.posture != BotStrategist.Posture.SIEGE:
			return []
		if plan != null:
			return _builder(me, "M", BUILDERS)
		var spot := _launch_spot(me, director, target)
		return [] if spot == Vector3.ZERO else [me.order_plan, ["M", spot]]
	var free := _guards(me).filter(func(one: Soldier) -> bool: return one.duty == Soldier.Duty.HOLD and one.belt <= 0.0 and _shown(one))
	var called := soldiers(me).filter(func(one: Soldier) -> bool: return one.board_for != null).size()
	var home := shelter(me)
	var foes := knowledge.near(plan.position, GUARD_WORK).filter(func(foe: Node3D) -> bool: return foe is Soldier)
	var mates := _guards(me).filter(func(one: Soldier) -> bool: return one.flat(plan.position) <= GUARD_WORK)
	if plan.driver != null and BotKnowledge.strength(foes) > BotKnowledge.strength(mates):
		return [Callable(me, "send_drive"), [plan, home]] if plan.duty != Humvee.Duty.MOVE and plan.flat(home) > 4.0 and _shown(plan) else []
	if plan.in_range(target.position):
		if plan.driver == null and called == 0 and not free.is_empty() or plan.driver != null and not plan.rooted() and plan.duty == Humvee.Duty.HOLD:
			return [me.order_aim, [target.position]]
		# The clouds first, then the heart again.
		if _overcast(me, plan) != Vector3.INF:
			return []
		if plan.driver != null and plan.high:
			return [me.send_fuse, [plan, false]]
		if plan.driver != null and plan.rooted() and plan.due == 0 and plan.aim.distance_to(target.position) > 5.0:
			return [me.order_aim, [target.position]]
		# All at once is more than the dome can take. The last few go too when no more are coming.
		if plan.can_fire() and plan.due == 0 and (plan.left >= Rules.SALVO or plan.left > 0 and plan.arms < Rules.ROCKET_ARMS):
			return [me.send_fire, [plan, true]]
	elif plan.driver == null:
		if called == 0 and not free.is_empty():
			return [me.send_board, [free[0], plan]]
	elif foes.is_empty() and plan.duty == Humvee.Duty.HOLD and _shown(plan):
		var spot := _launch_spot(me, director, target)
		if spot != Vector3.ZERO:
			return [Callable(me, "send_drive"), [plan, spot]]
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee is Mlrs or humvee.slot != me.slot or humvee.hp <= 0 or humvee.belt > 0.0:
			continue
		if humvee.driver == null:
			if called == 0 and not free.is_empty():
				return [me.send_board, [free[0], humvee]]
		elif humvee.serves != plan and plan.rooted() and _shown(humvee):
			return [Callable(me, "send_drive"), [humvee, plan.position]]
	return []


# Where its launcher goes when it is in danger: in front of the line of its guards, as those would stand in its way.
func shelter(me: Commander) -> Vector3:
	return me.base_position() + Vector3(-SHELTER if me.slot == 0 else SHELTER, 0.0, 0.0)


# In reach of the heart, with the fewest enemies about. Zero when there is no room.
func _launch_spot(me: Commander, director: MatchDirector, target: Heart) -> Vector3:
	var hand := 1.0 if me.slot == 0 else -1.0
	var best := Vector3.ZERO
	var least := 1000
	for far in LAUNCH:
		for z in CROSSINGS:
			# The river bends the other way for the other side, so that one looks from the other end.
			var spot := Vector3(Rules.river_x(z * hand) + far * hand, 0.0, z * hand)
			# Its own launcher does not stand in its way when it only drives there.
			var why := director.plan_error(me.slot, "M", spot)
			if (why != "" and why != "One MLRS a side") or director.mlrs_blocked(spot) or spot.distance_to(target.position) > Rules.MLRS_RANGE - 3.0:
				continue
			var foes := knowledge.near(spot, 50.0).size()
			if foes < least:
				least = foes
				best = spot
	return best


# Oil makes units and arms quicker. A torn pipe is patched whatever the plan is.
func _pipe(me: Commander, director: MatchDirector) -> Array:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == me.slot:
			return _builder(me, "P", 1) if pipe.needs() else []
	if not strategist.pipe:
		return []
	var spots := CROSSINGS.filter(func(z: float) -> bool: return director.plan_error(me.slot, "P", Vector3(Rules.river_x(z) + (9.0 if me.slot == 0 else -9.0), 0.0, z)) == "")
	if spots.is_empty():
		return []
	var z: float = spots.pick_random()
	return [me.order_plan, ["P", Vector3(Rules.river_x(z) + (9.0 if me.slot == 0 else -9.0), 0.0, z)]]


# A few soldiers go after enemies it sees anywhere, workers first.
func _hunt(me: Commander, _director: MatchDirector) -> Array:
	var how := LEVELS[level if skill < 0 else skill]
	if army.way_over() == null or strategist.posture != BotStrategist.Posture.PRESS and not (how.hunts and strategist.posture == BotStrategist.Posture.RAID and army.state != BotArmy.State.HOME):
		return []
	var free := _guards(me).filter(func(one: Soldier) -> bool: return one.duty == Soldier.Duty.HOLD and one.belt <= 0.0 and one.rounds > Rules.ROUNDS / 2 and _shown(one))
	var out := _guards(me).filter(func(one: Soldier) -> bool: return one.duty == Soldier.Duty.ATTACK).size()
	var lair := BotArmy.heart(1 - me.slot).position
	var known := knowledge.near(Vector3.ZERO, 1000.0)
	var foes := known.filter(func(foe: Node3D) -> bool: return not foe is Humvee and knowledge.sees(foe) and foe.position.distance_to(lair) > LAIR)
	# Only from strength. Otherwise they die one after the other.
	if BotKnowledge.strength(free) < BotKnowledge.strength(foes):
		return []
	if out >= HUNTERS or free.size() < 2 or foes.is_empty():
		return []
	var one: Soldier = free[0]
	foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return one.flat(a.position) + (60.0 if a is Soldier else 0.0) < one.flat(b.position) + (60.0 if b is Soldier else 0.0))
	_hunters = _hunters.filter(func(other: Variant) -> bool: return is_instance_valid(other) and (other as Soldier).duty == Soldier.Duty.ATTACK)
	_hunters.append(one)
	return [me.send_attack if foes[0] is Soldier else me.send_attack_worker, [one, foes[0]]]


# One unit at a time, so what it makes always fits what it lacks now.
func _train(me: Commander, director: MatchDirector) -> Array:
	# With metal for it the next one waits its turn, so the forge does not stand still until this comes to mind again.
	var queue := str(director.forge_queue.get(me.slot, ""))
	if queue.length() > (1 if int(director.metal_bank.get(me.slot, 0)) > 3 else 0) or not director.machines_up(me.slot):
		return []
	# The operator mines nothing.
	var hands := workers(me).size() - 1 + queue.count("W")
	var guns := soldiers(me).size() + queue.count("S")
	var kind := ""
	if hands < 2:
		kind = "W"
	# It is worth more than another worker on foot.
	elif Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return one.slot == me.slot and not one is Mlrs).size() + queue.count("H") < strategist.humvees:
		kind = "H"
	elif hands < strategist.workers and guns >= hands:
		kind = "W"
	elif not "A" in queue and int(director.arms_bank.get(me.slot, 0)) < (ARMS_SIEGE if strategist.posture == BotStrategist.Posture.SIEGE and facts(me, director).launcher else ARMS_LOW):
		kind = "A"
	elif guns < strategist.soldiers:
		kind = "S"
	return [] if kind == "" else [me.order_unit, [kind]]


# Those with nothing to do stand in a line between the base and the river.
func _line_up(me: Commander, _director: MatchDirector) -> Array:
	var all := _guards(me)
	for i in all.size():
		var post := place(me, i)
		if all[i].duty == Soldier.Duty.HOLD and all[i].board_for == null and all[i].belt <= 0.0 and all[i].flat(post) > (1.5 if _dug(me, post) else STRAY) and _shown(all[i]):
			return [me.send_move, [all[i], post]]
	return []


# The middle of the line first, then outward on both sides.
func place(me: Commander, i: int) -> Vector3:
	var hand := 1.0 if i % 2 == 0 else -1.0
	return me.base_position() + Vector3(-LINE if me.slot == 0 else LINE, 0.0, hand * LINE_GAP * (i / 2 + 0.5))


# Its soldiers that are not away with the army.
func _guards(me: Commander) -> Array[Soldier]:
	return soldiers(me).filter(func(one: Soldier) -> bool: return not army.has(one))


# Those it can order now, always in the same order.
func soldiers(me: Commander) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == me.slot and soldier.hp > 0 and soldier.ride == null and not is_same(soldier, _clerk):
			out.append(soldier)
	return out


func workers(me: Commander) -> Array[Worker]:
	var out: Array[Worker] = []
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == me.slot and worker.hp > 0:
			out.append(worker)
	return out
