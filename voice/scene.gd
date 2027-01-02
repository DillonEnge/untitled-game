class_name VoiceScene
extends RefCounted

# What is on the table, in words: a name for each unit and place, the lines the model reads, and the grammar of what it may answer.
# Near and far are seen from the seat of the player, and their own base is always on their left.

const CALLS: Array[String] = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]
const NUMBERS: Array[String] = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
const KINDS := {"bridge": "B", "pipe": "P", "launcher": "M", "trench": "T"}
# Enemies this close together are one group.
const GROUP := 16.0
# A crossing is called the middle one this far from the middle of the river, and the others lie this far out.
const MIDDLE := 24.0
const OUT := 55.0

var me: Commander
var director: MatchDirector
# What each name stands for: an array of units, or a place as a Vector3.
var who := {}
var places := {}
# Enemies in sight, and the buildings everybody knows of.
var foes := {}
# The words the last answer used, for "them".
var last := ""
# Which unit has which name. It keeps the name until it dies.
var _calls := {}


# Names everything as it is now. Here is the spot the player points at.
func look(commander: Commander, knowledge: BotKnowledge, selected: Array, here: Vector3) -> void:
	me = commander
	director = Simulated.find_all(MatchDirector)[0]
	who = {}
	foes = {}
	places = {"here": here}
	_name_units(selected)
	_name_places()
	_name_foes(knowledge)


func _name_units(selected: Array) -> void:
	for key: String in _calls.keys():
		if typeof(_calls[key]) == TYPE_OBJECT and not is_instance_valid(_calls[key]):
			_calls.erase(key)
	var squads := {}
	var soldiers: Array = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == me.slot and one.hp > 0 and one.possessed_by == 0)
	for soldier: Soldier in soldiers:
		if soldier.squad != 0:
			squads.get_or_add(soldier.squad, []).append(soldier)
	for key: String in _calls.keys():
		if typeof(_calls[key]) == TYPE_INT and not squads.has(_calls[key]):
			_calls.erase(key)
	for number: int in squads:
		_tell(_call(number, CALLS), squads[number])
	for soldier: Soldier in soldiers:
		if soldier.squad == 0:
			_tell(_call(soldier, NUMBERS, "soldier "), [soldier])
	var workers: Array = Simulated.find_all(Worker).filter(func(one: Worker) -> bool: return one.team_slot == me.slot and one.hp > 0)
	for worker: Worker in workers:
		_tell(_call(worker, NUMBERS, "worker "), [worker])
	var humvees: Array = []
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot != me.slot or humvee.hp <= 0:
			continue
		if not humvee is Mlrs:
			humvees.append(humvee)
			_tell(_call(humvee, NUMBERS, "humvee "), [humvee])
		elif (humvee as Mlrs).built():
			_tell("launcher", [humvee])
	if not soldiers.is_empty():
		who["all soldiers"] = soldiers
		who["any soldier"] = soldiers
	if not workers.is_empty():
		who["all workers"] = workers
		who["any worker"] = workers
	if not humvees.is_empty():
		who["any humvee"] = humvees
	var picked := selected.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.hp > 0)
	if not picked.is_empty():
		who["selected"] = picked


func _tell(name: String, units: Array) -> void:
	who[name] = units
	for unit: Node3D in units:
		unit.set_meta("call", name.substr(0, 1).to_upper() + name.substr(1))


# The name this unit or squad has, or the first free one.
func _call(unit: Variant, names: Array[String], before := "") -> String:
	for key: String in _calls:
		if typeof(_calls[key]) == typeof(unit) and _calls[key] == unit:
			return key
	for name in names:
		if not _calls.has(before + name):
			_calls[before + name] = unit
			return before + name
	var more := before + str(_calls.size())
	_calls[more] = unit
	return more


# 1 on the far side of the table from this player.
func away() -> float:
	return 1.0 if me.slot == 0 else -1.0


# 1 on the bank of this player.
func ours(at: Vector3) -> bool:
	return Rules.bank(at) * (1.0 if me.slot == 0 else -1.0) >= 0.0


func _name_places() -> void:
	var side := 1.0 if me.slot == 0 else -1.0
	for name: String in ["near crossing", "middle crossing", "far crossing"]:
		places[name] = _crossing(name)
	places["our base"] = Vector3((Rules.BASE_X - 34.0) * side, 0.0, 0.0)
	places["their base"] = Vector3(-(Rules.BASE_X - 34.0) * side, 0.0, 0.0)
	for whose: String in ["our", "their"]:
		var x := side if whose == "our" else -side
		var spots := Air.pond_spots()
		places[whose + " near pond"] = Vector3(spots[0].x * x, 0.0, -absf(spots[0].z) * away())
		places[whose + " far pond"] = Vector3(spots[0].x * x, 0.0, absf(spots[0].z) * away())
		places[whose + " back pond"] = Vector3(spots[2].x * x, 0.0, spots[2].z)
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0:
			places[metal_name(deposit)] = deposit.position


func metal_name(deposit: Deposit) -> String:
	return ("our " if ours(deposit.position) else "their ") + ("near " if deposit.position.z * away() < 0.0 else "far ") + ("river " if absf(deposit.position.x) < 76.0 else "") + "metal"


func _third(z: float) -> String:
	return "middle crossing" if absf(z) < MIDDLE else "near crossing" if z * away() < 0.0 else "far crossing"


# The bridge that is there or planned. Without one the nearest spot where a bridge can go.
func _crossing(name: String) -> Vector3:
	var found := bridge_at(name)
	if found != null:
		return found.position
	var z := 0.0 if name == "middle crossing" else OUT * (away() if name == "far crossing" else -away())
	for off: float in [0.0, 6.0, -6.0, 12.0, -12.0, 18.0, -18.0]:
		var at := Vector3(Rules.river_x(z + off), 0.0, z + off)
		if director.plan_error(me.slot, "B", at) in ["", "Workers already started it"]:
			return at
	return Vector3(Rules.river_x(z), 0.0, z)


# A built bridge before one that is only planned.
func bridge_at(name: String) -> Bridge:
	var best: Bridge = null
	for bridge: Bridge in Simulated.find_all(Bridge):
		if _third(bridge.position.z) == name and (bridge.built() or bridge.slot == me.slot) and (best == null or bridge.built()):
			best = bridge
	return best


func _name_foes(knowledge: BotKnowledge) -> void:
	var left := knowledge.near(Vector3.ZERO, 1000.0)
	var count := 0
	while not left.is_empty():
		var first: Node3D = left.pop_front()
		var kind: Script = first.get_script()
		var all: Array = [first]
		if first is Soldier or first is Worker:
			for other: Node3D in left:
				if other.get_script() == kind and knowledge.last(other).distance_to(knowledge.last(first)) <= GROUP:
					all.append(other)
			left = left.filter(func(other: Node3D) -> bool: return not other in all)
		if first is Mlrs:
			foes["enemy launcher"] = all
		elif first is Humvee:
			foes[_next("enemy humvee")] = all
		elif first is Worker:
			foes[_next("enemy worker")] = all
		else:
			foes[_next("enemy squad")] = all
		count += 1
		if count >= 8:
			break
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot != me.slot:
			foes["enemy heart"] = [heart]
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot != me.slot and machine.hp > 0:
			foes["enemy forge" if machine.kind == 0 else "enemy still"] = [machine]


func _next(name: String) -> String:
	if not foes.has(name):
		return name
	for number in NUMBERS.slice(1):
		if not foes.has(name + " " + number):
			return name + " " + number
	return name


# The nearest named place to a spot.
func near(at: Vector3) -> String:
	var best := "the open"
	var reach := 30.0
	for name: String in places:
		if name == "here":
			continue
		var d := Rules.apart(places[name], at)
		if d < reach:
			reach = d
			best = name
	return best


# ---- What the model reads

func text() -> String:
	var slot := me.slot
	var out := PackedStringArray()
	out.append("Stock: %d metal, %d oil, %d arms." % [int(director.metal_bank.get(slot, 0)), int(director.oil_bank.get(slot, 0)), int(director.arms_bank.get(slot, 0))])
	for name: String in who:
		var units: Array = who[name]
		if name.begins_with("any ") or name.begins_with("all ") or name == "selected":
			continue
		out.append("%s: %s." % [name, _state(units)])
	var bridges := PackedStringArray()
	for name: String in ["near crossing", "middle crossing", "far crossing"]:
		var bridge := bridge_at(name)
		bridges.append("%s %s" % [name.get_slice(" ", 0), "none" if bridge == null else "built" if bridge.built() else "planned"])
	out.append("Bridges: %s." % ", ".join(bridges))
	var plans := PackedStringArray()
	for kind: Script in [Mlrs, Pipe, Trench]:
		for work: Node3D in Simulated.find_all(kind):
			var name: String = {Mlrs: "launcher", Pipe: "pipe", Trench: "trench"}[kind]
			if work.slot == slot and not work.built() and not name in plans:
				plans.append(name)
	if not plans.is_empty():
		out.append("Planned: %s." % ", ".join(plans))
	var seen := PackedStringArray()
	for name: String in foes:
		var one: Node3D = foes[name][0]
		if one is Soldier or one is Worker or one is Humvee:
			seen.append("%s%s at %s" % [name, " of %d" % foes[name].size() if foes[name].size() > 1 else "", near(one.position)])
	out.append("Seen: %s." % ("nobody" if seen.is_empty() else ", ".join(seen)))
	if who.has("selected"):
		out.append("Selected: %s." % ", ".join(_names(who["selected"])))
	if last != "":
		out.append("Last ordered: %s." % last)
	return "\n".join(out)


func _names(units: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for name: String in who:
		if not name.begins_with("any ") and not name.begins_with("all ") and name != "selected" and units.has(who[name][0]):
			out.append(name)
	return out


func _state(units: Array) -> String:
	var one: Node3D = units[0]
	if one is Soldier:
		var does := "in " + _names([one.ride])[0] if one.ride != null and not _names([one.ride]).is_empty() else "attacking" if one.duty == Soldier.Duty.ATTACK else "moving" if one.duty == Soldier.Duty.MOVE else "at the forge" if one.operates() else "holding"
		var charges := units.filter(func(s: Soldier) -> bool: return s.charge).size()
		return "%s%s at %s%s" % ["%d soldiers, " % units.size() if units.size() > 1 else "", does, near(one.position), ", no charge" if charges == 0 else ""]
	if one is Worker:
		var job: String = "idle" if one.idle() else {"O": "mining", "F": "at the forge", "S": "boiling", "B": "building", "P": "building", "M": "building", "T": "building"}.get(one.task, "walking")
		if one.ride != null and not _names([one.ride]).is_empty():
			job = "in " + _names([one.ride])[0]
		return "%s at %s" % [job, near(one.position)]
	if one is Mlrs:
		return "%s, %d rockets, %s at %s" % ["crewed" if one.driver != null else "no crew", one.left, "aimed" if one.aimed else "no aim", near(one.position)]
	return "%s%s at %s" % ["%d aboard" % one.people() if one.people() > 0 else "empty", ", hauling" if one.haul != Vector3.ZERO else ", supplying" if one.serves != null else "", near(one.position)]


# ---- What it may answer

static func _any(names: Array) -> String:
	return "(" + " | ".join(names.map(func(name: String) -> String: return JSON.stringify(name))) + ")"


# One order to a line, and only what each of these units can do with what is there.
func grammar() -> String:
	var spots := places.keys()
	var crossings := ["near crossing", "middle crossing", "far crossing"]
	var metal := spots.filter(func(name: String) -> bool: return name.ends_with("metal"))
	var ponds := spots.filter(func(name: String) -> bool: return name.ends_with("pond"))
	var alive := foes.keys().filter(func(name: String) -> bool: return foes[name][0] is Soldier or foes[name][0] is Worker)
	var hard := foes.keys().filter(func(name: String) -> bool: return not name in alive)
	var rides: Array = who.keys().filter(func(name: String) -> bool: return name == "launcher" or name.begins_with("humvee") or name == "any humvee")
	var every := spots + foes.keys() + who.keys().filter(func(name: String) -> bool: return not name.begins_with("a") and name != "selected")
	# Bridges and pipes start at the river. Trenches and the launcher stand on this side of it.
	var home := spots.filter(func(name: String) -> bool: return not name.begins_with("their"))
	var work := '(%s " at " %s | %s " at " %s)' % [_any(["bridge", "pipe"]), _any(["here"] + crossings), _any(["launcher", "trench"]), _any(home)]
	var build := '"build " ' + work
	var kinds := {"soldier": [], "worker": [], "humvee": [], "launcher": []}
	for name: String in who:
		for kind in _kinds(name):
			kinds[kind].append(name)
	var can := {
		"soldier": ['"move to " ' + _any(every), '"cross at " ' + _any(crossings), '"hold"', '"get out"', '"run forge"', '"cancel"'],
		"worker": ['"move to " ' + _any(every), '"boil " ' + _any(ponds), build, '"run forge"', '"hold"', '"get out"', '"cancel"'],
		"humvee": ['"move to " ' + _any(every), '"cross at " ' + _any(crossings), build, '"hold"', '"get out"', '"cancel"'],
		"launcher": ['"move to " ' + _any(every), '"aim at " ' + _any(spots + foes.keys()), '"clear sky over " ' + _any(spots), '"fire one"', '"fire all"', '"deploy"', '"get out"', '"cancel"'],
	}
	if not alive.is_empty():
		can["soldier"].append('"attack " ' + _any(alive))
	if not hard.is_empty():
		can["soldier"].append('"blow up " ' + _any(hard))
	if not rides.is_empty():
		can["soldier"].append('"get in " ' + _any(rides))
	rides.erase("launcher")
	if not rides.is_empty():
		can["worker"].append('"get in " ' + _any(rides))
	if not kinds["soldier"].is_empty():
		can["soldier"].append('"form squad"')
	if not metal.is_empty():
		can["worker"].append('"mine " ' + _any(metal))
		can["humvee"].append('"haul from " ' + _any(metal))
	can["humvee"].append('"supply launcher"')
	var rules := PackedStringArray()
	var lines := PackedStringArray()
	for kind: String in kinds:
		if not kinds[kind].is_empty():
			lines.append(kind)
			rules.append('%s ::= %s ": " (%s)' % [kind, _any(kinds[kind]), " | ".join(can[kind])])
	lines.append("base")
	rules.append('base ::= "base: " ("train " [1-9] " " %s | "plan " %s | "rally at " %s | "cancel")' % [_any(["soldier", "worker", "humvee", "arms"]), work, _any(spots)])
	return 'root ::= (("- " | "then ") line "\\n"){0,8} "say: " [A-Za-z0-9 ,.\'?!-]{1,60}\nline ::= %s\n%s' % [" | ".join(lines), "\n".join(rules)]


# What is selected can be of several kinds. Each does what it can of an order.
func _kinds(name: String) -> Array:
	var out := []
	for unit: Node3D in who[name]:
		var kind := "soldier" if unit is Soldier else "worker" if unit is Worker else "launcher" if unit is Mlrs else "humvee"
		if not kind in out:
			out.append(kind)
	return out.slice(0, 1)
