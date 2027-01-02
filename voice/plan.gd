class_name VoicePlan
extends RefCounted

# Carries out what the model answered: it fills in what has to come first, and sends each order when what it waits for is so on the
# table. Everything goes out as the same commands that a click sends.

class Step:
	var who := ""
	var units: Array = []
	var what := ""
	var thing := ""
	var at := Vector3.ZERO
	var target: Node3D
	var count := 1
	# The one before it that has to be done first, or null.
	var after: Step
	# Seconds since it was sent, or -1.
	var since := -1.0
	var done := false
	# For what shows only for a moment, like a rocket in the air.
	var seen := false

	func line() -> String:
		return "%s: %s%s" % [who, what, " " + thing if thing != "" else ""]


# An order takes this long to be heard at most. Nothing is asked about it before.
const HEARD := 0.7
const STEAM := 8.0
# A step that takes longer than this has failed.
const LONGEST := 150.0
const WITH := ["move to", "cross at", "attack", "blow up", "get in", "mine", "boil", "aim at", "clear sky over", "haul from", "rally at"]
const ALONE := ["hold", "get out", "run forge", "form squad", "supply launcher", "fire one", "fire all", "deploy", "cancel"]
const TRAINS := {"soldier": "S", "worker": "W", "humvee": "H", "arms": "A"}

var steps: Array[Step] = []
# What the units say: {text, good}.
var told: Array[Dictionary] = []


# ---- Reading

# The lines of an answer as [[later, who, what, thing, count]], and what is said.
static func read(answer: String) -> Dictionary:
	var out := {"orders": [], "say": ""}
	for line in answer.split("\n", false):
		if line.begins_with("say: "):
			out.say = line.substr(5).strip_edges()
			continue
		var later := line.begins_with("then ")
		if not later and not line.begins_with("- "):
			continue
		var parts := line.substr(5 if later else 2).split(": ", true, 1)
		if parts.size() != 2:
			continue
		var what := parts[1].strip_edges()
		var thing := ""
		var count := 1
		if what.begins_with("train "):
			count = clampi(int(what.get_slice(" ", 1)), 1, 9)
			thing = what.get_slice(" ", 2)
			what = "train" if TRAINS.has(thing) else ""
		elif what.begins_with("build ") or what.begins_with("plan "):
			thing = what.get_slice(" at ", 1)
			what = what.get_slice(" at ", 0) if VoiceScene.KINDS.has(what.get_slice(" ", 1)) else ""
		elif not what in ALONE:
			var said := what
			what = ""
			for verb: String in WITH:
				if said.begins_with(verb + " "):
					thing = said.substr(verb.length() + 1)
					what = verb
					break
		# The grammar lets nothing else through. This does not rely on it.
		if what != "":
			out.orders.append([later, parts[0], what, thing, count])
	return out


# Adds an answer to what goes on. An order that waits for nothing ends what its units had left to do.
# aimed is the enemy that "this" or "that" means, or null.
func add(answer: Dictionary, scene: VoiceScene, heres: Array = [], aimed: Node3D = null) -> void:
	var fresh: Array[Step] = []
	var here := 0
	for order: Array in answer.orders:
		if order[2] == "cancel":
			if order[1] == "base":
				for i in 8:
					Simulated.send_command(scene.me.cancel_unit, [0])
			else:
				take(scene.who.get(order[1], []))
				_halt(scene.me, scene.who.get(order[1], []))
			continue
		var step := Step.new()
		step.who = order[1]
		step.what = order[2]
		step.thing = order[3]
		step.count = order[4]
		if order[0] and not fresh.is_empty():
			step.after = fresh[-1]
		if order[3] == "here" and not heres.is_empty():
			step.at = heres[mini(here, heres.size() - 1)]
			here += 1
		elif scene.places.has(order[3]):
			step.at = scene.places[order[3]]
		elif scene.foes.has(order[3]):
			step.target = scene.foes[order[3]][0]
			step.at = step.target.position
		elif scene.who.has(order[3]):
			step.target = scene.who[order[3]][0]
			step.at = step.target.position
		if aimed != null and step.what in ["attack", "blow up"]:
			step.what = "attack" if aimed is Soldier or aimed is Worker else "blow up"
			step.target = aimed
			step.at = aimed.position
		step.units = _pick(step, scene, fresh)
		if step.who != "base" and step.units.is_empty():
			_tell("Nobody is free for that", false)
			continue
		if not _prepare(step, scene, fresh):
			continue
		if step.after == null:
			take(step.units)
		fresh.append(step)
	steps.append_array(fresh)
	if answer.say != "":
		_tell(answer.say, true)


# "any" is the fittest and nearest one that no other step of this chain has.
func _pick(step: Step, scene: VoiceScene, fresh: Array[Step]) -> Array:
	var all: Array = scene.who.get(step.who, [])
	# The launcher may be built only in the course of this chain.
	if not step.who.begins_with("any "):
		return all.duplicate()
	return _best(all, step.at, fresh)


func _best(all: Array, at: Vector3, fresh: Array[Step]) -> Array:
	var free := all.filter(func(unit: Node3D) -> bool: return not (fresh + steps).any(func(other: Step) -> bool: return not other.done and other.units.has(unit)))
	if free.is_empty():
		free = all.duplicate()
	free.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _cost(a, at) < _cost(b, at))
	return free.slice(0, 1)


static func _cost(unit: Node3D, at: Vector3) -> float:
	var cost := Rules.apart(unit.position, at)
	if unit is Worker:
		# One that idles first, and the one at the forge last.
		cost += 0.0 if unit.idle() else 300.0 if unit.task == "F" else 60.0
		cost += 200.0 if unit.ride != null else 0.0
	elif unit is Soldier:
		cost += 300.0 if unit.ride != null else 100.0 if unit.duty != Soldier.Duty.HOLD else 0.0
		cost += 40.0 if unit.squad != 0 else 0.0
	elif unit is Humvee:
		cost += 100.0 if unit.driver == null else 0.0
		cost += 50.0 if unit.haul != Vector3.ZERO or unit.serves != null else 0.0
	return cost


# ---- What has to come first

# Puts the steps nobody said before this one. False when it cannot be done at all.
func _prepare(step: Step, scene: VoiceScene, fresh: Array[Step]) -> bool:
	var me := scene.me
	var side := 1.0 if me.slot == 0 else -1.0
	var first: Node3D = null if step.units.is_empty() else step.units[0]
	if step.what.begins_with("build ") or step.what.begins_with("plan "):
		var kind: String = VoiceScene.KINDS[step.what.get_slice(" ", 1)]
		var open := _plan_here(me.slot, kind, step.at)
		if open != null and open.built():
			_tell("That stands already", true)
			return false
		if open == null and kind != "T":
			step.at = _fit(scene, kind, step.at)
			if step.at == Vector3.INF:
				_tell(scene.director.plan_error(me.slot, kind, scene.places.get(step.thing, Vector3.ZERO)), false)
				return false
		if first is Humvee and not first is Mlrs and _riders(first).is_empty() and not fresh.any(func(other: Step) -> bool: return other.what == "get in" and other.target == first):
			_before(step, scene, fresh, "any worker", "get in", first)
	if step.what in ["move to", "cross at", "attack", "blow up", "mine", "haul from"] and first != null:
		_bridge(step, scene, fresh, first)
	if step.what == "cross at":
		step.at = Vector3(Rules.river_x(step.at.z) - side * (Rules.RIVER_HX + 8.0), 0.0, step.at.z)
	elif step.what == "move to" and step.thing.ends_with("crossing"):
		# To a crossing means up to it, on the bank they are on.
		var bank := 1.0 if first == null or Rules.bank(first.position) >= 0.0 else -1.0
		step.at = Vector3(Rules.river_x(step.at.z) + bank * (Rules.RIVER_HX + 8.0), 0.0, step.at.z)
	if first is Humvee and step.what in ["move to", "cross at", "haul from", "supply launcher", "aim at", "fire one", "fire all", "clear sky over", "deploy"]:
		if first.driver == null and first.coming() == 0 and not fresh.any(func(other: Step) -> bool: return other.what == "get in" and other.target == first):
			if not scene.who.has("any soldier"):
				_tell("Nobody is there to drive it", false)
				return false
			_before(step, scene, fresh, "any soldier", "get in", first)
	if step.what == "supply launcher" and not scene.who.has("launcher"):
		_tell("There is no launcher yet", false)
		return false
	if step.what in ["aim at", "clear sky over"] and first is Mlrs and not (first as Mlrs).in_range(step.at):
		var spot := Vector3(Rules.river_x(step.at.z) + side * 16.0, 0.0, clampf(step.at.z, -100.0, 100.0))
		var drive := _before(step, scene, fresh, step.who, "move to", null)
		drive.at = spot
	if step.what in ["fire one", "fire all"] and first is Mlrs:
		var mlrs := first as Mlrs
		if not mlrs.aimed and not fresh.any(func(other: Step) -> bool: return other.what == "aim at"):
			_tell("The launcher has no target", false)
			return false
		if mlrs.left <= 0 and mlrs.arms < Rules.ROCKET_ARMS and scene.who.has("any humvee") and not fresh.any(func(other: Step) -> bool: return other.what == "supply launcher"):
			_before(step, scene, fresh, "any humvee", "supply launcher", null)
	if step.what == "boil" and int(scene.director.oil_bank.get(me.slot, 0)) <= 0 and not step.units.any(func(unit: Node3D) -> bool: return unit is Worker and unit.carry_oil > 0):
		_tell("There is no oil to boil it with", false)
		return false
	if step.what == "blow up" and not step.units.any(func(unit: Node3D) -> bool: return unit is Soldier and unit.charge):
		_tell("No charge left", false)
		return false
	if step.what == "train" and scene.who.has("any worker") and not scene.who["any worker"].any(func(hand: Worker) -> bool: return hand.task == "F") and not fresh.any(func(other: Step) -> bool: return other.what == "run forge"):
		# The forge stands still without somebody at it. The order does not wait for that.
		var hand := Step.new()
		hand.who = "any worker"
		hand.what = "run forge"
		hand.units = _best(scene.who["any worker"], Rules.post(me.slot), fresh)
		hand.after = step.after
		if hand.after == null:
			take(hand.units)
		fresh.append(hand)
	return true


func _before(step: Step, scene: VoiceScene, fresh: Array[Step], who: String, what: String, target: Node3D) -> Step:
	var one := Step.new()
	one.who = who
	one.what = what
	one.target = target
	one.at = target.position if target != null else step.at
	one.units = _best(scene.who.get(who, []), one.at, fresh) if who.begins_with("any ") else scene.who.get(who, []).duplicate()
	one.after = step.after
	step.after = one
	if one.after == null:
		take(one.units)
	fresh.append(one)
	return one


# Nobody gets over the river without a bridge.
func _bridge(step: Step, scene: VoiceScene, fresh: Array[Step], first: Node3D) -> void:
	var named := step.thing if step.thing.ends_with("crossing") else ""
	if step.what == "move to" and named != "":
		return
	var from := first.position
	# It may be over already when this step comes.
	for other in fresh:
		if other.units.has(first) and other.what == "cross at":
			from = other.at
	if step.what != "cross at" and scene.ours(from) == scene.ours(step.at):
		return
	var standing := Simulated.find_all(Bridge).filter(func(one: Bridge) -> bool: return one.built())
	if named != "":
		standing = standing.filter(func(one: Bridge) -> bool: return one == scene.bridge_at(named))
	if not standing.is_empty():
		return
	for other in fresh:
		if other.what == "build bridge":
			if step.after == null:
				step.after = other
			return
	if not scene.who.has("any worker"):
		_tell("No bridge, and no worker to build one", false)
		return
	var name := named
	if name == "":
		name = "near crossing"
		for one: String in ["middle crossing", "far crossing"]:
			if absf(scene.places[one].z - from.z) < absf(scene.places[name].z - from.z):
				name = one
	var work := _before(step, scene, fresh, "any worker", "build bridge", null)
	work.thing = name
	work.at = scene.places[name]


func _riders(ride: Humvee) -> Array:
	return Simulated.find_all(Worker).filter(func(hand: Worker) -> bool: return hand.ride == ride or hand.board_for == ride)


static func _works(slot: int, kind: String) -> Array:
	var script: Script = {"B": Bridge, "P": Pipe, "M": Mlrs, "T": Trench}[kind]
	return Simulated.find_all(script).filter(func(one: Node3D) -> bool: return one.slot == slot or kind == "B" and one.built())


static func _plan_here(slot: int, kind: String, at: Vector3) -> Node3D:
	for work: Node3D in _works(slot, kind):
		if kind in ["M", "P"] or Rules.apart(work.position, at) < 9.0:
			return work
	return null


# The nearest spot where this can stand.
func _fit(scene: VoiceScene, kind: String, at: Vector3) -> Vector3:
	for reach: float in [0.0, 5.0, 10.0, 16.0, 24.0]:
		for turn in 8:
			var spot := at + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 8.0) * reach
			if scene.director.plan_error(scene.me.slot, kind, spot) == "":
				return spot
			if reach == 0.0:
				break
	return Vector3.INF


# ---- Carrying out

# The player ordered these by hand, or spoke a new order for them. They leave the chain.
func take(units: Array) -> void:
	for step in steps:
		step.units = step.units.filter(func(unit: Variant) -> bool: return not units.has(unit))
		if step.units.is_empty() and step.who != "base":
			step.done = true
	# What waited for a step that will not happen does not come either.
	for step in steps:
		if step.after != null and step.after.done and step.after.since < 0.0 and step.since < 0.0:
			step.done = true
	steps = steps.filter(func(step: Step) -> bool: return not step.done)


func clear() -> void:
	steps = []


func tick(me: Commander, delta: float) -> void:
	for step in steps.duplicate():
		if step.done:
			continue
		step.units = step.units.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and unit.hp > 0)
		if step.units.is_empty() and step.who != "base":
			_drop(step, "%s will not make it" % (step.who.substr(0, 1).to_upper() + step.who.substr(1)))
		elif step.since < 0.0:
			if step.after == null or step.after.done:
				step.since = 0.0
				_send(step, me)
		else:
			step.since += delta
			if step.since > HEARD and _is_done(step, me):
				step.done = true
			elif step.since > LONGEST:
				_drop(step, "%s: that takes too long" % step.line())
	steps = steps.filter(func(step: Step) -> bool: return not step.done)


# It and all that waits for it.
func _drop(step: Step, why: String) -> void:
	_tell(why, false)
	var gone: Array = [step]
	for other in steps:
		if other.after in gone:
			gone.append(other)
	for other: Step in gone:
		other.done = true


func _tell(text: String, good: bool) -> void:
	told.append({"text": text, "good": good})


func _halt(me: Commander, units: Array) -> void:
	for unit: Node3D in units:
		if unit is Soldier:
			Simulated.send_command(me.send_hold, [unit])
		elif unit is Worker:
			Simulated.send_command(me.send_rest, [unit])
		elif unit is Humvee:
			Simulated.send_command(me.send_drive, [unit, unit.position])


func _send(step: Step, me: Commander) -> void:
	var units := step.units
	var aim := step.target.position if is_instance_valid(step.target) else step.at
	match step.what:
		"move to", "cross at":
			_go(me, units, aim)
		"hold":
			_halt(me, units)
		"attack":
			if is_instance_valid(step.target):
				for unit: Node3D in units:
					if unit is Soldier:
						Simulated.send_command(me.send_attack if step.target is Soldier else me.send_attack_worker, [unit, step.target])
		"blow up":
			_plant(me, units, step.target)
		"get in":
			var ride := step.target as Humvee
			if step.thing == "any humvee" or ride == null:
				var all := Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return one.slot == me.slot and not one is Mlrs and one.boardable())
				all.sort_custom(func(a: Humvee, b: Humvee) -> bool: return a.flat(units[0].position) < b.flat(units[0].position))
				ride = null if all.is_empty() else all[0]
				step.target = ride
			if ride != null:
				for unit: Node3D in units.slice(0, maxi(ride.seats() - ride.people(), 0)):
					if unit is Soldier:
						Simulated.send_command(me.send_board, [unit, ride])
					elif unit is Worker:
						Simulated.send_command(me.send_board_worker, [unit, ride])
		"get out":
			for ride: Humvee in _rides(units):
				Simulated.send_command(me.send_leave_ride, [ride])
		"run forge":
			if units[0] is Worker:
				Simulated.send_command(me.send_operate, [units[0]])
			else:
				Simulated.send_command(me.send_move, [units[0], Rules.post(me.slot)])
		"form squad":
			var number := 0
			for soldier: Soldier in Simulated.find_all(Soldier):
				number = maxi(number, soldier.squad)
			for unit: Node3D in units:
				if unit is Soldier and units.size() > 1:
					Simulated.send_command(me.send_squad, [unit, number % 999 + 1])
		"mine":
			for deposit: Deposit in Simulated.find_all(Deposit):
				if deposit.remaining > 0 and Rules.apart(deposit.position, step.at) < 1.0:
					for unit: Node3D in units:
						Simulated.send_command(me.send_mine, [unit, deposit])
		"haul from":
			for unit: Node3D in units:
				Simulated.send_command(me.send_drive, [unit, step.at])
		"supply launcher":
			for mlrs: Mlrs in Simulated.find_all(Mlrs):
				if mlrs.slot == me.slot and mlrs.built():
					for unit: Node3D in units:
						Simulated.send_command(me.send_drive, [unit, mlrs.position])
		"boil":
			for unit: Node3D in units:
				Simulated.send_command(me.send_boil, [unit, step.at])
		"aim at":
			Simulated.send_command(me.order_aim, [aim])
		"clear sky over":
			Simulated.send_command(me.order_burst, [aim])
		"fire one", "fire all":
			Simulated.send_command(me.send_fire, [units[0], step.what == "fire all"])
		"deploy":
			Simulated.send_command(me.send_deploy, [units[0]])
		"train":
			for i in step.count:
				Simulated.send_command(me.order_unit, [TRAINS[step.thing]])
		"rally at":
			Simulated.send_command(me.order_rally, [step.at])
		_:
			_work(step, me)


# Plans it where nothing is planned yet, and with somebody named sends them to build it.
func _work(step: Step, me: Commander) -> void:
	var kind: String = VoiceScene.KINDS[step.what.get_slice(" ", 1)]
	if _plan_here(me.slot, kind, step.at) == null:
		if kind == "T":
			# Three trenches across the way to the enemy.
			Simulated.send_command(me.order_trench, [step.at - Vector3(0.0, 0.0, 12.0), step.at + Vector3(0.0, 0.0, 12.0)])
		else:
			Simulated.send_command(me.order_plan, [kind, step.at])
	if step.what.begins_with("build "):
		for unit: Node3D in step.units:
			if unit is Worker:
				Simulated.send_command(me.send_build, [unit, kind])
			elif unit is Humvee:
				Simulated.send_command(me.send_build_ride, [unit, kind])


func _go(me: Commander, units: Array, at: Vector3) -> void:
	# Those who ride go with what they ride in.
	var all: Array = []
	for unit: Node3D in units:
		var one: Node3D = unit.ride if not unit is Humvee and unit.ride != null else unit
		if not one in all:
			all.append(one)
	var wide := ceili(sqrt(all.size()))
	for i in all.size():
		var spot := at + Vector3(float(i / wide), 0.0, float(i % wide) - (wide - 1.0) * 0.5) * Orders.GAP
		Simulated.send_command(me.send_move if all[i] is Soldier else me.send_walk if all[i] is Worker else me.send_drive, [all[i], spot])


func _plant(me: Commander, units: Array, target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var rules: Rules = Simulated.find_all(Rules)[0]
	for unit: Node3D in units:
		if unit is Soldier and unit.charge:
			var spots := rules.plant_spot(target, unit.position)
			Simulated.send_command(me.send_plant, [unit, spots[0], spots[1]])


static func _rides(units: Array) -> Array:
	var out := []
	for unit: Node3D in units:
		var ride: Node3D = unit if unit is Humvee else unit.ride
		if ride != null and not ride in out:
			out.append(ride)
	return out


# ---- Whether it is so

func _is_done(step: Step, me: Commander) -> bool:
	# It is still on its way to them.
	if me.spoken.any(func(order: Commander.Spoken) -> bool: return step.units.has(me.who(order))):
		return false
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	match step.what:
		"get in":
			return step.units.all(func(unit: Node3D) -> bool: return unit.ride != null and unit.ride == step.target) or is_instance_valid(step.target) and not (step.target as Humvee).boardable()
		"get out":
			return step.units.all(func(unit: Node3D) -> bool: return unit.people() == 0 if unit is Humvee else unit.ride == null)
		"attack":
			return not is_instance_valid(step.target) or step.target.hp <= 0 or step.units.all(me.done)
		"blow up":
			return step.units.all(func(unit: Node3D) -> bool: return not unit is Soldier or me.at_ease(unit) and not unit.plants)
		"mine", "haul from", "supply launcher":
			return step.units.any(func(unit: Node3D) -> bool: return unit.loads > 0)
		"boil":
			# The cloud needs a while from the first steam.
			if not step.seen:
				step.seen = step.units.any(func(unit: Node3D) -> bool: return unit is Worker and unit.job == Worker.Job.BOIL)
				if step.seen:
					step.count = int(Match.time)
			return step.seen and Match.time - step.count > STEAM
		"aim at":
			return step.units[0].aimed
		"fire one", "fire all", "clear sky over":
			var flying := Simulated.find_all(Rocket).any(func(rocket: Rocket) -> bool: return rocket.slot == me.slot)
			step.seen = step.seen or flying
			return step.seen and not flying and step.units[0].due == 0
		"train":
			return not TRAINS[step.thing] in str(director.forge_queue.get(me.slot, ""))
		"move to", "cross at":
			return _riding(step.units).all(me.done)
		"hold", "run forge", "form squad", "deploy", "rally at":
			return true
	if step.what.begins_with("plan "):
		return true
	var work := _plan_here(me.slot, VoiceScene.KINDS[step.what.get_slice(" ", 1)], step.at)
	return work != null and work.built()


static func _riding(units: Array) -> Array:
	return units.map(func(unit: Node3D) -> Node3D: return unit.ride if not unit is Humvee and unit.ride != null else unit)
