class_name BotKnowledge
extends RefCounted

# What the bot knows of the enemy: what it sees now, and where it last saw the rest. It sees what a player in its place would,
# from its seat over the table or from the eyes of the soldier it is in. Nothing else of the bot looks at enemy units.

# How long it goes on believing that a unit is where it last saw it, in seconds.
const MEMORY := 25.0
# How long the glasses of a player keep a mark where their soldier saw somebody.
const GLASSES := 10.0
# A launcher is big and slow.
const MEMORY_LAUNCHER := 90.0

# How long it takes to notice something new in clear air, and how many times longer when cloud or fog all but hides it.
const HAZE := 4.0
var delay := 0.0
# For each enemy unit it knows of, by instance: {unit, at, when, from}. It has noticed that one from then on.
var _known := {}


# With a camera it sees only what is in the picture.
func look(me: Commander, cam: Camera3D = null) -> void:
	var rules: Rules = Simulated.find_all(Rules)[0]
	var eye := FocusHead.seat(me.slot)
	if me.mode == Commander.Mode.POSSESSED and is_instance_valid(me.possessed):
		eye = me.possessed.eyes()
	for foe: Node3D in Simulated.find_all(Soldier) + Simulated.find_all(Worker) + Simulated.find_all(Humvee):
		# A launcher that is only a plan cannot be hurt, and is no danger.
		if _side(foe) == me.slot or int(foe.get("hp")) <= 0 or foe is Mlrs and not (foe as Mlrs).built():
			continue
		var at: Vector3 = (foe as Soldier).seen_at() if foe is Soldier else foe.position
		if cam != null and not cam.is_position_in_frustum(at + Vector3(0.0, 0.6, 0.0)):
			continue
		if rules.clear_line(eye, at + Vector3(0.0, 0.6, 0.0)):
			var old: Dictionary = _known.get(foe.get_instance_id(), {})
			_known[foe.get_instance_id()] = {"unit": foe, "at": foe.position, "when": Match.time, "from": old.from if not old.is_empty() else Match.time + delay * lerpf(1.0, HAZE, _haze(eye, at))}
	forget()


func forget() -> void:
	for key: int in _known.keys():
		var unit: Variant = _known[key].unit
		# A kill is told to both sides by its blast.
		if not is_instance_valid(unit) or int(unit.get("hp")) <= 0 or Match.time - float(_known[key].when) > (MEMORY_LAUNCHER if unit is Mlrs else MEMORY):
			_known.erase(key)


# How much of the sight to a spot the air takes, 0 to 1.
static func _haze(eye: Vector3, at: Vector3) -> float:
	for air: Air in Simulated.find_all(Air):
		return clampf(air.depth(eye, at) / Air.HIDES, 0.0, 1.0)
	return 0.0


# What the glasses of a player still show: {unit, at, when}.
func facts() -> Array:
	return _known.values().filter(func(fact: Dictionary) -> bool: return is_instance_valid(fact.unit) and Match.time - float(fact.when) < GLASSES)


# Enemies it believes to be this near a spot.
func near(at: Vector3, reach: float) -> Array:
	var out := []
	for fact: Dictionary in _known.values():
		# One can be destroyed between two looks.
		if is_instance_valid(fact.unit) and Match.time >= float(fact.from) and (fact.at as Vector3).distance_to(at) <= reach:
			out.append(fact.unit)
	return out


# True for one it saw on its last look, so it knows where that one is now.
func sees(foe: Node3D) -> bool:
	var fact: Dictionary = _known.get(foe.get_instance_id(), {})
	return not fact.is_empty() and Match.time - float(fact.when) < 0.1


# Where it last saw this one.
func last(foe: Node3D) -> Vector3:
	return _known[foe.get_instance_id()].at


# The enemy's launcher, or null while it knows of none.
func launcher() -> Mlrs:
	for foe: Node3D in near(Vector3.ZERO, 1000.0):
		if foe is Mlrs:
			return foe
	return null


# How strong a group is, by the square law: twice as many are worth four times as much.
static func strength(units: Array) -> float:
	var hp := 0.0
	var guns := 0
	for unit: Node3D in units:
		if unit is Soldier:
			hp += float(unit.get("hp"))
			guns += 1
	return hp * guns


static func _side(unit: Node3D) -> int:
	return int(unit.get("slot")) if unit is Humvee else int(unit.get("team_slot"))
