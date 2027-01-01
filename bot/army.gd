class_name BotArmy
extends RefCounted

# The bot's raid on the enemy heart. Soldiers gather at a bridge, the bot steps into one of them and calls the rest to follow,
# and they walk to where the heart is in range. Ordered soldiers never shoot at a heart, only a possessed one and its squad do.

# GUARD is no raid: the bot is in a soldier on its own line.
enum State { HOME, GATHER, RAID, GUARD }

# The first raid takes this many, and each that fails makes the next one larger. Some stay home.
const FIRST := 4
const MOST := 6
const GUARDS := 1
# Rounds each has to have when it sets out, and what the army needs together to go on.
const FULL := 12
const ENOUGH := 6
# How far from the bridge they gather, and how near counts as there.
const CAMP := 20.0
const THERE := 9.0
# It waits this long for stragglers, and for clouds to pass.
const PATIENCE := 90.0
# Places to shoot at the heart from, seen from the heart: toward the river, and along it. The best comes first.
const NEAR: Array[float] = [28.0, 24.0, 32.0]
const ASIDE: Array[float] = [14.0, -14.0, 7.0, -7.0, 20.0, -20.0, 0.0]
# It aims this high on the case, over the machines and most of the ground.
const AIM_Y := 8.0
# How near it goes to a heart that it does not see. From there it can hardly miss.
const BLIND := 17.0
# How near an enemy has to be before it stops to fight. Farther off most rounds miss, and it would reach the heart with none left.
const FIGHT := 14.0
# How far off it shoots at a launcher.
const REACH := 26.0
# Who is this near the leader goes along to the wall of the heart. The leader waits so many seconds there for them.
const ALONG := 25.0
const WAIT := 5.0
# On guard it looks out for enemies this near its base, goes after those that got this near, and leaves the soldier once none
# has shown for so many seconds.
const WATCH := 75.0
const INSIDE := 48.0
const CALM := 4.0

var state := State.HOME
var need := FIRST
var failed := 0
# It turns back when the enemy in sight is this many times stronger. The level sets it.
var fear := 2.0
# Its soldiers. Some may be dead already.
var _squad: Array = []
var _since := 0.0
# Where this raid shoots from.
var _stand := Vector3.ZERO
# When its leader got to the wall of the heart, to plant charges.
var _at_wall := 0.0


func has(soldier: Soldier) -> bool:
	return state != State.HOME and soldier in _squad


func go_home() -> void:
	state = State.HOME
	_squad = []


# The next order from the table, or []. A raid under way goes on, but a new one starts only when it may.
func order(me: Commander, knowledge: BotKnowledge, all: Array[Soldier], may_start: bool) -> Array:
	_squad = _squad.filter(func(one: Variant) -> bool: return is_instance_valid(one) and (one as Soldier).hp > 0)
	var bridge := way_over()
	# Back at the table, the watch is over.
	if bridge == null or state == State.GUARD:
		go_home()
		return []
	match state:
		State.HOME:
			if may_start:
				_call_up(me, knowledge, all)
			return []
		State.GATHER:
			return _gather(me, bridge)
	return _go_on(me, knowledge)


func _call_up(me: Commander, knowledge: BotKnowledge, all: Array[Soldier]) -> void:
	var enemy := heart(1 - me.slot)
	# A heart without its glass is dying. Then it is enough to hold on.
	if enemy == null or enemy.glass_hp <= 0:
		return
	# With its own glass gone it has nothing left to guard.
	var last := heart(me.slot).glass_hp <= 0
	var fit := all.filter(func(one: Soldier) -> bool: return one.rounds >= FULL and one.belt <= 0.0 and one.duty == Soldier.Duty.HOLD)
	if fit.size() < (1 if last else need + GUARDS):
		return
	fit.resize(fit.size() if last else fit.size() - GUARDS)
	# It waits for more, but never for ever.
	if not last and fit.size() < MOST and BotKnowledge.strength(fit) < BotKnowledge.strength(knowledge.near(enemy.position, 60.0)):
		return
	_squad = fit
	_enter(State.GATHER)


func _gather(me: Commander, bridge: Bridge) -> Array:
	var camp := bridge.position + Vector3(CAMP if me.slot == 0 else -CAMP, 0.0, 0.0)
	var there := 0
	for i in _squad.size():
		var one := _squad[i] as Soldier
		if one.flat(camp) <= THERE:
			there += 1
		elif me.in_fog(one):
			# Nobody can pick it out up there. It counts as late.
			continue
		elif one.duty != Soldier.Duty.MOVE or one.flat(camp) > THERE and Vector2(one.goal.x - camp.x, one.goal.z - camp.z).length() > THERE:
			return [me.send_move, [one, camp + Vector3(0.0, 0.0, (i - (_squad.size() - 1) * 0.5) * 2.0)]]
	var late := Match.time - _since > PATIENCE
	if _squad.size() < 2 and heart(me.slot).glass_hp > 0 or late and there < 2:
		fail()
		return []
	if there < _squad.size() and not late:
		return []
	return _step_in(me)


# At the table in the middle of a raid: the body died, ran out of rounds, or lost its signal.
func _go_on(me: Commander, knowledge: BotKnowledge) -> Array:
	var rounds := 0
	for one: Soldier in _squad:
		rounds += one.rounds
	if rounds < ENOUGH or Match.time - _since > PATIENCE or _outmatched(knowledge):
		fail()
		return []
	return _step_in(me)


# Where its raid stands while clouds hide all of it, so it cannot step into anyone. INF when nothing is in the way.
func hidden(me: Commander) -> Vector3:
	var bridge := way_over()
	if bridge == null or not state in [State.GATHER, State.RAID]:
		return Vector3.INF
	var camp := bridge.position + Vector3(CAMP if me.slot == 0 else -CAMP, 0.0, 0.0)
	var fit := _squad.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.hp > 0 and one.rounds > 0 and one.ride == null)
	if fit.is_empty() or fit.any(func(one: Soldier) -> bool: return not me.in_fog(one) or state == State.GATHER and one.flat(camp) > THERE):
		return Vector3.INF
	return fit[0].position


func _step_in(me: Commander) -> Array:
	var best: Soldier = null
	for one: Soldier in _squad:
		if one.rounds > 0 and one.ride == null and not me.in_fog(one) and (best == null or one.rounds * one.hp > best.rounds * best.hp):
			best = one
	# In thick cloud it waits.
	if best == null or me.cut_left > 0.0:
		return []
	_enter(State.RAID)
	_stand = stand_at(heart(1 - me.slot))
	return [me.take_unit, [best]]


# From inside a soldier: where it goes and what it shoots at. steer() is named by text, because the checker of the match code takes
# a plain mention of it for a call.
func lead(me: Commander, knowledge: BotKnowledge) -> Array:
	var body := me.possessed
	if me.mode != Commander.Mode.POSSESSED or not is_instance_valid(body):
		return []
	if state == State.GUARD:
		return _hold(me, knowledge, body)
	# The clock runs only while it is at the table.
	_since = Match.time
	_squad = _squad.filter(func(one: Variant) -> bool: return is_instance_valid(one) and (one as Soldier).hp > 0)
	var carriers := _squad.filter(func(one: Soldier) -> bool: return one.charge and one.ride == null and (one == body or one.leader == body and body.flat(one.position) <= ALONG))
	if body.rounds <= 0 and carriers.is_empty() or _outmatched(knowledge):
		return [me.step_out, []]
	# At the heart only those that can shoot back matter. Workers are not worth the rounds.
	var foes := knowledge.near(body.position, FIGHT).filter(func(foe: Node3D) -> bool: return foe is Soldier and knowledge.sees(foe))
	if not foes.is_empty():
		foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return body.flat(a.position) < body.flat(b.position))
		return [Callable(me, "steer"), [body.position, _aim(foes[0]), true]]
	# A launcher first: it would break the glass at home meanwhile.
	var launcher := knowledge.launcher()
	# One that is gone from where it stood is let be.
	if launcher != null and (knowledge.sees(launcher) or body.flat(knowledge.last(launcher)) > 10.0):
		var at := knowledge.last(launcher)
		return [Callable(me, "steer"), [at, at + Vector3(0.0, 1.0, 0.0), body.flat(at) <= REACH and knowledge.sees(launcher)]]
	var target := heart(1 - me.slot)
	var at := target.position + Vector3(0.0, AIM_Y, 0.0)
	# Charges first. All get away from the fuses by themselves, and shoot from farther off after the blast.
	if not carriers.is_empty() and target.glass_hp > 0:
		# Far enough from the corner that those beside it have the wall before them too.
		var wall := target.position + Vector3((Rules.PLINTH.x + 1.5) * signf(_stand.x - target.position.x), 0.0, clampf(_stand.z - target.position.z, -7.0, 7.0))
		var close := me.planters()
		if body.flat(wall) > 2.0:
			_at_wall = Match.time
			return [Callable(me, "steer"), [wall, at, false]]
		if close.size() < carriers.size() and Match.time - _at_wall < WAIT:
			return [Callable(me, "steer"), [body.position, at, false]]
		if not close.is_empty():
			return [Callable(me, "plant"), []]
	if body.flat(_stand) > 2.0 and body.flat(target.position) > _stand.distance_to(target.position):
		return [Callable(me, "steer"), [_stand, at, false]]
	# In cloud or fog it goes nearer, until the heart shows.
	var near := target.position + (_stand - target.position).normalized() * BLIND
	var shows := body.flat(near) <= 2.0
	for air: Air in Simulated.find_all(Air):
		shows = shows or air.depth(body.position + Vector3(0.0, Rules.EYE_H, 0.0), at) < Air.HIDES
	return [Callable(me, "steer"), [body.position if shows else near, at, shows]]


# Steps into this soldier to hold the line at this spot. Those near it follow, and shoot what it hits, as far as a player can.
func guard(me: Commander, soldier: Soldier, post: Vector3) -> Array:
	_squad = []
	_enter(State.GUARD)
	_stand = post
	return [me.take_unit, [soldier]]


func _hold(me: Commander, knowledge: BotKnowledge, body: Soldier) -> Array:
	var foes := knowledge.near(me.base_position(), WATCH).filter(func(foe: Node3D) -> bool: return foe is Soldier)
	foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return body.flat(knowledge.last(a)) < body.flat(knowledge.last(b)))
	var shown := foes.filter(func(foe: Node3D) -> bool: return knowledge.sees(foe) and body.flat(foe.position) <= Rules.AI_REACH)
	var close := foes.filter(func(foe: Node3D) -> bool: return knowledge.last(foe).distance_to(me.base_position()) <= INSIDE)
	if not shown.is_empty() or not close.is_empty():
		_since = Match.time
	if body.rounds <= 0 or Match.time - _since > CALM:
		return [me.step_out, []]
	if not shown.is_empty():
		# From far off it would only waste its rounds, so it goes nearer first.
		var near := body.flat(shown[0].position) <= FIGHT
		return [Callable(me, "steer"), [body.position if near else shown[0].position, _aim(shown[0]), near]]
	return [Callable(me, "steer"), [_stand if close.is_empty() else knowledge.last(close[0]), _stand, false]]


# Where to shoot at a soldier: the body, or what shows of one in a trench.
static func _aim(foe: Soldier) -> Vector3:
	return foe.seen_at() + Vector3(0.0, 0.65, 0.0)


# The first place with nothing between it and the case. A hill or a tree there would take every shot.
static func stand_at(target: Heart) -> Vector3:
	var rules: Rules = Simulated.find_all(Rules)[0]
	var side := -1.0 if target.slot == 0 else 1.0
	var first := target.position + Vector3(NEAR[0] * side, 0.0, ASIDE[0])
	for far in NEAR:
		for along in ASIDE:
			var spot := target.position + Vector3(far * side, 0.0, along)
			if _open_shot(rules, spot, target):
				return spot
	return first


static func _open_shot(rules: Rules, spot: Vector3, target: Heart) -> bool:
	# The walk ends beside a spot that is taken, and that one was not looked at.
	if rules.settle(spot).distance_to(spot) > 1.0:
		return false
	var from := Vector3(spot.x, rules.ground(spot) + Rules.EYE_H, spot.z)
	var to := target.position + Vector3(0.0, AIM_Y, 0.0)
	# Up to the near face of the case.
	to = from.lerp(to, 1.0 - Rules.HEART_HALF.x / absf(to.x - from.x))
	if rules.ground_hit(from, to) <= 1.0:
		return false
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if rules.hits_box(from, to, tree.position + Vector3(0.0, Rules.TREE_HALF.y, 0.0), Rules.TREE_HALF):
			return false
	for building: Building in Simulated.find_all(Building):
		if building.blocks_line(from, to, rules):
			return false
	return true


# The raid is off. The next one brings more.
func fail() -> void:
	failed += 1
	need = mini(need + 1, MOST)
	go_home()


func _outmatched(knowledge: BotKnowledge) -> bool:
	if _squad.is_empty():
		return true
	var foes := knowledge.near((_squad[0] as Soldier).position, 45.0)
	return BotKnowledge.strength(foes) > BotKnowledge.strength(_squad) * fear


func _enter(next: State) -> void:
	state = next
	_since = Match.time


# The built bridge nearest its base.
func way_over() -> Bridge:
	var best: Bridge = null
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and (best == null or absf(bridge.position.z) < absf(best.position.z)):
			best = bridge
	return best


static func heart(slot: int) -> Heart:
	for one: Heart in Simulated.find_all(Heart):
		if one.slot == slot:
			return one
	return null
