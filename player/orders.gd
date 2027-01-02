class_name Orders
extends Node3D

# These units get an order by hand.
signal by_hand(units: Array)

# Table play on this machine: what is selected, what is being placed, and the orders sent for it.
# Nothing here is part of the match. Every order goes out as a command, one for each unit.

# A click this near a unit on screen counts as on it. A finger is less exact.
const PICK := 22.0
const PICK_TOUCH := 34.0
# A press that moves farther than this draws a box.
const DRAG := 6.0
const GAP := 2.2
const GROUND := Vector3(1.0, 0.0, 1.0)
const BUILDS := {KEY_B: "B", KEY_P: "P", KEY_M: "M", KEY_T: "T"}
const TRAINS := {KEY_Z: "W", KEY_X: "S", KEY_C: "H", KEY_J: "A"}
const EMOTES := {KEY_N: FocusHead.Emote.NOD, KEY_K: FocusHead.Emote.SHAKE, KEY_L: FocusHead.Emote.LAUGH}

# Own soldiers and workers, and humvees and launchers with a driver.
var selected: Array = []
var groups := {}
# The unit under the pointer.
var hovered: Node3D
# The own machine, dome or heart that was clicked, while no unit is selected.
# Until when a key pressed at the table is meant for the soldier the player is stepping into.
var stepping := 0
var building: Node3D
# What the player saw through the eyes of a soldier, for the marks on the table.
var scouted := BotKnowledge.new()
var _scouted_in: MatchDirector
# Where the view was last turned to for trouble, and until when stepping in means a soldier there.
var trouble := Vector3.ZERO
var trouble_until := 0
var _pressed_order := false
# What Shift does, for a finger: taps add units to the selection, and orders come after the last one.
var adding := false
# How far around the humvee a group was sent to it looks for others with free seats.
const OVERFLOW := 40.0
const NO_ROCKETS := "No rockets. Send a humvee with arms to the MLRS"

# "" while selecting. Else a plan kind (B P M T), or "aim", "burst", "rally" or "ping": the next click on the table places it.
var placing := "":
	set(what):
		placing = what
		if what != "T":
			trench_from = Vector3.INF
# Where the line of trenches being planned starts, or INF. Each click ends one line and starts the next there.
var trench_from := Vector3.INF
# How many trenches the line to the pointer would plan, and what keeps the first of the others out.
var trench_count := 0
var trench_why := ""
# Where the press that started a line was on screen, or INF. Let go somewhere else, it ends the line there.
var _press := Vector2.INF
# The last line shown and how many trenches stood then, so it is only worked out again when something moved.
var _drawn := []
# Where a box began on screen, or INF.
var box_from := Vector2.INF
# Rings that show where an order went: {at, color, left}.
var flashes: Array[Dictionary] = []
# The last thing that went wrong with an order, shown at the pointer for a moment.
var refusal := ""
var _refusal_left := 0.0
var _last_group := 0
var _last_group_ms := 0
var _last_idle: Worker
var _ghost: Dictionary = {}
var _reach := Fx.make_ring(Rules.MLRS_RANGE, 0.8, Ui.ACCENT)

@onready var _rig := get_node("../MacroRig")
@onready var _menu := get_node("../Menu")


func _ready() -> void:
	_reach.visible = false
	add_child(_reach)


func at_table() -> bool:
	var me := Ui.me()
	return me != null and me.mode == Commander.Mode.TABLE and not me.away and not _menu.settings_open


# Orders also go out by radio, from inside a soldier.
func on_radio() -> bool:
	var me := Ui.me()
	return at_table() or me != null and me.mode == Commander.Mode.POSSESSED and is_instance_valid(me.possessed) and not me.away and not _menu.settings_open


func _process(delta: float) -> void:
	_scout()
	var touched: bool = _rig._touching("order")
	if touched and not _pressed_order:
		field_order()
	_pressed_order = touched
	_refusal_left -= delta
	if _refusal_left <= 0.0:
		refusal = ""
	for flash in flashes:
		flash.left -= delta
	flashes = flashes.filter(func(flash: Dictionary) -> bool: return flash.left > 0.0)
	_prune()
	if selected.is_empty():
		adding = false
	if not selected.is_empty() or not is_instance_valid(building):
		building = null
	if not at_table():
		placing = ""
		box_from = Vector2.INF
		hovered = null
	else:
		var mouse := get_viewport().get_mouse_position()
		hovered = null if Ui.covers(get_tree(), mouse) else pick(mouse)
	_show_ghost()


func _scout() -> void:
	var directors := Simulated.find_all(MatchDirector)
	var me := Ui.me()
	if directors.is_empty() or me == null:
		return
	if directors[0] != _scouted_in:
		_scouted_in = directors[0]
		scouted = BotKnowledge.new()
	# Each look costs time.
	if Engine.get_process_frames() % 5 != 0:
		return
	if me.mode == Commander.Mode.POSSESSED and is_instance_valid(me.possessed):
		scouted.look(me, get_viewport().get_camera_3d())
	else:
		scouted.forget()


# Drops the dead. A soldier that got into a humvee hands its place to the humvee, and back when it gets out.
func _prune() -> void:
	var kept: Array = []
	for unit in selected:
		var now: Variant = _now(unit)
		if now != null and not kept.has(now):
			kept.append(now)
	selected = kept


func _now(unit: Variant) -> Variant:
	if not is_instance_valid(unit) or unit.hp <= 0:
		return null
	if unit is Soldier and unit.ride != null:
		return unit.ride
	if unit is Worker and unit.ride != null:
		return unit.ride
	if unit is Humvee and unit.people() == 0:
		return null
	return unit


func _input(event: InputEvent) -> void:
	# Seen before any panel, so a box that ends over one still ends.
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _press != Vector2.INF:
		if trench_from != Vector3.INF and _press.distance_to(button.position) > DRAG:
			place(button.position, button.shift_pressed)
		_press = Vector2.INF
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and box_from != Vector2.INF:
		var to := button.position
		if box_from.distance_to(to) > DRAG:
			_select_box(Rect2(box_from, Vector2.ZERO).expand(to), button.shift_pressed)
		else:
			var unit := pick(to)
			_select(unit, button.shift_pressed)
			if selected.is_empty():
				building = building_at(to)
		box_from = Vector2.INF


func _unhandled_input(event: InputEvent) -> void:
	# A finger also arrives as a mouse. The touch controls send it to tap() instead.
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.device == InputEvent.DEVICE_ID_EMULATION or not at_table():
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		if placing != "":
			var fresh := trench_from == Vector3.INF
			place(button.position, button.shift_pressed)
			if fresh and trench_from != Vector3.INF:
				_press = button.position
		elif button.double_click:
			_select_kind(pick(button.position))
		else:
			box_from = button.position
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		if placing != "":
			placing = ""
		else:
			order(button.position, button.shift_pressed)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo or _menu.settings_open or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var code := key.physical_keycode
	if EMOTES.has(code):
		emote(EMOTES[code])
	elif code == KEY_V:
		ping(_rig.pointer())
	elif on_radio() and not at_table():
		if code == KEY_X:
			field_order()
		elif code >= KEY_1 and code <= KEY_9:
			recall(code - KEY_0)
	if not at_table():
		return
	# The buttons on screen come first. Their keys lie as they do, see Hud.CARDS.
	if not key.ctrl_pressed and get_node("../Hud").call("press", code, key.shift_pressed):
		return
	if BUILDS.has(code):
		build(BUILDS[code])
	elif TRAINS.has(code):
		train(TRAINS[code], 5 if key.shift_pressed else 1)
	elif code >= KEY_1 and code <= KEY_9:
		if key.ctrl_pressed or key.shift_pressed:
			groups[code - KEY_0] = selected.duplicate()
		else:
			recall(code - KEY_0)
	match code:
		KEY_E:
			possess(pick(get_viewport().get_mouse_position()))
		KEY_Q:
			select_all()
		KEY_I, KEY_PERIOD:
			idle_worker()
		KEY_H:
			chained(key.shift_pressed, hold)
		KEY_O:
			chained(key.shift_pressed, operate)
		KEY_G:
			chained(key.shift_pressed, get_out)
		KEY_U:
			chained(key.shift_pressed, deploy)
		KEY_Y:
			fire(key.shift_pressed)
		KEY_R:
			start("rally")
		KEY_DELETE, KEY_BACKSPACE:
			unplan(_rig.pointer())


# One finger on the table: place, select, or order whatever is selected.
func tap(at: Vector2) -> void:
	if not at_table():
		return
	var unit := pick(at, PICK_TOUCH)
	if placing != "":
		place(at, adding)
	# An own unit that the selected ones can do something with, like a humvee to get in, is an order.
	elif _commands(unit) and verb(unit) == "":
		_select(unit, adding)
	elif selected.is_empty():
		building = building_at(at)
	else:
		order(at, adding)


# Esc undoes one step. False when there was nothing to undo.
func back() -> bool:
	if placing != "":
		placing = ""
	elif not selected.is_empty():
		selected = []
	elif building != null:
		building = null
	else:
		return false
	return true


# ---- Selecting

func _commands(unit: Node3D) -> bool:
	var me := Ui.me()
	if unit is Soldier:
		return (unit as Soldier).team_slot == me.slot
	if unit is Worker:
		return (unit as Worker).team_slot == me.slot
	return unit is Humvee and (unit as Humvee).slot == me.slot and (unit as Humvee).people() > 0


# Nobody can pick out a unit that thick cloud or fog hides from the seat. One picked before that stays picked.
func _seen(unit: Node3D) -> bool:
	return not Ui.me().in_fog(unit)


func _own() -> Array:
	var all: Array = Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.hp > 0 and s.ride == null and _commands(s))
	all += Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.hp > 0 and w.ride == null and _commands(w))
	all += Simulated.find_all(Humvee).filter(func(h: Humvee) -> bool: return _commands(h))
	return all.filter(_seen)


# A soldier comes and goes with its whole squad.
func _select(unit: Node3D, add: bool) -> void:
	if not _commands(unit):
		if not add:
			selected = []
	elif not add:
		selected = mates(unit)
	elif selected.has(unit):
		var gone := mates(unit)
		selected = selected.filter(func(other: Node3D) -> bool: return not gone.has(other))
	else:
		for mate: Node3D in mates(unit):
			if not selected.has(mate):
				selected.append(mate)


# The squad of this unit, or only itself.
func mates(unit: Node3D) -> Array:
	if not unit is Soldier or (unit as Soldier).squad == 0:
		return [unit]
	return Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.hp > 0 and s.ride == null and s.squad == (unit as Soldier).squad and s.team_slot == (unit as Soldier).team_slot)


# Where the one icon of its squad is, or where it is itself.
func middle(unit: Node3D) -> Vector3:
	var all := mates(unit)
	var sum := Vector3.ZERO
	for mate: Node3D in all:
		sum += mate.global_position
	return sum / all.size() if all.size() > 1 else unit.global_position


# Makes the selected soldiers one squad, or breaks up the one that is selected.
func squad() -> void:
	var soldiers := selected.filter(func(unit: Node3D) -> bool: return unit is Soldier)
	if soldiers.is_empty():
		_refuse("Select soldiers first")
		return
	adding = false
	var number := 0
	if not one_squad():
		if soldiers.size() < 2:
			_refuse("A squad takes two or more")
			return
		for soldier: Soldier in Simulated.find_all(Soldier):
			number = maxi(number, soldier.squad)
		number = number % 999 + 1
	for soldier: Soldier in soldiers:
		Simulated.send_command(Ui.me().send_squad, [soldier, number])


# Whether the selected soldiers are one squad already.
func one_squad() -> bool:
	var soldiers := selected.filter(func(unit: Node3D) -> bool: return unit is Soldier)
	return not soldiers.is_empty() and soldiers[0].squad != 0 and soldiers.all(func(s: Soldier) -> bool: return s.squad == soldiers[0].squad)


func forge() -> Machine:
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot == Ui.me().slot and machine.kind == 0:
			return machine
	return null


func select_forge() -> void:
	selected = []
	building = forge()


# The building of this side under this spot on screen.
func building_at(at: Vector2, slot: int = Ui.me().slot) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	var best: Node3D = null
	var near := 1000.0
	for kind: Script in [Machine, Dome, Heart]:
		for one: Node3D in Simulated.find_all(kind):
			if one.slot != slot:
				continue
			var half := Rules.HEART_HALF.y if one is Heart else 4.0
			var middle := one.global_position + Vector3(0.0, half, 0.0)
			if cam.is_position_behind(middle):
				continue
			var on_screen := cam.unproject_position(middle)
			var wide := cam.unproject_position(middle + cam.global_basis.x * (Rules.HEART_HALF.x if one is Heart else 5.0)).distance_to(on_screen)
			var d := on_screen.distance_to(at)
			if d < maxf(wide, 14.0) and d < near:
				near = d
				best = one
	return best


func _select_box(box: Rect2, add: bool) -> void:
	if not add:
		selected = []
	var inside := _own().filter(func(unit: Node3D) -> bool: return box.has_point(_on_screen(unit)) or box.has_point(get_viewport().get_camera_3d().unproject_position(middle(unit))))
	# A box around fighters leaves the workers among them to their tasks.
	var fighters := inside.filter(func(unit: Node3D) -> bool: return not unit is Worker)
	for unit: Node3D in inside if fighters.is_empty() else fighters:
		for mate: Node3D in mates(unit):
			if not selected.has(mate):
				selected.append(mate)


# Every unit of the same kind in view.
func _select_kind(like: Node3D) -> void:
	if not _commands(like):
		return
	var view := get_viewport().get_visible_rect()
	selected = _own().filter(func(unit: Node3D) -> bool: return unit.get_script() == like.get_script() and view.has_point(_on_screen(unit)))


# Every fighter. A deployed launcher is left out, or moving everyone would pack it up.
func select_all() -> void:
	selected = _own().filter(func(unit: Node3D) -> bool: return not unit is Worker and (not unit is Mlrs or not (unit as Mlrs).rooted()))
	if selected.is_empty():
		_refuse("No soldier in sight")


# The next worker with nothing to do, with the view turned to it.
func idle_worker() -> void:
	var waiting := Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.hp > 0 and _commands(w) and w.idle())
	if waiting.is_empty():
		_refuse("No idle worker")
		return
	waiting = waiting.filter(_seen)
	if waiting.is_empty():
		_refuse("Cloud or fog hides your idle worker")
		return
	_last_idle = waiting[(waiting.find(_last_idle) + 1) % waiting.size()]
	selected = [_last_idle]
	_rig.look_at_table(_last_idle.position)


# Twice in a row also turns the view to the group.
func recall(number: int) -> void:
	var units: Array = groups.get(number, []).map(_now).filter(func(unit: Variant) -> bool: return unit != null)
	groups[number] = units
	units = units.filter(func(unit: Node3D) -> bool: return selected.has(unit) or _seen(unit))
	if units.is_empty():
		_refuse("None of that group in sight")
		return
	selected = units.duplicate()
	if _last_group == number and Time.get_ticks_msec() - _last_group_ms < 400:
		if at_table():
			_rig.look_at_table(units[0].position)
	_last_group = number
	_last_group_ms = Time.get_ticks_msec()


func _on_screen(unit: Node3D) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(unit.global_position)


# The nearest thing to this spot on screen that a click can mean: a unit in sight.
func pick(at: Vector2, reach := PICK) -> Node3D:
	var me := Ui.me()
	if me == null:
		return null
	var best: Node3D = null
	for kind: Script in [Soldier, Worker, Humvee]:
		for unit: Node3D in Simulated.find_all(kind):
			if not unit.visible or (unit is Soldier and (unit as Soldier).ride != null) or (unit is Worker and (unit as Worker).ride != null) or unit.hp <= 0:
				continue
			if unit is Mlrs and not (unit as Mlrs).built() or unit == me.possessed or get_viewport().get_camera_3d().is_position_behind(unit.global_position):
				continue
			var d := minf(_on_screen(unit).distance_to(at), get_viewport().get_camera_3d().unproject_position(middle(unit)).distance_to(at) if _commands(unit) else INF)
			# An enemy in cloud or fog is not shown at all.
			if d < reach and (not _commands(unit) or _seen(unit)):
				reach = d
				best = unit
	return best


# What a worker can be put to work on at this spot on screen: metal, or an own plan or leaking pipe.
func site(at: Vector2) -> Node3D:
	var ground: Vector3 = _rig.ground(at)
	var slot := Ui.me().slot
	# Each with how far to its side the ground still counts as on it.
	var works: Array = []
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0:
			works.append([deposit, 2.0])
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal > 0:
			works.append([drop, 1.5])
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == slot and not bridge.built():
			works.append([bridge, 5.0])
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot and pipe.needs():
			works.append([pipe, 1.0])
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot and not mlrs.built():
			works.append([mlrs, 2.5])
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == slot and not trench.built():
			works.append([trench, 5.0])
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot == slot and machine.kind == 0 and machine.hp > 0:
			works.append([machine, 5.0])
	var best: Node3D = null
	var reach := PICK_TOUCH
	for work: Array in works:
		var spot: Vector3 = (work[0] as Pipe).near_point(ground) if work[0] is Pipe else work[0].position
		if get_viewport().get_camera_3d().is_position_behind(WarView.on_ground(spot)):
			continue
		var d := get_viewport().get_camera_3d().unproject_position(WarView.on_ground(spot)).distance_to(at)
		var off: Vector3 = (work[0] as Trench).local(ground) if work[0] is Trench else ground - spot
		if absf(off.x) <= work[1] and absf(off.z) <= (5.0 if work[0] is Machine else 2.5):
			d = 0.0
		elif work[0] is Machine:
			# Ground beside it is for walking.
			continue
		if d < reach:
			reach = d
			best = work[0]
	return best


# ---- Orders

# What a right click on this does for the selection. "" is a plain move.
func verb(target: Node3D) -> String:
	if selected.is_empty() or target == null:
		return ""
	var me := Ui.me()
	var walkers := selected.any(func(unit: Node3D) -> bool: return unit is Soldier)
	if walkers and ((target is Soldier and (target as Soldier).team_slot != me.slot) or (target is Worker and (target as Worker).team_slot != me.slot)):
		return "Attack"
	if (target is Heart or target is Machine or target is Humvee) and target.slot != me.slot and not _charged().is_empty():
		return "Blow up"
	if target is Humvee and (target as Humvee).slot == me.slot and (target as Humvee).boardable() and (walkers or not target is Mlrs and not workers().is_empty()):
		return "Get in"
	if target is Mlrs and (target as Mlrs).slot == me.slot and selected.any(func(unit: Node3D) -> bool: return unit is Humvee and not unit is Mlrs):
		return "Supply"
	return ""


# Whether a click here means the launcher, and not the work that is near it as well.
func serves(launcher: Node3D, work: Node3D, ground: Vector3) -> bool:
	return work == null or Rules.apart(launcher.position, ground) <= Rules.apart(work.position, ground)


# Whatever this sends is added to what the units have to do, if later is true.
func chained(later: bool, what: Callable) -> void:
	by_hand.emit(selected)
	if later:
		Simulated.send_command(Ui.me().send_chain, [true])
	what.call()
	if later:
		Simulated.send_command(Ui.me().send_chain, [false])


func order(at: Vector2, later := false) -> void:
	chained(later, _order.bind(at))


func _order(at: Vector2) -> void:
	if selected.is_empty():
		if building != null and building == forge():
			var spot: Vector3 = _rig.ground(at)
			Simulated.send_command(Ui.me().order_rally, [spot])
			_flash(spot, Ui.GOOD)
			return
		_refuse("Select units first")
		return
	var target := pick(at)
	if target == null:
		target = building_at(at, 1 - Ui.me().slot)
	var what := verb(target)
	var ground: Vector3 = _rig.ground(at)
	if what == "" or what == "Supply":
		var hands := workers()
		var work := site(at)
		if what == "Supply" and serves(target, work, ground):
			work = null
			ground = target.position
		if work is Machine:
			operate()
			return
		if work == null and not hands.is_empty() and _pond(ground) != Vector3.INF:
			_boil(hands, _pond(ground))
			return
		if hands.is_empty() or work == null:
			if work_verb(work) == "Haul":
				# A tap beside the metal means the metal.
				ground = work.position
				if not Simulated.find_all(Worker).any(func(w: Worker) -> bool: return w.team_slot == Ui.me().slot and (w.task == "O" or selected.has(w.ride) or selected.has(w.board_for))):
					_refuse("Workers have to load it: let some ride along, or send them to the metal")
			_go(selected, work, ground)
			return
		_assign(hands, work, ground)
		var others := selected.filter(func(unit: Node3D) -> bool: return not unit is Worker)
		if not others.is_empty():
			_go(others, work, work.position if work is Deposit or work is Pickup else ground)
		return
	var me := Ui.me()
	var soldiers := selected.filter(func(unit: Node3D) -> bool: return unit is Soldier)
	_flash(target.position, Ui.BAD if what in ["Attack", "Blow up"] else Ui.GOOD)
	if what == "Blow up":
		_blow_up(target)
		return
	if what == "Attack":
		for soldier: Soldier in soldiers:
			Simulated.send_command(me.send_attack if target is Soldier else me.send_attack_worker, [soldier, target])
		return
	_board(target)


func _charged() -> Array:
	return selected.filter(func(unit: Node3D) -> bool: return unit is Soldier and (unit as Soldier).charge)


# Each soldier with a charge plants it at the near side of this. The rest stay where they are.
func _blow_up(target: Node3D) -> void:
	var rules: Rules = Simulated.find_all(Rules)[0]
	for soldier: Soldier in _charged():
		var spots := rules.plant_spot(target, soldier.position)
		Simulated.send_command(Ui.me().send_plant, [soldier, spots[0], spots[1]])


# Fills the seats of this one with the nearest, a soldier for the wheel first. Those left over go to the next humvees around it.
func _board(target: Humvee) -> void:
	var me := Ui.me()
	var rides: Array = [target]
	if not target is Mlrs:
		var others: Array = Simulated.find_all(Humvee).filter(func(h: Humvee) -> bool: return h != target and not h is Mlrs and h.slot == me.slot and h.belt <= 0.0 and h.flat(target.position) <= OVERFLOW)
		others.sort_custom(func(a: Humvee, b: Humvee) -> bool: return a.flat(target.position) < b.flat(target.position))
		rides += others
	var left: Array = selected.filter(func(unit: Node3D) -> bool: return unit is Soldier or unit is Worker and not target is Mlrs)
	left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.flat(target.position) < b.flat(target.position))
	for ride: Humvee in rides:
		var free := ride.seats() - ride.people() - ride.coming()
		if ride.driver == null and ride.coming() == 0:
			var first := left.find_custom(func(unit: Node3D) -> bool: return unit is Soldier)
			if first > 0:
				left.push_front(left.pop_at(first))
			elif first < 0 and ride == target:
				_refuse("Only a soldier can drive it")
		while free > 0 and not left.is_empty():
			var one: Node3D = left.pop_front()
			Simulated.send_command(me.send_board if one is Soldier else me.send_board_worker, [one, ride])
			free -= 1
	if not left.is_empty():
		_refuse("No seat for %d" % left.size())


func workers() -> Array:
	return selected.filter(func(unit: Node3D) -> bool: return unit is Worker)


# What a right click puts the selected workers to there. "" where there is no work.
# The middle of the pond at this spot, or INF.
func _pond(at: Vector3) -> Vector3:
	if Air.pond_at(at) > 1.0:
		return Vector3.INF
	var near := Air.pond_near(at)
	var spot := Air.pond_spots()[near / 2]
	return Vector3(spot.x if near % 2 == 0 else -spot.x, 0.0, spot.z)


func _boil(hands: Array, pond: Vector3) -> void:
	if int(_director().oil_bank.get(Ui.me().slot, 0)) <= 0 and hands.all(func(hand: Worker) -> bool: return hand.carry_oil == 0):
		_refuse("Boiling a pond burns oil, and the base has none")
		return
	for hand: Worker in hands:
		Simulated.send_command(Ui.me().send_boil, [hand, pond])
	_flash(pond, Ui.GOOD)


func work_verb(work: Node3D) -> String:
	if work == null and not workers().is_empty() and _pond(_rig.pointer()) != Vector3.INF:
		return "Boil"
	if work is Machine and selected.any(func(unit: Node3D) -> bool: return unit is Worker or unit is Soldier):
		return "Operate"
	if (work is Deposit or work is Pickup) and workers().is_empty() and selected.any(func(unit: Node3D) -> bool: return unit is Humvee and not unit is Mlrs):
		return "Haul"
	if work == null or workers().is_empty() and (plan_kind(work) == "" or not selected.any(_crewed)):
		return ""
	if work is Pipe and (work as Pipe).built():
		return "Patch"
	return "Mine" if work is Deposit or work is Pickup else "Build"


# Sends one of the selected to the terminal of the forge: a worker, or else the nearest soldier.
func operate() -> void:
	var me := Ui.me()
	var post := Rules.post(me.slot)
	var soldiers := selected.filter(func(unit: Node3D) -> bool: return unit is Soldier)
	soldiers.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.flat(post) < b.flat(post))
	if not workers().is_empty():
		Simulated.send_command(me.send_operate, [workers()[0]])
	elif not soldiers.is_empty():
		Simulated.send_command(me.send_move, [soldiers[0], post])
	else:
		_refuse("Select a worker or a soldier first")
		return
	_flash(post, Ui.GOOD)


func _assign(hands: Array, work: Node3D, at: Vector3) -> void:
	var me := Ui.me()
	for hand: Worker in hands:
		if (work is Deposit or work is Pickup) and not hand.can_reach(work.position):
			_refuse("No bridge to that side")
			return
		if work is Deposit:
			Simulated.send_command(me.send_mine, [hand, work])
		elif work is Pickup:
			Simulated.send_command(me.send_take, [hand, work])
		elif work is Trench:
			Simulated.send_command(me.send_dig, [hand, work])
		else:
			Simulated.send_command(me.send_build, [hand, plan_kind(work)])
	# A pipe is long: show the leak, or the part of the plan that was meant.
	var spot := work.position
	if work is Pipe:
		spot = (work as Pipe).tear if (work as Pipe).built() else (work as Pipe).near_point(at)
	_flash(spot, Ui.GOOD)


# The letter of the plan this is, or "".
static func plan_kind(work: Node3D) -> String:
	return "B" if work is Bridge else "P" if work is Pipe else "T" if work is Trench else "M" if work is Mlrs else ""


# A humvee with a worker in it, or on the way there.
func _crewed(unit: Node3D) -> bool:
	return unit is Humvee and not unit is Mlrs and Simulated.find_all(Worker).any(func(w: Worker) -> bool: return w.ride == unit or w.board_for == unit)


# Humvees with workers aboard build the plan there. All others go to the spot.
func _go(units: Array, work: Node3D, at: Vector3) -> void:
	var kind := plan_kind(work)
	var crewed := units.filter(_crewed) if kind != "" else []
	for ride: Humvee in crewed:
		Simulated.send_command(Ui.me().send_build_ride, [ride, kind])
	var others := units.filter(func(unit: Node3D) -> bool: return not crewed.has(unit))
	if kind != "" and others.any(func(unit: Node3D) -> bool: return unit is Humvee and not unit is Mlrs):
		_refuse("Workers have to build it: let some ride along")
	if others.is_empty():
		_flash(at, Ui.GOOD)
	else:
		_move(others, at)


# Units sent to one spot stand side by side there, so they do not push for the same place.
func _move(units: Array, at: Vector3) -> void:
	var me := Ui.me()
	var wide := ceili(sqrt(units.size()))
	for i in units.size():
		var spot := at + Vector3(float(i / wide) - (ceilf(float(units.size()) / wide) - 1.0) * 0.5, 0.0, float(i % wide) - (wide - 1.0) * 0.5) * GAP
		Simulated.send_command(me.send_move if units[i] is Soldier else me.send_walk if units[i] is Worker else me.send_drive, [units[i], spot])
	_flash(at, Ui.GOOD)


func hold() -> void:
	for unit: Node3D in selected:
		if unit is Soldier:
			Simulated.send_command(Ui.me().send_hold, [unit])
		elif unit is Worker:
			Simulated.send_command(Ui.me().send_rest, [unit])
		else:
			Simulated.send_command(Ui.me().send_drive, [unit, unit.position])


func get_out() -> void:
	for unit: Node3D in selected:
		if unit is Humvee:
			Simulated.send_command(Ui.me().send_leave_ride, [unit])


func deploy() -> void:
	for unit: Node3D in selected:
		if unit is Mlrs:
			Simulated.send_command(Ui.me().send_deploy, [unit])


# The launcher of this side, picked or not: there is only one.
func fire(all: bool) -> void:
	var mlrs := _director().built_mlrs(Ui.me().slot)
	# An order to aim that is still on its way counts.
	if mlrs == null or not mlrs.aimed and not Ui.me().spoken.any(func(order: Commander.Spoken) -> bool: return order.what == "aim"):
		_refuse("Aim an MLRS first")
	elif mlrs.driver == null:
		_refuse("The MLRS has no crew")
	elif _empty(mlrs):
		_refuse(NO_ROCKETS)
	else:
		Simulated.send_command(Ui.me().send_fire, [mlrs, all])


# ---- Orders from inside a soldier

# Who an order from here is for: those who follow the player, or else those who were selected at the table.
func listeners() -> Array:
	var me := Ui.me()
	var squad: Array = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.hp > 0 and one.ride == null and one.duty == Soldier.Duty.FOLLOW and one.leader == me.possessed)
	return squad if not squad.is_empty() else selected.filter(func(one: Node3D) -> bool: return one != me.possessed and one != me.possessed.ride)


# The enemy at the crosshair: a unit in plain sight, or a building. Null for anything else.
func aimed_at() -> Node3D:
	var middle := get_viewport().get_visible_rect().size * 0.5
	var unit := pick(middle)
	var me := Ui.me()
	if unit != null and (unit.slot if unit is Humvee else unit.team_slot) != me.slot and me.possessed.sees((unit as Soldier).seen_at() if unit is Soldier else unit.position):
		return unit
	return building_at(middle, 1 - me.slot)


# What field_order() would do now, for the prompt. "" when nobody listens.
func field_verb() -> String:
	var who := listeners()
	if who.is_empty():
		return ""
	var was := selected
	selected = who
	var what := verb(aimed_at())
	selected = was
	return what.to_lower() if what in ["Attack", "Blow up"] else "go there"


# Whoever listens does what makes sense at the crosshair. On bare ground they go there and hold it.
func field_order() -> void:
	if not on_radio() or at_table():
		return
	var who := listeners()
	if who.is_empty():
		_refuse("Nobody listens: call a squad, or pick a group")
		return
	var was := selected
	selected = who
	by_hand.emit(who)
	var foe := aimed_at()
	var what := verb(foe)
	if what == "Blow up":
		_blow_up(foe)
		_flash(foe.position, Ui.BAD)
	elif what == "Attack":
		for one: Node3D in who:
			if one is Soldier:
				Simulated.send_command(Ui.me().send_attack if foe is Soldier else Ui.me().send_attack_worker, [one, foe])
		_flash(foe.position, Ui.BAD)
	elif _rig.sight().y > 0.1:
		_refuse("Look at the ground or an enemy")
	else:
		_move(who, _rig.pointer())
	selected = was


# The own soldier nearest to the last trouble the view was turned to.
func _rescuer() -> Node3D:
	if trouble == Vector3.ZERO or Time.get_ticks_msec() > trouble_until:
		return null
	var best: Node3D = null
	for one: Soldier in Simulated.find_all(Soldier):
		if one.hp > 0 and one.belt <= 0.0 and _commands(one) and _seen(one) and (best == null or one.flat(trouble) < (best as Soldier).flat(trouble)):
			best = one
	return best


# Steps into the unit under the pointer, or after a look at trouble into the nearest one there, or else the first selected one.
func possess(unit: Node3D = null) -> void:
	if not _commands(unit) or unit is Worker:
		unit = _rescuer()
	if not _commands(unit) or unit is Worker:
		var bodies := selected.filter(func(one: Node3D) -> bool: return not one is Worker)
		unit = null if bodies.is_empty() else bodies[0]
	if unit == null:
		_refuse("Point at a soldier")
		return
	if unit is Humvee and (unit as Humvee).driver == null:
		_refuse("Nobody drives it")
		return
	stepping = Time.get_ticks_msec() + 600
	Simulated.send_command(Ui.me().take_unit, [(unit as Humvee).driver if unit is Humvee else unit])


# ---- Building and training

func train(kind: String, count := 1) -> void:
	for i in count:
		Simulated.send_command(Ui.me().order_unit, [kind])


# A finished MLRS is aimed instead of planned again.
func build(kind: String) -> void:
	start("aim" if kind == "M" and _director().built_mlrs(Ui.me().slot) != null else kind)


# The same key or button again puts it away.
func start(what: String) -> void:
	placing = "" if placing == what else what
	box_from = Vector2.INF


# send is true to have the nearest idle worker build it.
func place(at: Vector2, send := false) -> void:
	var spot: Vector3 = _rig.ground(at)
	if placing == "T":
		_place_trench(spot, send)
		return
	var why := place_error(spot)
	if why != "":
		_refuse(why)
		return
	var me := Ui.me()
	match placing:
		"aim":
			Simulated.send_command(me.order_aim, [spot])
		"burst":
			Simulated.send_command(me.order_burst, [spot])
		"rally":
			Simulated.send_command(me.order_rally, [spot])
		"ping":
			ping(spot)
		_:
			Simulated.send_command(me.order_plan, [placing, spot])
			_build_it(spot, send)
	if placing != "ping":
		_flash(spot, Ui.GOOD)
	placing = ""


# The workers that are selected, on foot or in a humvee, go and build what is planned. Without any the plan waits, and nobody leaves
# what they do. With send the nearest idle one goes.
func _build_it(at: Vector3, send: bool) -> void:
	if send and workers().is_empty() and not selected.any(_crewed):
		var idle := Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.hp > 0 and _commands(w) and w.idle())
		idle.sort_custom(func(a: Worker, b: Worker) -> bool: return a.flat(at) < b.flat(at))
		if not idle.is_empty():
			Simulated.send_command(Ui.me().send_build, [idle[0], placing])
		elif not Simulated.find_all(Worker).any(func(w: Worker) -> bool: return _commands(w) and w.task == placing):
			_refuse("Planned, but no worker is idle")
		return
	for hand: Worker in workers():
		if hand.task != placing or placing != "T":
			Simulated.send_command(Ui.me().send_build, [hand, placing])
	for ride: Humvee in selected.filter(_crewed):
		if ride.builds != placing:
			Simulated.send_command(Ui.me().send_build_ride, [ride, placing])


# The first click starts a line. Each one after it plans trenches up to there, and goes on from the end of them.
func _place_trench(at: Vector3, send: bool) -> void:
	var me := Ui.me()
	if trench_from == Vector3.INF:
		if Rules.bank(at) * (1.0 if me.slot == 0 else -1.0) < Rules.RIVER_HX:
			_refuse("Your side of the river only")
		else:
			trench_from = _director().trench_start(at)
		return
	var facing := _director().trench_facing(trench_from, at)
	var spots := _director().trench_run(me.slot, trench_from, at)
	_fitting(spots, facing)
	if trench_count == 0:
		_refuse(trench_why)
		return
	Simulated.send_command(me.order_trench, [trench_from, at])
	_build_it(at, send)
	trench_from = spots[-1] + Vector3(facing.x, 0.0, facing.y) * Rules.TRENCH_STEP * 0.5
	_flash(trench_from, Ui.GOOD)


# Which of these trenches can be planned. Counts them, and keeps the reason of the first that cannot.
func _fitting(spots: Array[Vector3], facing: Vector2) -> Array[bool]:
	var fits: Array[bool] = []
	trench_count = 0
	trench_why = "No more trenches" if spots.is_empty() else ""
	for spot in spots:
		var why := _director().trench_error(Ui.me().slot, spot, facing)
		fits.append(why == "")
		if why == "":
			trench_count += 1
		elif trench_why == "":
			trench_why = why
	return fits


# Takes back the trench plan at this spot.
func unplan(at: Vector3) -> void:
	var trench := _director().trench_plan(Ui.me().slot, at)
	if trench == null:
		_refuse("Point at a trench plan")
	elif trench.metal > 0:
		_refuse("Workers already started it")
	else:
		Simulated.send_command(Ui.me().order_unplan, [at])


func place_error(at: Vector3) -> String:
	var slot := Ui.me().slot
	if absf(at.x) > Rules.TABLE_HX or absf(at.z) > Rules.TABLE_HZ:
		return "Off the table"
	if placing == "aim" or placing == "burst":
		var mlrs := _director().built_mlrs(slot)
		if placing == "burst" and mlrs != null and _empty(mlrs):
			return NO_ROCKETS
		return "" if mlrs != null and mlrs.in_range(at) else "Out of range. Drive the MLRS closer"
	if placing == "rally" or placing == "ping":
		return ""
	if placing == "T":
		return trench_why
	return _director().plan_error(slot, placing, at)


func _empty(mlrs: Mlrs) -> bool:
	return mlrs.left <= 0 and mlrs.arms < Rules.ROCKET_ARMS


func ping(at: Vector3) -> void:
	var me := Ui.me()
	if me != null:
		Simulated.send_command(me.show_ping, [at])


func emote(kind: FocusHead.Emote) -> void:
	var me := Ui.me()
	if me != null:
		Simulated.send_command(me.show_emote, [int(kind)])


func _director() -> MatchDirector:
	return Simulated.find_all(MatchDirector)[0]


func _refuse(why: String) -> void:
	refusal = why
	_refusal_left = 1.5


func _flash(at: Vector3, color: Color) -> void:
	flashes.append({"at": WarView.on_ground(at), "color": color, "left": 0.6})


# The see-through shape of what is being placed, green where it can go and red where it cannot.
func _show_ghost() -> void:
	_show_range()
	for kind: String in _ghost:
		(_ghost[kind] as Node3D).visible = kind == placing
	if placing == "" or placing == "ping":
		return
	if not _ghost.has(placing):
		_ghost[placing] = _make_ghost(placing)
		add_child(_ghost[placing])
	var ghost := _ghost[placing] as MeshInstance3D
	var at: Vector3 = _rig.pointer()
	if placing == "T":
		_show_line(ghost, at)
		return
	var fits := place_error(at) == ""
	# A block stands on the ground. A ring finds it by itself.
	ghost.position = (WarView.on_ground(_director().plan_spot(Ui.me().slot, placing, at)) if placing in BUILDS.values() else at * GROUND) + Vector3(0.0, 0.1, 0.0)
	if placing == "P":
		_show_pipe(ghost)
	Fx.tint(ghost, Color(Ui.GOOD if fits else Ui.BAD, 0.6))


# How far the own launcher reaches, while it is being aimed or is selected.
func _show_range() -> void:
	_reach.visible = false
	var me := Ui.me()
	if me == null or not at_table():
		return
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == me.slot and mlrs.built() and (placing == "aim" or placing == "burst" or selected.has(mlrs)):
			_reach.visible = true
			_reach.position = mlrs.global_position * GROUND + Vector3(0.0, 0.1, 0.0)


# Each trench of the line to the pointer, green where it fits and red where it does not. Before a line starts, only where it would.
func _show_line(ghost: MeshInstance3D, at: Vector3) -> void:
	var director := _director()
	var from := director.trench_start(at) if trench_from == Vector3.INF else trench_from
	var now := [from, at.snapped(Vector3.ONE * 0.2), Simulated.find_all(Trench).size(), trench_from]
	var foot := WarView.on_ground(from)
	if now == _drawn and ghost.position.is_equal_approx(foot + Vector3(0.0, 0.1, 0.0)):
		return
	_drawn = now
	ghost.position = foot + Vector3(0.0, 0.1, 0.0)
	trench_count = 0
	trench_why = "Your side of the river only" if trench_from == Vector3.INF and Rules.bank(at) * (1.0 if Ui.me().slot == 0 else -1.0) < Rules.RIVER_HX else ""
	var pieces: Array[Transform3D] = []
	var colors: Array[Color] = []
	if trench_from != Vector3.INF:
		var facing := director.trench_facing(from, at)
		var turn := Basis(Vector3.UP, atan2(-facing.y, facing.x)) * Basis.from_scale(Vector3(Rules.TRENCH_STEP - 0.4, 0.6, Rules.TRENCH_HALF.z * 2.0))
		var spots := director.trench_run(Ui.me().slot, from, at)
		var fits := _fitting(spots, facing)
		for i in spots.size():
			var lies := WarView.tip(spots[i], Basis(turn.get_rotation_quaternion()), Vector2(Rules.TRENCH_STEP * 0.5, 1.2))
			pieces.append(Transform3D(lies * Basis.from_scale(turn.get_scale()), WarView.on_ground(spots[i]) - foot))
			colors.append(Color(Ui.GOOD if fits[i] else Ui.BAD, 0.6))
	(ghost.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, 0.8)
	_lay_ghost(ghost, pieces, colors)


# The whole way of a planned pipe. The preview's own block marks the pump.
func _show_pipe(ghost: MeshInstance3D) -> void:
	var rules := Simulated.find_all(Rules)[0] as Rules
	var line: Array[Vector3] = rules.pipe_route(Ui.me().slot, ghost.position.z)
	var ramps := rules.pipe_ramps(line)
	var pieces: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(1, line.size()):
		for bit in PipeView.over_hills(line[i - 1], line[i]):
			if pieces.size() < PipeView.MOST:
				var over := ramps.any(func(ramp: Vector3) -> bool: return Vector2(bit.origin.x - ramp.x, bit.origin.z - ramp.z).length() < 1.0)
				pieces.append(Transform3D(bit.basis * Basis.from_scale(Vector3(PipeView.PIECE, 0.6, Rules.RAMP_HALF.z * 2.0 if over else 1.2)), bit.origin - ghost.position))
				colors.append(Color.WHITE)
	_lay_ghost(ghost, pieces, colors)


# Boxes beside the preview's own block, each in its color.
func _lay_ghost(ghost: MeshInstance3D, pieces: Array[Transform3D], colors: Array[Color]) -> void:
	if ghost.get_child_count() == 0:
		var made := MultiMeshInstance3D.new()
		made.multimesh = MultiMesh.new()
		made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		made.multimesh.use_colors = true
		made.multimesh.mesh = BoxMesh.new()
		made.multimesh.instance_count = PipeView.MOST
		made.material_override = ghost.material_override
		ghost.add_child(made)
	var many := (ghost.get_child(0) as MultiMeshInstance3D).multimesh
	many.visible_instance_count = pieces.size()
	for i in pieces.size():
		many.set_instance_transform(i, pieces[i])
		many.set_instance_color(i, colors[i])


func _make_ghost(kind: String) -> MeshInstance3D:
	if kind == "aim":
		return Fx.make_ring(Rules.MLRS_SCATTER, 0.6, Ui.GOOD)
	if kind == "burst":
		return Fx.make_ring(Air.BURST, 0.6, Ui.GOOD)
	if kind == "rally":
		return Fx.make_ring(3.0, 0.6, Ui.GOOD)
	var ghost := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = {
		"B": Vector3(Rules.BRIDGE_HX * 2.0, 0.6, Rules.BRIDGE_HZ * 2.0),
		"P": Vector3(2.4, 1.6, 2.4),
		"M": Vector3(3.6, 2.2, 2.0),
		"T": Vector3(1.6, 1.0, 1.6),
	}[kind]
	ghost.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.vertex_color_use_as_albedo = true
	mat.render_priority = 2
	ghost.material_override = mat
	return ghost
