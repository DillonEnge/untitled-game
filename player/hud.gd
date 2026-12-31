extends CanvasLayer

# The match on screen: banks and hearts on top, map and command cards below, prompts while on foot, and alerts.

const KINDS := {"W": "Worker", "S": "Soldier", "H": "Humvee", "A": "Arms"}
const REFUSED := "Thick cloud or fog cuts the signal to that soldier"
const PLANS := {"B": "Bridge", "P": "Pipe", "M": "MLRS", "T": "Trench"}
const PLAN_COSTS := {"B": Rules.BRIDGE_COST, "P": Rules.PIPE_COST, "M": Rules.MLRS_COST, "T": Rules.TRENCH_COST}
# Which key each command has, shown on its button.
const KEYS := {"W": "Z", "S": "X", "H": "C", "A": "J"}
const ALERT_SEC := 4.0
# The same alert stays quiet this long after it was shown.
const QUIET_SEC := 8.0

var _root: Control
var _top: PanelContainer
var _bank: Label
var _arms: Label
var _army: Label
var _sky: Label
var _hearts := {}
var _menu_button: Button
var _map: Control
var _bottom: HBoxContainer
var _forge: PanelContainer
var _forge_line: Label
var _forge_bar: ProgressBar
var _queue: HBoxContainer
var _queued := "-"
var _train := {}
var _build := {}
var _strip: PanelContainer
var _picked: Label
var _picks := {}
var _groups: HBoxContainer
var _grouped := ""
var _idle: HBoxContainer
# Whether the last soldier the player was in died there.
var _died := false
var _help: Label
var _foot: PanelContainer
var _body: Label
var _prompts: Label
var _cross: Control
var _alerts: VBoxContainer
var _said := {}
# What the last frame saw, to tell what changed: unit to health, plan to finished, and the hearts.
var _health := {}
var _done := {}
var _heart := -1
var _players := 0
var _manned := false
var _low := false
@onready var _orders := get_node("../Orders") as Orders
@onready var _menu := get_node("../Menu")
@onready var _rig := get_node("../MacroRig")


func _ready() -> void:
	layer = 8
	_root = Control.new()
	_root.theme = Ui.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_top()
	_build_bottom()
	_build_strip()
	_build_foot()
	_map = preload("res://player/minimap.gd").new()
	add_child(_map)


func _build_top() -> void:
	_top = Ui.panel()
	_root.add_child(_top)
	var row := Ui.row(_top)
	row.add_theme_constant_override("separation", 14)
	_bank = Ui.label(row)
	_arms = Ui.label(row)
	_arms.mouse_filter = Control.MOUSE_FILTER_STOP
	_arms.tooltip_text = "The stock at your base: rounds for guns, rockets, and shots for the dome.\nThe forge makes more by itself from any metal over %d, up to %d. Order a box for more.\nSoldiers get theirs on their own. An MLRS needs a humvee sent to it, which then keeps bringing arms." % [Rules.METAL_KEEP, Rules.ARMS_CAP]
	_army = Ui.label(row, "", Ui.MUTED)
	_gap(row)
	for who: String in ["You", "Enemy"]:
		var bar := ProgressBar.new()
		bar.max_value = Rules.HEART_HP
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 24)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.tooltip_text = "The heart. Its glass breaks first, and after that it loses 1 every second."
		row.add_child(bar)
		var text := Ui.label(bar, "", Color.WHITE, 13)
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_outline_color", Color.BLACK)
		text.add_theme_constant_override("outline_size", 4)
		_hearts[who] = {"bar": bar, "text": text}
	_gap(row)
	_sky = Ui.label(row, "", Ui.MUTED)
	_menu_button = Ui.button(row, "Menu", func() -> void: _menu.toggle(), "Esc")


func _gap(row: HBoxContainer) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)


func _build_bottom() -> void:
	_bottom = HBoxContainer.new()
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_theme_constant_override("separation", 8)
	_root.add_child(_bottom)
	_forge = Ui.panel()
	_bottom.add_child(_forge)
	var forge := VBoxContainer.new()
	_forge.add_child(forge)
	var head := Ui.row(forge)
	Ui.label(head, "FORGE", Ui.ACCENT, Ui.SMALL)
	_forge_line = Ui.label(head, "", Ui.MUTED, Ui.SMALL)
	var units := Ui.row(forge)
	for kind: String in KINDS:
		var cost := Rules.HUMVEE_METAL if kind == "H" else Rules.BOX_METAL if kind == "A" else Rules.UNIT_METAL
		_train[kind] = Ui.card(units, KINDS[kind], func() -> void: _orders.train(kind, 5 if Input.is_key_pressed(KEY_SHIFT) else 1),
			("A box of %d arms for the base.\n" % Rules.BOX_ARMS if kind == "A" else "") + "Costs %d metal, taken when it is done. Fuel makes it faster. Shift queues 5." % cost)
		(_train[kind].get_node("Sub") as Label).text = _key(KEYS[kind]) + "%d metal" % cost
	_forge_bar = ProgressBar.new()
	_forge_bar.max_value = 1.0
	_forge_bar.show_percentage = false
	_forge_bar.custom_minimum_size.y = 5
	_forge_bar.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 2, 0, 0, Color.TRANSPARENT))
	forge.add_child(_forge_bar)
	_queue = Ui.row(forge)
	_queue.custom_minimum_size.y = 24
	_queue.add_theme_constant_override("separation", 2)

	var works := Ui.panel()
	_bottom.add_child(works)
	var build := VBoxContainer.new()
	works.add_child(build)
	Ui.label(build, "BUILD", Ui.ACCENT, Ui.SMALL)
	var plans := Ui.row(build)
	for kind: String in PLANS:
		_build[kind] = Ui.card(plans, PLANS[kind], func() -> void: _orders.build(kind), {
			"B": "The only way over the river.",
			"P": "Brings oil to the base. Oil becomes fuel, and fuel makes units faster.",
			"M": "Fires rockets at any ground in reach, one or all %d at once, while deployed with a soldier in it. That many cost %d arms from its own rack, which holds %d. Send a humvee to it, and it keeps bringing more. It drives when packed up." % [Rules.SALVO, Rules.SALVO_ARMS, Rules.MLRS_ARMS],
			"T": "Low cover on your side.",
		}[kind])
	Ui.label(build, "Workers build and mine what you send them to", Ui.MUTED, Ui.SMALL)


# The key in front of a button's small line. A touch screen has no keys.

func _key(key: String) -> String:
	return "" if _touching() else key + "  "


func _build_strip() -> void:
	_strip = Ui.panel()
	_root.add_child(_strip)
	var row := Ui.row(_strip)
	_groups = Ui.row(row)
	_picked = Ui.label(row)
	_picks["possess"] = Ui.button(row, "Possess" + _hint("E"), func() -> void: _orders.possess(), "Step into it and fight yourself.")
	_picks["hold"] = Ui.button(row, "Hold" + _hint("H"), _orders.hold, "Stop here. Soldiers shoot what comes near, workers drop their task.")
	_picks["operate"] = Ui.button(row, "Run forge" + _hint("O"), _orders.operate, "Stand at the terminal of the forge. It makes nothing without an operator.")
	_picks["out"] = Ui.button(row, "Get out" + _hint("G"), _orders.get_out)
	_picks["deploy"] = Ui.button(row, "Deploy" + _hint("U"), _orders.deploy, "Raise the pod to fire, or lower it to drive.")
	_picks["one"] = Ui.button(row, "Fire 1" + _hint("Y"), _orders.fire.bind(false), "One rocket at the spot it is aimed at.")
	_picks["all"] = Ui.button(row, "Fire all" + _hint("Shift+Y"), _orders.fire.bind(true), "Every rocket it has loaded.")
	_picks["clear"] = Ui.button(row, "Clear" + _hint("Esc"), _orders.back)
	_idle = Ui.row(row)
	Ui.button(_idle, "All soldiers" + _hint("Q"), _orders.select_all)
	_picks["idle"] = Ui.button(_idle, "Idle worker" + _hint("I"), _orders.idle_worker, "The next worker with nothing to do.")
	_picks["rally"] = Ui.button(_idle, "Rally" + _hint("R"), _orders.start.bind("rally"), "Where new soldiers walk to.")
	_picks["ping"] = Ui.button(_idle, "Ping" + _hint("V"), _orders.start.bind("ping"), "Mark a spot for both players.")
	Ui.button(_idle, "Nod" + _hint("N"), _orders.emote.bind(FocusHead.Emote.NOD))
	Ui.button(_idle, "Shake" + _hint("K"), _orders.emote.bind(FocusHead.Emote.SHAKE))
	Ui.button(_idle, "Laugh" + _hint("L"), _orders.emote.bind(FocusHead.Emote.LAUGH))
	_help = Ui.label(_root, "", Ui.INK, 14)
	_help.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, 0.75), 6, 10, 3, Color.TRANSPARENT))


func _hint(key: String) -> String:
	return "" if _touching() else "  " + key


func _build_foot() -> void:
	_foot = Ui.panel()
	_root.add_child(_foot)
	_body = Ui.label(_foot)
	_prompts = Ui.label(_root, "", Ui.INK, 16)
	_prompts.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, 0.75), 6, 10, 3, Color.TRANSPARENT))
	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	_root.add_child(_cross)
	_alerts = VBoxContainer.new()
	_alerts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_alerts)


func _outline(label: Label) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)


# Four short lines round a dot. They part a little with each shot. Aimed, only the dot in the sight is left.
func _draw_cross() -> void:
	var hands: Node = _rig.get("hands")
	var aimed: float = hands.get("aimed")
	var middle := _cross.size * 0.5
	var gap := 6.0 + 7.0 * float(hands.get("kick"))
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_cross.draw_line(middle + way * (gap - 1.0), middle + way * (gap + 8.0), Color(0.0, 0.0, 0.0, 0.6 * (1.0 - aimed)), 4.0)
		_cross.draw_line(middle + way * gap, middle + way * (gap + 7.0), Color(Ui.INK, 1.0 - aimed), 2.0)
	_cross.draw_circle(middle, 2.6, Color(0.0, 0.0, 0.0, 0.5))
	_cross.draw_circle(middle, 1.6 + 0.6 * aimed, Ui.INK.lerp(Color(1.0, 0.2, 0.12), aimed))


func _touching() -> bool:
	var pad := get_node_or_null("../TouchPad") as CanvasLayer
	return pad != null and pad.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_SPACE and _orders.at_table() and _map.alert != Vector3.ZERO:
		_rig.look_at_table(_map.alert)


func _process(delta: float) -> void:
	var me := Ui.me()
	var director: MatchDirector = null
	for found: MatchDirector in Simulated.find_all(MatchDirector):
		director = found
	visible = me != null and director != null and not me.away and not _menu.over()
	if not visible:
		_forget()
		return
	var table := me.mode == Commander.Mode.TABLE
	var foot := me.mode == Commander.Mode.POSSESSED
	_bottom.visible = table
	_strip.visible = table
	_foot.visible = foot
	_cross.visible = foot and me.possessed != null and is_instance_valid(me.possessed) and me.possessed.ride == null
	_refresh_top(me, director)
	if table:
		_refresh_forge(me, director)
		_refresh_build(me)
		_refresh_strip()
	_refresh_help(me)
	_watch(me)
	_age_alerts(delta)
	_place(foot or me.mode == Commander.Mode.SPECTATING)


# ---- Layout

func _place(foot: bool) -> void:
	var view := _root.size
	var edge := Ui.EDGE
	_top.position = Vector2(edge, 6.0)
	_top.size = Vector2(view.x - edge * 2.0, 0.0)
	# A narrow screen keeps the banks, the hearts and the menu.
	_sky.visible = view.x > 760.0
	_army.visible = view.x > 1000.0
	for who: String in _hearts:
		_hearts[who].bar.custom_minimum_size.x = clampf(view.x * 0.15, 138.0, 170.0) if view.x > 760.0 else 100.0
	var under := _top.position.y + _top.size.y + 6.0
	_bottom.size = Vector2.ZERO
	var tall := maxf(_bottom.size.y, Vector2(196, 104).y)
	_map.position = Vector2(edge, under) if foot else Vector2(edge, view.y - edge - _map.size.y)
	_bottom.position = Vector2(edge * 2.0 + _map.size.x, view.y - edge - _bottom.size.y)
	# Too narrow for all of it: the map goes first, since the table shows the same.
	_map.visible = foot or _bottom.position.x + _bottom.size.x <= view.x - edge
	if not _map.visible:
		_bottom.position.x = edge
	_strip.size = Vector2.ZERO
	_strip.position = Vector2(edge, view.y - edge * 2.0 - tall - _strip.size.y)
	_foot.size = Vector2.ZERO
	_foot.position = Vector2((view.x - _foot.size.x) * 0.5, view.y - edge - _foot.size.y)
	_cross.size = Vector2(40, 40)
	_cross.position = (view - _cross.size) * 0.5
	_cross.queue_redraw()
	for text: Label in [_help, _prompts]:
		text.size = Vector2.ZERO
	_help.position = Vector2((view.x - _help.size.x) * 0.5, _strip.position.y - _help.size.y - 6.0 if _strip.visible else view.y * 0.5 + 40.0)
	_prompts.position = Vector2((view.x - _prompts.size.x) * 0.5, view.y * 0.64)
	_alerts.size = Vector2.ZERO
	_alerts.position = Vector2((view.x - _alerts.size.x) * 0.5, under)


# ---- Panels

func _write(label: Label, text: String, color := Ui.INK) -> void:
	label.text = text
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


func _refresh_top(me: Commander, director: MatchDirector) -> void:
	# A narrow screen leaves out the fuel, which the still shows too.
	var narrow := _root.size.x < 700.0
	_bank.text = "Metal %d   Oil %d L" % [director.metal_bank.get(me.slot, 0), director.oil_bank.get(me.slot, 0)] + ("" if narrow else "   Fuel %d L" % director.fuel_bank.get(me.slot, 0))
	var arms: int = director.arms_bank.get(me.slot, 0)
	_write(_arms, "Arms %d" % arms, Ui.BAD if arms < Rules.ARMS_KEEP else Ui.INK)
	if arms < Rules.ARMS_KEEP and director.arms_bank.has(me.slot):
		if not _low:
			_alert("Arms are low. The forge needs spare metal", Ui.BAD)
		_low = true
	elif arms > Rules.ARMS_KEEP * 3 / 2:
		_low = false
	var soldiers := Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot and s.hp > 0).size()
	var workers := Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.team_slot == me.slot and w.hp > 0)
	var resting := workers.filter(func(w: Worker) -> bool: return w.idle()).size()
	_army.text = "Soldiers %d   Workers %d" % [soldiers, workers.size()] + (" (%d idle)" % resting if resting > 0 else "")
	_picks["idle"].visible = resting > 0
	for heart: Heart in Simulated.find_all(Heart):
		var who := "You" if heart.slot == me.slot else "Enemy"
		var bar := _hearts[who].bar as ProgressBar
		bar.value = heart.hp
		if not bar.has_theme_stylebox_override("fill") or bar.get_meta("slot", -1) != heart.slot:
			bar.set_meta("slot", heart.slot)
			bar.add_theme_stylebox_override("fill", Ui.box(Ui.team(heart.slot).darkened(0.35), 4, 0, 0, Color.TRANSPARENT))
		_hearts[who].text.text = "%s %d" % [who, heart.hp] + ((" + %d glass" if _root.size.x > 760.0 else " + %d") % heart.glass_hp if heart.glass_hp > 0 else "")
	for air: Air in Simulated.find_all(Air):
		# How long the lamp stays up, or stays down.
		var today := fmod(air.hour, Air.DAY)
		var light := today < Air.LIGHT
		var seconds := int(Match.time)
		var clock := ""
		if Simulated.find_all(Commander).size() > 1:
			seconds = ceili(director.time_left)
			clock = " left"
			for minutes: int in [5, 1]:
				if seconds == minutes * 60:
					_alert("%d %s left. The stronger heart wins" % [minutes, "minutes" if minutes > 1 else "minute"], Ui.ACCENT)
		_sky.add_theme_color_override("font_color", Ui.BAD if clock != "" and seconds <= 60 else Ui.MUTED)
		_sky.text = "%s %ds   %d:%02d%s" % ["Day" if light else "Night", ceili((Air.LIGHT if light else Air.DAY) - today), seconds / 60, seconds % 60, clock]


func _refresh_forge(me: Commander, director: MatchDirector) -> void:
	var queue := str(director.forge_queue.get(me.slot, ""))
	var left: float = director.gen_left.get(me.slot, 0.0)
	var metal: int = director.metal_bank.get(me.slot, 0)
	# Arms it makes by itself from spare metal, see MatchDirector.tick_press().
	var making: float = director.press_left.get(me.slot, 0.0)
	_forge_bar.value = 0.0
	if not director.machines_up(me.slot):
		_write(_forge_line, "Forge or still is down", Ui.BAD)
	elif not director.forge_works(me.slot):
		_write(_forge_line, "No operator", Ui.BAD)
	elif queue == "" and making > 0.0:
		_write(_forge_line, "Making arms in %ds" % ceili(making), Ui.INK)
		_forge_bar.value = 1.0 - making / Rules.ARMS_SEC
	elif queue == "":
		_write(_forge_line, "Idle", Ui.MUTED)
	elif metal < director.unit_cost(queue[0]):
		_write(_forge_line, "%s waits for %d metal" % [KINDS[queue[0]], director.unit_cost(queue[0])], Ui.ACCENT)
	elif left > 0.0:
		_write(_forge_line, "%s in %ds" % [KINDS[queue[0]], ceili(left)], Ui.INK)
		_forge_bar.value = 1.0 - left / (Rules.GEN_SOLID if director.solid_only.get(me.slot, false) else Rules.GEN_BOTH)
	for kind: String in _train:
		(_train[kind] as Button).disabled = queue.length() >= Rules.FORGE_MAX
	if queue == _queued:
		return
	_queued = queue
	_empty(_queue)
	if queue == "":
		Ui.label(_queue, "Queue is empty", Ui.MUTED, Ui.SMALL)
	for i in queue.length():
		var chip := _chip(_queue, queue[i], func() -> void: Simulated.send_command(Ui.me().cancel_unit, [i]), "Cancel this %s" % KINDS[queue[i]].to_lower())
		chip.custom_minimum_size.x = 24


func _chip(row: Control, text: String, pressed: Callable, tip: String) -> Button:
	var chip := Ui.button(row, text, pressed, tip)
	chip.custom_minimum_size.y = 24
	chip.add_theme_font_size_override("font_size", Ui.SMALL)
	for state: String in ["normal", "hover", "pressed"]:
		var style := chip.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		chip.add_theme_stylebox_override(state, style)
	return chip


func _empty(row: Container) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


# Each plan shows its key and cost, then how far the workers are, then that it stands.
func _refresh_build(me: Commander) -> void:
	var states := {}
	for kind: String in PLANS:
		states[kind] = "%d metal" % PLAN_COSTS[kind]
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == me.slot:
			states["B"] = "Built" if bridge.built() else "%d/%d metal" % [bridge.metal, Rules.BRIDGE_COST]
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == me.slot:
			states["P"] = (("%d L/s" % roundi(Rules.PIPE_LITERS / Rules.PIPE_FLOW) if pipe.oil >= pipe.holds() else "Filling") if pipe.flowing() else "Leaks") if pipe.built() else "%d/%d metal" % [pipe.metal, Rules.PIPE_COST]
	var mlrs_up := false
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == me.slot:
			mlrs_up = mlrs.built()
			states["M"] = "%d/%d metal" % [mlrs.metal, Rules.MLRS_COST]
			if mlrs_up:
				states["M"] = Ui.mlrs_status(mlrs)
	var digging := 0
	var dug := 0
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == me.slot and not trench.built():
			digging += trench.metal
			dug += Rules.TRENCH_COST
	if dug > 0:
		states["T"] = "%d/%d metal" % [digging, dug]
	for kind: String in _build:
		var button := _build[kind] as Button
		(button.get_node("Sub") as Label).text = ("" if kind == "M" and mlrs_up else _key(kind)) + states[kind]
		button.toggle_mode = true
		button.set_pressed_no_signal(_orders.placing == kind or (kind == "M" and _orders.placing == "aim"))
	(_build["M"] as Button).text = "Aim MLRS" if mlrs_up else "MLRS"


func _refresh_strip() -> void:
	var units := _orders.selected
	var soldiers := units.filter(func(unit: Node3D) -> bool: return unit is Soldier).size()
	var launchers := units.filter(func(unit: Node3D) -> bool: return unit is Mlrs)
	var workers := _orders.workers()
	var rides := units.size() - soldiers - workers.size() - launchers.size()
	var words: PackedStringArray = []
	if soldiers > 0:
		words.append("1 soldier" if soldiers == 1 else "%d soldiers" % soldiers)
	if not workers.is_empty():
		words.append(_task_word(workers[0]) if workers.size() == 1 else "%d workers" % workers.size())
	if rides > 0:
		words.append("1 humvee" if rides == 1 else "%d humvees" % rides)
	if not launchers.is_empty():
		words.append("MLRS: " + Ui.mlrs_status(launchers[0]))
		(_picks["deploy"] as Button).text = _deploy_word(launchers[0]) + _hint("U")
	for name: String in ["deploy", "one", "all"]:
		_picks[name].visible = not launchers.is_empty()
	_picked.text = ", ".join(words)
	_picked.visible = not units.is_empty()
	for name: String in ["possess", "hold", "clear"]:
		_picks[name].visible = not units.is_empty()
	_picks["operate"].visible = not workers.is_empty()
	_picks["possess"].visible = units.size() > workers.size()
	_picks["out"].visible = rides > 0 or not launchers.is_empty()
	_idle.visible = units.is_empty()
	for name: String in ["rally", "ping"]:
		_picks[name].toggle_mode = true
		_picks[name].set_pressed_no_signal(_orders.placing == name)
	var tabs := ""
	for number in range(1, 10):
		var count: int = _orders.groups.get(number, []).filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and unit.hp > 0).size()
		if count > 0:
			tabs += "%d:%d " % [number, count]
	if tabs == _grouped:
		return
	_grouped = tabs
	_empty(_groups)
	for tab in tabs.split(" ", false):
		_chip(_groups, tab, _orders.recall.bind(int(tab.get_slice(":", 0))), "Group %s" % tab.get_slice(":", 0))


func _task_word(worker: Worker) -> String:
	if worker.task == "O":
		return "Worker, mining"
	if worker.task == "F":
		return "Forge operator"
	if worker.task != "":
		return "Worker, building: %s" % PLANS[worker.task]
	return "Worker, idle" if worker.idle() else "Worker, walking"


func _deploy_word(mlrs: Mlrs) -> String:
	return "Pack up" if mlrs.state == Mlrs.State.DEPLOYING or mlrs.state == Mlrs.State.DEPLOYED else "Deploy"


# ---- Help

func _refresh_help(me: Commander) -> void:
	var hints := bool(get_node("/root/Prefs").get("hints"))
	_help.text = ""
	_prompts.text = ""
	match me.mode:
		Commander.Mode.TABLE:
			_help.text = _table_help() if hints else ""
			_died = _died and me.cut_left > 0.0
			if me.cut_left > 0.0:
				_help.text = "Signal lost" if _died else "Signal lost. Your soldier holds its ground"
			elif me.refused > 0.0:
				_help.text = REFUSED
		Commander.Mode.SPECTATING:
			_help.text = "Your soldier died. Its signal is fading"
			_died = true
		Commander.Mode.POSSESSING:
			_help.text = ("Back" if _touching() else "Esc") + " cancels" if hints else ""
		Commander.Mode.POSSESSED:
			if me.possessed != null and is_instance_valid(me.possessed):
				_prompts.text = "    ".join(_foot_prompts(me)) if hints else ""
				_refresh_body(me)
				if me.refused > 0.0:
					_help.text = REFUSED
				elif me.fogged:
					_help.text = "Thick cloud or fog cuts your signal"
	_help.visible = _help.text != "" and not _menu.settings_open
	_prompts.visible = _prompts.text != "" and not _menu.settings_open


func _table_help() -> String:
	var pick := "Tap" if _touching() else "Click"
	var cancel := "" if _touching() else " Right-click cancels."
	match _orders.placing:
		"B":
			return "%s the river to place the bridge.%s" % [pick, cancel]
		"P":
			return "%s your side to lay the pipe.%s" % [pick, cancel]
		"T":
			if _orders.trench_from == Vector3.INF:
				return "%s your side to start a trench.%s" % [pick, cancel]
			if _touching():
				return "Tap where the trench goes next. Tap Trench to stop."
			return "Click where the trench goes next: %d metal. Right-click stops." % (_orders.trench_count * Rules.TRENCH_COST)
		"M":
			return "%s your side to place it.%s" % [pick, cancel]
		"aim":
			return "%s any ground inside the ring to aim the MLRS.%s" % [pick, cancel]
		"rally":
			return "%s where new soldiers should go.%s" % [pick, cancel]
		"ping":
			return "%s a spot to mark it for both players." % pick
	if not _orders.workers().is_empty() and _orders.workers().size() == _orders.selected.size():
		return "%s metal to mine it, a plan to build it, or the forge to run it." % ("Tap" if _touching() else "Right-click")
	if _orders.selected.is_empty() and _picks["idle"].visible:
		return "Your worker is idle. %s it, then %s metal or a plan." % ([pick, "tap"] if _touching() else [pick, "right-click"])
	if _touching():
		return "Tap a soldier to select it" if _orders.selected.is_empty() else "Tap ground to move, or an enemy to attack"
	if _orders.selected.is_empty():
		return "Click a soldier or drag a box to select. Wheel or hold F zooms, WASD looks around."
	return "Right-click to move or attack. E steps into the soldier."


# Only what would work right now.
func _foot_prompts(me: Commander) -> PackedStringArray:
	var out: PackedStringArray = []
	for air: Air in Simulated.find_all(Air):
		if air.in_pond(me.possessed.position):
			out.append("Water slows you")
		elif air.rains(me.possessed.position):
			out.append("Rain slows you")
	if me.possessed.ride != null:
		if me.possessed.ride is Mlrs:
			var mlrs := me.possessed.ride as Mlrs
			if mlrs.can_fire() and mlrs.left > 0:
				out.append(_prompt("Click", "Fire", "fire 1"))
				out.append(_prompt("R", "Deliver", "fire all %d" % mlrs.left))
			elif not mlrs.aimed:
				out.append("Aim it from the table first")
			out.append(_prompt("U", "Deploy", _deploy_word(mlrs).to_lower()))
		out.append(_prompt("E", "Ride", "get out"))
		return out
	if me.possessed.rounds <= 0:
		out.append("No rounds: go to your base or a humvee with some")
	if me.carry_metal < Rules.CARRY_CAP and (me.pile_near(false) != null or me.deposit_near() != null):
		out.append(_prompt("F", "Gather", "take metal"))
	elif me.carry_oil < Rules.CAN and (me.pile_near(true) != null or me.river_near()):
		out.append(_prompt("F", "Gather", "take oil"))
	if me.carry_metal + me.carry_oil > 0 and me.possessed.position.distance_to(me.base_position()) <= Rules.BASE_RANGE:
		out.append(_prompt("R", "Deliver", "store it"))
	elif me.carry_metal > 0 and me.bridge_near() != null:
		out.append(_prompt("R", "Deliver", "build the bridge"))
	if me.ride_near() != null:
		out.append(_prompt("E", "Ride", "get in"))
	var look: Vector3 = _rig.sight()
	if me.faces_head(look):
		out.append(_prompt("Q", "Hop", "return to the table"))
	elif me.hop_target(look) != null:
		out.append(_prompt("Q", "Hop", "hop into this soldier"))
	return out


func _prompt(key: String, button: String, what: String) -> String:
	return "%s: %s" % [button if _touching() else "[%s]" % key, what]


func _refresh_body(me: Commander) -> void:
	var body := me.possessed
	var words: PackedStringArray = ["Health %d/%d" % [body.hp, Rules.SOLDIER_HP], "Rounds %d/%d" % [body.rounds, Rules.ROUNDS], "Helmet on" if body.helmet else "No helmet"]
	if me.carry_metal > 0:
		words.append("Metal %d" % me.carry_metal)
	if me.carry_oil > 0:
		words.append("Oil %d L" % me.carry_oil)
	var squad := Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.duty == Soldier.Duty.FOLLOW and s.leader == body).size()
	if squad > 0:
		words.append("Squad %d" % squad)
	elif body.ride == null and not _touching():
		words.append("[G] squad")
	if not _touching():
		words.append("[Shift] zoom")
	if body.ride is Mlrs:
		words.append("MLRS %d/%d" % [body.ride.hp, Rules.MLRS_HP])
		words.append(Ui.mlrs_status(body.ride))
		words.append("Arms %d/%d" % [body.ride.arms, Rules.MLRS_ARMS])
	elif body.ride != null:
		words.append("Humvee %d/%d" % [body.ride.hp, Rules.HUMVEE_HP])
		words.append("Arms %d/%d" % [body.ride.arms, Rules.HUMVEE_ARMS])
	if body.ride != null:
		words.append("Fuel %d%%" % ceili(100.0 * body.ride.tank / Rules.TANK))
	_write(_body, "    ".join(words), Ui.BAD if body.hp <= 1 or body.rounds <= Rules.ROUNDS / 4 else Ui.INK)


# ---- Alerts

# Compares this frame with the last one. Only the player's own side is told, so nothing hidden leaks.
func _watch(me: Commander) -> void:
	var first := _heart < 0
	var health := {}
	for kind: Script in [Soldier, Worker]:
		for unit: Node3D in Simulated.find_all(kind):
			if unit.team_slot != me.slot or unit.hp <= 0:
				continue
			var name := "Soldier" if unit is Soldier else "Worker"
			health[unit.get_instance_id()] = [unit.hp, name, unit.position]
			var was: Array = _health.get(unit.get_instance_id(), [])
			if was.is_empty() and not first:
				_alert("%s ready" % name, Ui.GOOD, unit.position)
			elif not was.is_empty() and unit.hp < was[0] and unit != me.possessed:
				_alert("%s under attack" % name, Ui.BAD, unit.position)
	for id: int in _health:
		if not health.has(id):
			_alert("%s lost" % _health[id][1], Ui.BAD, _health[id][2])
	_health = health
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == me.slot:
			var now := heart.hp + heart.glass_hp
			if not first and now < _heart:
				_alert("Your heart is under attack" if heart.glass_hp > 0 else "Your heart is failing", Ui.BAD, heart.position)
			_heart = now
	for kind: Script in [Bridge, Pipe, Mlrs, Trench]:
		for work: Node3D in Simulated.find_all(kind):
			if work.slot == me.slot and work.built() and not _done.has(work.get_instance_id()):
				_done[work.get_instance_id()] = true
				# A line of trenches is told once, when it is all dug.
				if not first and not (work is Trench and Simulated.find_all(Trench).any(func(other: Trench) -> bool: return other.slot == me.slot and not other.built())):
					_alert("%s finished" % str(kind.get_global_name()), Ui.GOOD, work.position)
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == me.slot:
			if _manned and mlrs.driver == null:
				_alert("MLRS has no crew", Ui.BAD, mlrs.position)
			_manned = mlrs.driver != null
	var players := Simulated.find_all(Commander).size()
	if not first and players != _players:
		_alert("The other player joined" if players > _players else "The other player left", Ui.INK)
	_players = players


func _forget() -> void:
	_health.clear()
	_done.clear()
	_heart = -1
	_players = 0
	_manned = false
	_low = false


func _alert(text: String, color: Color, at := Vector3.ZERO) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said.get(text, -100000)) < QUIET_SEC * 1000.0:
		return
	_said[text] = now
	if at != Vector3.ZERO:
		_map.alert = at
		if color == Ui.BAD:
			_map.alert_left = ALERT_SEC
	var line := Ui.label(_alerts, text, color, 16)
	_outline(line)
	line.set_meta("left", ALERT_SEC)
	if _alerts.get_child_count() > 3:
		_alerts.get_child(0).free()


func _age_alerts(delta: float) -> void:
	for line in _alerts.get_children():
		var left: float = line.get_meta("left") - delta
		line.set_meta("left", left)
		(line as Label).modulate.a = clampf(left, 0.0, 1.0)
		if left <= 0.0:
			line.queue_free()
