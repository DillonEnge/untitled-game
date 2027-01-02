extends Control

# Names, health and icons drawn over the board at one size, however far away the piece is.
# Only for the player's own pieces and for what belongs to nobody. Nothing floats over what is the enemy's, but what the player saw from
# inside a soldier stays marked where it was for a while: the glasses remember it.
# Names give way to each other: the important one is drawn, and one that would cover it is left out.

const ICON := 9.0
# On foot, names farther than this only pile up on the horizon.
const READ_RANGE := 40.0
# Pieces that look this tall on screen carry their icon above them, not on them.
const NEAR := 16.0
const HOVER := 14.0
# The picture beside the pointer for what a right click would do.
const VERBS := {"Attack": "attack", "Blow up": "attack", "Get in": "board", "Mine": "mine", "Build": "build", "Patch": "build", "Operate": "operate", "Haul": "haul", "Boil": "steam", "Supply": "arms"}

# How often a piece is looked at again, in seconds, and how fast its mark then comes or goes.
const LOOK := 0.25
const FADE := 5.0

# The names on screen in this frame. Tests read it.
var shown: Array[String] = []

# For each piece, by instance: how well the player sees it, 0 to 1, what that is going to, and when to look again.
var _sights := {}
var _items: Array[Dictionary] = []
# How many lines show the way of a unit now.
var ways := 0
var _cam: Camera3D
var _font: Font
var _pictures := {}
@onready var _orders := get_node("../../Orders") as Orders


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


# rank 0 is drawn first. shape is the picture in the disc, see assets/icons, or "" for none. bar is health from 0 to 1, or -1 for none.
func _add(node: Node3D, text: String, rank: int, color: Color, shape := "", bar := -1.0, height := 1.2, badge := "") -> void:
	var whose: Variant = node.get("team_slot") if node is Soldier or node is Worker else node.get("slot")
	if whose != null and int(whose) != Ui.me().slot:
		return
	# A trench and a pipe are at height 0, whatever the hills do.
	_items.append({"node": node, "at": WarView.on_ground(node.global_position) if node is Trench or node is Pipe else node.global_position, "text": text, "rank": rank, "color": color, "shape": shape, "bar": bar, "height": height, "badge": badge})


func _gather(me: Commander) -> void:
	_items.clear()
	# Those that are gone.
	if _sights.size() > 400:
		_sights.clear()
	_add(get_node("../../BaseSlot%d" % me.slot), "YOUR BASE", 0, Ui.team(me.slot), "", -1.0, 0.0)
	# At the edge of the pad nearest the player, clear of what stands on it.
	_items[-1].at.z += -Rules.PAD.z if me.slot == 0 else Rules.PAD.z
	# From the table a squad has one mark, with how many it has. On foot each soldier keeps its own.
	var table := me.mode == Commander.Mode.TABLE
	var squads := {}
	for soldier: Soldier in Simulated.find_all(Soldier):
		if table and soldier.visible and soldier.ride == null and soldier.team_slot == me.slot and soldier.hp > 0 and soldier.squad != 0:
			var all: Array = squads.get(soldier.squad, _orders.mates(soldier))
			squads[soldier.squad] = all
			if all.size() > 1:
				if soldier == all[0]:
					_add_squad(all)
				continue
		if soldier.visible and soldier.ride == null and soldier != me.possessed:
			var holds := soldier.duty == Soldier.Duty.HOLD and soldier.belt <= 0.0
			_add(soldier, str(soldier.get_meta("call", "Soldier")) + ("" if soldier.helmet else ", no helmet") + (", at the forge" if soldier.operates() else ", holding" if holds else "") + _rounds(soldier), 5, Ui.team(soldier.team_slot), "soldier", float(soldier.hp) / Rules.SOLDIER_HP, 1.2, "operate" if soldier.operates() else "hold" if holds else "arms" if soldier.duty == Soldier.Duty.FETCH else "")
	for worker: Worker in Simulated.find_all(Worker):
		if worker.visible and worker.ride == null:
			var badge := "idle" if worker.idle() else "mine" if worker.task == "O" else "operate" if worker.task == "F" else "steam" if worker.task == "S" else "build" if worker.task != "" else ""
			_add(worker, (str(worker.get_meta("call")) if worker.has_meta("call") else "Operator" if worker.task == "F" else "Worker") + (", metal" if worker.carry_metal > 0 else "") + (", oil" if worker.carry_oil > 0 else "") + (", idle" if worker.idle() else ""), 7, Ui.team(worker.team_slot), "worker", worker.hp / 3.0, 1.2, badge)
	for humvee: Humvee in Simulated.find_all(Humvee):
		if not humvee is Mlrs and (me.possessed == null or me.possessed.ride != humvee):
			_add(humvee, "%s %d/%d" % [humvee.get_meta("call", "Humvee"), humvee.people(), humvee.seats()] + (", metal %d" % humvee.hauled() if humvee.hauled() > 0 else "") + ", arms %d" % humvee.arms + (", to the MLRS" if humvee.serves != null else "") + _fuel(humvee), 4, Ui.team(humvee.slot), "humvee", float(humvee.hp) / Rules.HUMVEE_HP, 2.0, "build" if humvee.builds != "" else "haul" if humvee.haul != Vector3.ZERO else "arms" if humvee.serves != null else "")
	for heart: Heart in Simulated.find_all(Heart):
		_add(heart, "Heart %d" % heart.hp + (", glass %d" % heart.glass_hp if heart.glass_hp > 0 else ""), 1, Ui.team(heart.slot), "", float(heart.hp) / Rules.HEART_HP, Rules.HEART_HALF.y)
	for machine: Machine in Simulated.find_all(Machine):
		_add(machine, ("Forge" if machine.kind == 0 else "Still") + (" down" if machine.hp <= 0 else ""), 6, Ui.team(machine.slot), "", float(machine.hp) / Rules.MACHINE_HP, 9.0)
	for dome: Dome in Simulated.find_all(Dome):
		_add(dome, "Dome %d" % dome.ammo, 6, Ui.team(dome.slot), "", -1.0, 5.5)
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.built():
			if me.possessed == null or me.possessed.ride != mlrs:
				_add(mlrs, "MLRS, %s, arms %d" % [Ui.mlrs_status(mlrs).to_lower(), mlrs.arms] + _fuel(mlrs), 4, Ui.team(mlrs.slot), "mlrs", float(mlrs.hp) / Rules.MLRS_HP, 2.6)
			continue
		_plan(mlrs, "MLRS", mlrs.slot, mlrs.metal, Rules.MLRS_COST, float(mlrs.hp) / Rules.MLRS_HP)
	for bridge: Bridge in Simulated.find_all(Bridge):
		_plan(bridge, "Bridge", bridge.slot, bridge.metal, Rules.BRIDGE_COST, float(bridge.hp) / Rules.BRIDGE_HP)
	for pipe: Pipe in Simulated.find_all(Pipe):
		_plan(pipe, "Pipe" if pipe.flowing() else "Pipe leaks", pipe.slot, pipe.metal, Rules.PIPE_COST, float(pipe.hp) / Rules.PIPE_HP)
	# One label for all a side has planned, on the trench dug next.
	var next: Dictionary[int, Trench] = {}
	var dug: Dictionary[int, Vector2i] = {}
	for trench: Trench in Simulated.find_all(Trench):
		if not trench.built():
			if not next.has(trench.slot) or trench.number < next[trench.slot].number:
				next[trench.slot] = trench
			dug[trench.slot] = dug.get(trench.slot, Vector2i.ZERO) + Vector2i(trench.metal, Rules.TRENCH_COST)
	for slot in next:
		_plan(next[slot], "Trench", slot, dug[slot].x, dug[slot].y, 1.0)
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0:
			_add(deposit, "Metal %d" % deposit.remaining, 8, Color(0.42, 0.48, 0.56), "metal")
	for pile: Pickup in Simulated.find_all(Pickup):
		_add(pile, "Dropped " + ("metal" if pile.metal > 0 else "oil, %d L" % pile.oil), 8, Ui.ACCENT.darkened(0.3), "metal" if pile.metal > 0 else "oil", -1.0, 0.8)


func _add_squad(all: Array) -> void:
	var health := 0.0
	var holds := true
	var dry := false
	for soldier: Soldier in all:
		health += float(soldier.hp) / Rules.SOLDIER_HP / all.size()
		holds = holds and soldier.duty == Soldier.Duty.HOLD
		dry = dry or soldier.rounds <= Rules.ROUNDS / 4
	_add(all[0], "%s of %d" % [all[0].get_meta("call", "Squad"), all.size()] + (", holding" if holds else "") + (", low on rounds" if dry else ""), 5, Ui.team(all[0].team_slot), "squad", health, 1.2, "hold" if holds else "arms" if dry else "")
	_items[-1].at = _orders.middle(all[0])
	_items[-1].all = all


# Only what needs a look: a soldier that runs low.
func _fuel(humvee: Humvee) -> String:
	return "" if humvee.tank > Rules.TANK * 0.25 else ", low fuel" if humvee.tank > 0.0 else ", out of fuel"


func _rounds(soldier: Soldier) -> String:
	if soldier.duty == Soldier.Duty.FETCH:
		return ", fetching rounds"
	return ", no rounds" if soldier.rounds <= 0 else ", low on rounds" if soldier.rounds <= Rules.ROUNDS / 4 else ""


func _plan(node: Node3D, text: String, slot: int, metal: int, cost: int, health: float) -> void:
	if metal < cost:
		_add(node, "%s plan %d/%d" % [text.get_slice(",", 0).get_slice(" ", 0), metal, cost], 3, Ui.team(slot))
	else:
		_add(node, text, 6, Ui.team(slot), "", health, 2.0)


func _draw() -> void:
	shown.clear()
	var me := Ui.me()
	_cam = get_viewport().get_camera_3d()
	if me == null or me.away or _cam == null:
		return
	_gather(me)
	var on_foot := me.mode in [Commander.Mode.POSSESSED, Commander.Mode.SPECTATING]
	if not on_foot:
		_draw_orders(me)
		_draw_scouted()
	_draw_items(on_foot)
	if on_foot and me.possessed != null and is_instance_valid(me.possessed):
		_draw_way_back(me)
		if _orders.refusal != "":
			_say(get_viewport_rect().size * 0.5 + Vector2(18.0, 26.0), _orders.refusal, Ui.BAD, 14)
	elif _orders.at_table():
		_draw_pointer()


# What the glasses saw through the eyes of a soldier, where it was last. It fades as it gets old, and is left out where it can be seen now.
func _draw_scouted() -> void:
	for fact in _orders.scouted.facts():
		var unit := fact.unit as Node3D
		var at := (fact.at as Vector3) + Vector3(0.0, 0.8, 0.0)
		if _cam.is_position_behind(at) or unit.has_meta("seen") and unit.get_meta("seen"):
			continue
		var old: float = Match.time - float(fact.when)
		var clear := clampf(1.0 - old / BotKnowledge.GLASSES, 0.0, 1.0)
		var spot := _cam.unproject_position(at)
		var art := "soldier" if unit is Soldier else "worker" if unit is Worker else "mlrs" if unit is Mlrs else "humvee"
		var color := Ui.team(1 - Ui.me().slot)
		draw_circle(spot, ICON + 1.5, Color(0, 0, 0, clear))
		draw_circle(spot, ICON, Color(color.darkened(0.45), clear))
		draw_texture_rect(_art(art), Rect2(spot - Vector2.ONE * ICON * 0.78, Vector2.ONE * ICON * 1.56), false, Color(1, 1, 1, clear))
		draw_arc(spot, ICON + 4.0, 0.0, TAU * clear, 24, Color(color.lightened(0.35), clear), 2.0, true)
		_say(spot + Vector2(ICON + 7.0, 4.0), "%d s ago" % ceili(old), Color(color.lightened(0.35), clear))


# How much of a piece shows from the seat. Walls, trees and hills hide its foot, its top or both, and cloud and fog dim it before
# they hide it.
func _sight(node: Node3D, delta: float) -> float:
	var id := node.get_instance_id()
	var now := Time.get_ticks_msec() * 0.001
	var known: Dictionary = _sights.get(id, {})
	if known.is_empty() or now >= known.next:
		var goal := 1.0
		for rules: Rules in Simulated.find_all(Rules):
			var eye := _cam.global_position
			var foot := node.global_position + Vector3(0.0, 0.3, 0.0)
			var top := node.global_position + Vector3(0.0, 1.5, 0.0)
			goal = (0.0 if rules.wall(eye, foot) != "" else 0.5) + (0.0 if rules.wall(eye, top) != "" else 0.5)
			for air: Air in Simulated.find_all(Air):
				if goal > 0.0:
					goal *= 1.0 - smoothstep(Air.HIDES * 0.3, Air.HIDES, air.depth(eye, top))
		# Not all on one frame.
		known = {"shows": known.get("shows", goal), "goal": goal, "next": now + LOOK * randf_range(0.8, 1.2)}
		_sights[id] = known
	known.shows = move_toward(known.shows, known.goal, delta * FADE)
	return known.shows


func _draw_items(on_foot: bool) -> void:
	var mouse := get_viewport().get_mouse_position()
	var view := get_viewport_rect()
	var names := bool(get_node("/root/Prefs").get("labels"))
	var under: Dictionary = {}
	var under_d := HOVER
	for item in _items:
		var top: Vector3 = item.at + Vector3(0.0, item.height, 0.0)
		item.hidden = _cam.is_position_behind(top) or not view.has_point(_cam.unproject_position(top))
		if item.hidden:
			continue
		item.clear = 1.0 if on_foot or item.shape == "" else _sight(item.node, get_process_delta_time())
		# A squad shows as well as the one of it that shows best.
		for mate: Node3D in item.get("all", []).slice(1):
			item.clear = maxf(item.clear, _sight(mate, get_process_delta_time()))
		if item.clear < 0.03:
			item.hidden = true
			continue
		item.foot = _cam.unproject_position(item.at)
		var head := _cam.unproject_position(top)
		var near: bool = item.foot.y - head.y > NEAR
		item.mid = head - Vector2(0.0, 12.0) if near or on_foot else item.foot
		item.far = on_foot and item.rank > 0 and _cam.global_position.distance_to(item.at) > READ_RANGE
		var d: float = item.mid.distance_to(mouse)
		if not on_foot and (item.node == _orders.hovered or item.get("all", []).has(_orders.hovered) or (_orders.hovered == null and d < under_d)):
			under = item
			under_d = d
	for item in _items:
		var pointed: bool = not under.is_empty() and item.node == under.node
		item.picked = not on_foot and _orders.selected.has(item.node)
		item.chosen = item.picked or pointed
		if pointed:
			item.rank = -1
	_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	var taken: Array[Rect2] = []
	for item in _items:
		if not item.hidden and item.shape != "":
			_draw_icon(item)
	# The base and the heart are named even where units stand on them. Everything else keeps off the icons.
	for item in _items:
		if not item.hidden and item.shape != "" and item.rank > 1:
			taken.append(Rect2(item.mid - Vector2.ONE * ICON, Vector2.ONE * ICON * 2.0))
	for item in _items:
		if item.hidden or item.far:
			continue
		var bar: float = item.bar
		if bar >= 0.0 and (bar < 1.0 or item.chosen):
			_draw_bar(item.mid + Vector2(0.0, ICON + 4.0), bar, item.clear)
		if not names:
			continue
		var wide := _font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		var at: Vector2 = item.mid + Vector2(-wide * 0.5, -ICON - 5.0)
		var room := Rect2(at - Vector2(2.0, 11.0), Vector2(wide + 4.0, 14.0))
		if item.rank > 0 and _covered(room, taken):
			# Above is taken, so try below.
			at.y += 32.0
			room.position.y += 32.0
			if _covered(room, taken):
				continue
		taken.append(room)
		shown.append(item.text)
		_say(at, item.text, Color(item.color.lightened(0.35), item.clear))


func _covered(room: Rect2, taken: Array[Rect2]) -> bool:
	return taken.any(func(other: Rect2) -> bool: return other.intersects(room))


func _say(at: Vector2, text: String, color: Color, size := Ui.SMALL) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85 * color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_icon(item: Dictionary) -> void:
	var at: Vector2 = item.mid
	var all: Array = item.get("all", [])
	# Where each of a squad stands, small.
	for mate: Node3D in all:
		var spot := _cam.unproject_position(mate.global_position)
		var clear: float = _sights.get(mate.get_instance_id(), {}).get("shows", 0.0)
		draw_circle(spot, 3.0, Color(0, 0, 0, clear))
		draw_circle(spot, 2.0, Color(Color.WHITE if item.picked else item.color, clear))
	if not all.is_empty():
		# What it is made of: soldiers, and how many.
		var count := str(all.size())
		var wide := 24.0 + _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_rect(Rect2(at + Vector2(ICON - 2.0, -7.0), Vector2(wide + 4.0, 15.0)), Color(0, 0, 0, 0.85 * item.clear))
		draw_texture_rect(_art("soldier"), Rect2(at + Vector2(ICON + 3.0, -7.0), Vector2.ONE * 15.0), false, Color(1, 1, 1, item.clear))
		draw_string(_font, at + Vector2(ICON + 21.0, 5.5), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, item.clear))
	if item.picked:
		draw_arc(at, ICON + 4.0, 0.0, TAU, 24, Color(1, 1, 1, item.clear), 2.0, true)
	elif item.chosen:
		draw_arc(at, ICON + 4.0, 0.0, TAU, 24, Color(1, 1, 1, 0.5 * item.clear), 1.5, true)
	var deep: Color = item.color.darkened(0.45)
	draw_circle(at, ICON + 1.5, Color(0, 0, 0, item.clear))
	draw_circle(at, ICON, Color(deep, item.clear))
	draw_texture_rect(_art(item.shape), Rect2(at - Vector2.ONE * ICON * 0.78, Vector2.ONE * ICON * 1.56), false, Color(1, 1, 1, item.clear))
	# What it does now, small at its corner.
	if item.badge != "":
		var corner := at + Vector2(ICON, -ICON) * 0.85
		draw_circle(corner, 6.0, Color(0, 0, 0, 0.85 * item.clear))
		draw_texture_rect(_art(item.badge), Rect2(corner - Vector2.ONE * 4.5, Vector2.ONE * 9.0), false, Color(Ui.ACCENT if item.badge == "idle" else Ui.INK, item.clear))


func _art(name: String) -> Texture2D:
	if not _pictures.has(name):
		_pictures[name] = Ui.icon(name)
	return _pictures[name]


func _draw_bar(at: Vector2, part: float, clear: float) -> void:
	draw_rect(Rect2(at - Vector2(13.0, 1.0), Vector2(26.0, 5.0)), Color(0, 0, 0, clear))
	draw_rect(Rect2(at - Vector2(12.0, 0.0), Vector2(24.0 * part, 3.0)), Color(Ui.GOOD if part > 0.5 else (Ui.ACCENT if part > 0.25 else Ui.BAD), clear))


# Where the selected units are going, and where the last orders went.
func _draw_orders(me: Commander) -> void:
	ways = 0
	# A squad goes as one, so it has one line, from its middle. The first of it that is on its way stands for all.
	var told := {}
	for unit: Node3D in _orders.selected:
		var squad := (unit as Soldier).squad if unit is Soldier else 0
		if squad != 0 and told.has(squad):
			continue
		if unit is Soldier and (unit as Soldier).duty == Soldier.Duty.ATTACK:
			if (unit as Soldier).prey_alive():
				told[squad] = true
				_draw_way(_orders.middle(unit), (unit as Soldier).prey_at(), Ui.BAD)
		elif (unit is Soldier and (unit as Soldier).duty == Soldier.Duty.MOVE) or (unit is Humvee and (unit as Humvee).duty == Humvee.Duty.MOVE):
			told[squad] = true
			_draw_way(_orders.middle(unit), WarView.on_ground(unit.goal), Ui.GOOD)
	# What they do after that, one stop after the other. A group goes the same way, so it is drawn once for each.
	var ends := {}
	var voices := {}
	for order in me.waiting:
		var unit := me.who(order)
		if unit == null or not _orders.selected.has(unit):
			continue
		if unit is Soldier and (unit as Soldier).squad != 0 and voices.get_or_add((unit as Soldier).squad, unit) != unit:
			continue
		var stop := _stop(order)
		if stop == Vector3.INF:
			continue
		var from: Vector3 = ends.get(unit, unit.goal if (unit is Soldier and unit.duty == Soldier.Duty.MOVE) or (unit is Humvee and unit.duty == Humvee.Duty.MOVE) or (unit is Worker and unit.job == Worker.Job.WALK) else _orders.middle(unit))
		_draw_way(WarView.on_ground(from), WarView.on_ground(stop), Ui.ACCENT)
		ends[unit] = stop
	# Where the steam of a pond would drift, for whoever could boil one.
	if not _orders.workers().is_empty():
		for air: Air in Simulated.find_all(Air):
			for spot in Air.pond_spots():
				_draw_drift(air, Vector3(spot.x if me.slot == 0 else -spot.x, 0.0, spot.z))
	for flash in _orders.flashes:
		if not _cam.is_position_behind(flash.at):
			draw_arc(_cam.unproject_position(flash.at), 6.0 + 26.0 * flash.left, 0.0, TAU, 28, flash.color, 2.5, true)
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if director.rally.has(me.slot) and not _cam.is_position_behind(director.rally[me.slot]):
			var at := _cam.unproject_position(WarView.on_ground(director.rally[me.slot]))
			draw_line(at, at - Vector2(0, 16), Color.WHITE, 2.0)
			draw_colored_polygon([at - Vector2(0, 16), at - Vector2(-11, 12), at - Vector2(0, 8)], Ui.team(me.slot))


# Where an order takes its unit, or INF when it stays.
func _stop(order: Commander.Spoken) -> Vector3:
	for thing: Variant in [order.foe, order.hand, order.deposit, order.drop, order.trench]:
		if is_instance_valid(thing):
			return thing.position
	match order.what:
		"move", "walk", "drive", "plant":
			return order.at
		"board":
			return order.humvee.position if is_instance_valid(order.humvee) else Vector3.INF
		"operate":
			return Rules.post(order.worker.team_slot)
		"task":
			for kind: Script in [Bridge, Pipe, Mlrs, Trench]:
				for work: Node3D in Simulated.find_all(kind):
					if work.slot == Ui.me().slot and not work.built() and order.kind == {Bridge: "B", Pipe: "P", Mlrs: "M", Trench: "T"}[kind]:
						return work.near_point(Ui.me().who(order).position) if work is Pipe else work.position
	return Vector3.INF


# The way of the wind from here, for as long as a cloud takes to grow.
func _draw_drift(air: Air, from: Vector3) -> void:
	var at := from
	for i in 12:
		var push := air.wind(at)
		var next := at + Vector3(push.x, 0.0, push.y) * 2.0
		if _cam.is_position_behind(at) or _cam.is_position_behind(next):
			return
		var a := _cam.unproject_position(WarView.on_ground(at))
		var b := _cam.unproject_position(WarView.on_ground(next))
		draw_line(a, b, Color(0.75, 0.88, 1.0, 0.8 - i * 0.05), 2.0, true)
		if i % 4 == 3 and a.distance_to(b) > 2.0:
			var way := (b - a).normalized() * 7.0
			draw_polyline([b - way.rotated(0.5), b, b - way.rotated(-0.5)], Color(0.75, 0.88, 1.0, 0.8), 2.0, true)
		at = next


func _draw_way(from: Vector3, to: Vector3, color: Color) -> void:
	ways += 1
	if _cam.is_position_behind(from) or _cam.is_position_behind(to):
		return
	draw_line(_cam.unproject_position(from), _cam.unproject_position(to), Color(color, 0.55), 1.5, true)
	draw_circle(_cam.unproject_position(to), 3.0, color)


# The box, and beside the pointer what the next click does or why it cannot.
func _draw_pointer() -> void:
	var mouse := get_viewport().get_mouse_position()
	if _orders.box_from != Vector2.INF and _orders.box_from.distance_to(mouse) > Orders.DRAG:
		var box := Rect2(_orders.box_from, Vector2.ZERO).expand(mouse)
		draw_rect(box, Color(Ui.GOOD, 0.12))
		draw_rect(box, Ui.GOOD, false, 1.5)
		return
	var text := _orders.refusal
	var color := Ui.BAD
	if text == "" and _orders.placing != "":
		text = _orders.place_error(get_node("../../MacroRig").pointer())
	if text == "":
		text = _orders.verb(_orders.hovered if _orders.hovered != null else _orders.building_at(mouse, 1 - Ui.me().slot))
		var work := _orders.site(mouse)
		if text == "" or text == "Supply" and not _orders.serves(_orders.hovered, work, get_node("../../MacroRig").ground(mouse)):
			text = _orders.work_verb(work)
		color = Ui.BAD if text in ["Attack", "Blow up"] else Ui.GOOD
	if text != "":
		var at := mouse + Vector2(18.0, 26.0)
		if VERBS.has(text):
			draw_circle(at + Vector2(10.0, -4.0), 13.0, Color(0, 0, 0, 0.75))
			draw_texture_rect(_art(VERBS[text]), Rect2(at + Vector2(1.0, -13.0), Vector2.ONE * 18.0), false, color)
			at.x += 28.0
		_say(at, text + (", after the last" if VERBS.has(text) and Input.is_key_pressed(KEY_SHIFT) else ""), color, 14)


# On foot: where your own head is, held at the edge of the screen while it is out of view.
func _draw_way_back(me: Commander) -> void:
	var view := get_viewport_rect().grow(-40.0)
	view.position.y += 40.0
	view.size.y -= 80.0
	var seat := FocusHead.seat(me.slot)
	var at := _cam.unproject_position(seat)
	if _cam.is_position_behind(seat):
		# Behind the camera the projection is mirrored, and the head is always above.
		at = Vector2(get_viewport_rect().size.x - at.x, view.position.y)
	at = at.clamp(view.position, view.end)
	var text := "Your head: way back"
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	_say(Vector2(clampf(at.x - wide * 0.5, 8.0, get_viewport_rect().size.x - wide - 8.0), at.y + 24.0), text, Ui.INK)
	draw_arc(at, 8.0, 0.0, TAU, 20, Ui.team(me.slot), 2.5, true)
