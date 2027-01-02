extends CanvasLayer

# The match on screen: banks and hearts on top, map and command cards below, prompts while on foot, and alerts.

const KINDS := {"W": "Worker", "S": "Soldier", "H": "Humvee", "A": "Arms"}
const REFUSED := "Thick cloud or fog cuts the signal to that soldier"
const PLANS := {"B": "Bridge", "P": "Pipe", "M": "MLRS", "T": "Trench"}
const PLAN_COSTS := {"B": Rules.BRIDGE_COST, "P": Rules.PIPE_COST, "M": Rules.MLRS_COST, "T": Rules.TRENCH_COST}
const PICTURES := {"W": "worker", "S": "soldier", "H": "humvee", "A": "arms", "B": "bridge", "P": "pipe", "M": "mlrs", "T": "trench"}
# The commands: key, picture, name, and what has to be selected for it to show. The buttons lie as their keys do, five by three.
# F itself looks closer, so its place holds the way back, which is Esc. Keys outside this block work without a button, see Orders.
const GRID := "QWERTASDFGZXCVB"
const CARDS := {
	"back": ["F", "back", "Back", ["worker", "soldier", "humvee", "mlrs", "forge"]],
	"add": ["R", "add", "Add", ["worker", "soldier", "humvee", "mlrs"]],
	"army": ["Q", "army", "All", ["none", "soldier"]],
	"idle": ["W", "idle", "Idle", ["none"]],
	"rally": ["R", "rally", "Rally", ["none", "forge"]],
	"forge": ["A", "forge", "Forge", ["none"]],
	"trench": ["T", "trench", "Trench", ["none", "worker"]],
	"mlrs": ["G", "mlrs", "MLRS", ["none", "worker"]],
	"pipe": ["C", "pipe", "Pipe", ["none", "worker"]],
	"bridge": ["B", "bridge", "Bridge", ["none", "worker"]],
	"ping": ["V", "ping", "Ping", ["none", "worker", "soldier", "humvee", "mlrs"]],
	"squad": ["W", "squad", "Squad", ["soldier"]],
	"possess": ["E", "possess", "Step in", ["soldier", "humvee", "mlrs"]],
	"hold": ["S", "hold", "Hold", ["soldier", "worker", "humvee", "mlrs"]],
	"operate": ["D", "operate", "Operate", ["soldier", "worker"]],
	"out": ["G", "out", "Get out", ["humvee", "mlrs"]],
	"aim": ["A", "aim", "Aim", ["mlrs"]],
	"deploy": ["D", "deploy", "Deploy", ["mlrs"]],
	"one": ["Z", "fire", "Fire 1", ["mlrs"]],
	"all": ["X", "fire_all", "Fire all", ["mlrs"]],
	"burst": ["W", "burst", "Airburst", ["mlrs"]],
	"worker": ["Z", "worker", "Worker", ["forge"]],
	"soldier": ["X", "soldier", "Soldier", ["forge"]],
	"humvee": ["C", "humvee", "Humvee", ["forge"]],
	"arms": ["V", "arms", "Arms", ["forge"]],
}
const TIPS := {
	"back": "Back to all commands, or drop what you are placing.",
	"add": "Taps add units to the selection, and orders come after the last one.",
	"army": "Select every soldier.",
	"idle": "The next worker with nothing to do. Also the . key.",
	"rally": "Where new soldiers walk to.",
	"forge": "Select the forge, to order units and arms.",
	"trench": "Low cover on your side.",
	"mlrs": "Fires rockets at any ground in reach, while deployed with a soldier in it. A humvee sent to it keeps bringing arms.",
	"pipe": "Brings oil to the base. Oil becomes fuel, and fuel makes units faster.",
	"bridge": "The only way over the river.",
	"ping": "Mark a spot for both players.",
	"squad": "Make these soldiers one squad, or break it up. A squad is picked, ordered and led as one.",
	"possess": "Step into it and fight yourself. The rest of its squad follows.",
	"hold": "Stop here. Soldiers shoot what comes near, workers drop their task.",
	"operate": "Stand at the terminal of the forge. It makes nothing without an operator.",
	"out": "Everybody gets out.",
	"aim": "Pick the ground it fires at. It deploys by itself.",
	"deploy": "Raise the pod to fire, or lower it to drive.",
	"burst": "Click under a cloud: one rocket goes off up there, the rain falls out and the sky opens for a while. It hurts nobody. Each click is one rocket, for 4 arms.",
	"one": "One rocket at the spot it is aimed at.",
	"all": "Every rocket it has loaded.",
	"worker": "Mines, builds and operates the forge. Shift queues 5.",
	"soldier": "Fights, drives, and can be stepped into. Shift queues 5.",
	"humvee": "Four seats, and room for 12 metal. A soldier drives. Send it to metal with workers aboard: they dig, ride home with it, and go again. Send it to a plan, and they build that. Shift queues 5.",
	"arms": "A box of 16 arms for the base. Shift queues 5.",
}
const PLAN_OF := {"trench": "T", "mlrs": "M", "pipe": "P", "bridge": "B"}
const UNIT_OF := {"worker": "W", "soldier": "S", "humvee": "H", "arms": "A"}
const PAGES := {"none": "", "worker": "Workers", "soldier": "Soldiers", "humvee": "Humvee", "mlrs": "MLRS", "forge": "Forge"}
# More units than this are shown as a number.
const PORTRAITS := 14
const ALERT_SEC := 4.0
# How long after a look at an alert E steps into the soldier nearest to it.
const TROUBLE_MS := 6000
# How often the panels look at the match, in seconds.
const REFRESH := 0.05
# The same alert stays quiet this long after it was shown.
const QUIET_SEC := 8.0

var _root: Control
var _top: PanelContainer
# The numbers of the bar on top, by name.
var _stock := {}
var _sky: Label
var _hearts := {}
var _menu_button: Button
var _map: Control
var _bottom: HBoxContainer
var _info: PanelContainer
var _title: Label
var _face: TextureRect
var _life: ProgressBar
var _forge_line: Label
var _forge_bar: ProgressBar
var _queue: HBoxContainer
var _queued := "-"
var _faces: HFlowContainer
var _faced := []
var _cards := {}
# Which of its pages the block of buttons shows.
var _path: Label
var _strip: PanelContainer
var _groups: HBoxContainer
var _grouped := ""
# Whether the last soldier the player was in died there.
var _died := false
var _help: Label
var _foot: PanelContainer
# For each picture in the panel on foot, its texture and its number.
var _vitals := {}
# What waits at the table meanwhile, as the monitor there says it.
var _needs: VBoxContainer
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
var _wait := 0.0
# What the player had selected and was about to place when the panels were last written.
var _hand := []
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
	for name: String in ["metal", "oil", "fuel", "arms"]:
		_count(row, name, name)
	_gap(row)
	for name: String in ["soldier", "mine", "build", "operate"]:
		_count(row, name, name)
	var rest := Ui.button(row, "", _orders.idle_worker)
	rest.icon = Ui.icon("idle")
	rest.add_theme_constant_override("icon_max_width", 18)
	rest.tooltip_text = "Workers with nothing to do. Click or press . for the next one."
	_stock["idle"] = rest
	(_stock["metal"] as Label).get_parent().tooltip_text = "Metal at your base. It pays for units, and builders fetch it from here."
	(_stock["oil"] as Label).get_parent().tooltip_text = "Oil at your base, in liters."
	(_stock["fuel"] as Label).get_parent().tooltip_text = "Fuel, in liters. It makes the forge faster and drives humvees."
	(_stock["arms"] as Label).get_parent().tooltip_text = "The stock at your base: rounds for guns, rockets, and shots for the dome.\nThe forge makes more by itself from any metal over %d, up to %d. Order a box for more.\nSoldiers get theirs on their own. An MLRS needs a humvee sent to it, which then keeps bringing arms." % [Rules.METAL_KEEP, Rules.ARMS_CAP]
	for told: Array in [["soldier", "Soldiers."], ["mine", "Workers who mine."], ["build", "Workers who build."], ["operate", "At the terminal of the forge."]]:
		(_stock[told[0]] as Label).get_parent().tooltip_text = told[1]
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


func _count(row: HBoxContainer, name: String, art: String) -> void:
	var pair := Ui.row(row)
	pair.add_theme_constant_override("separation", 4)
	pair.mouse_filter = Control.MOUSE_FILTER_STOP
	Ui.picture(pair, art, {"metal": Color(0.75, 0.82, 0.92), "oil": Color(0.74, 0.5, 0.9), "fuel": Ui.ACCENT, "arms": Color(1.0, 0.8, 0.35)}.get(name, Ui.INK))
	_stock[name] = Ui.label(pair)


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
	_info = Ui.panel()
	_info.custom_minimum_size.x = 250
	_bottom.add_child(_info)
	var box := VBoxContainer.new()
	_info.add_child(box)
	var head := Ui.row(box)
	_face = Ui.picture(head, "forge", Ui.ACCENT, 26.0)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	_title = Ui.label(words)
	_forge_line = Ui.label(words, "", Ui.MUTED, Ui.SMALL)
	_life = _thin_bar(box)
	_forge_bar = _thin_bar(box)
	_forge_bar.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 2, 0, 0, Color.TRANSPARENT))
	_queue = Ui.row(box)
	_queue.add_theme_constant_override("separation", 2)
	_faces = HFlowContainer.new()
	_faces.add_theme_constant_override("h_separation", 4)
	_faces.add_theme_constant_override("v_separation", 4)
	box.add_child(_faces)

	var works := Ui.panel()
	_bottom.add_child(works)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	works.add_child(stack)
	_path = Ui.label(stack, "", Ui.ACCENT, 17)
	stack.add_child(grid)
	var cells := {}
	for key in GRID:
		var cell := Control.new()
		cell.custom_minimum_size = Ui.CARD
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(cell)
		cells[key] = cell
	for name: String in CARDS:
		var card := Ui.card(cells[CARDS[name][0]], CARDS[name][1], func() -> void: _run(name, Input.is_key_pressed(KEY_SHIFT) or _orders.adding), "%s. %s" % [CARDS[name][2], TIPS[name]])
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(card.get_node("Sub") as Label).text = CARDS[name][2]
		_cards[name] = card


func _thin_bar(box: Container) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 5
	box.add_child(bar)
	return bar


# What a button does, whether it was clicked or its key pressed.
func _run(name: String, shift: bool) -> void:
	if PLAN_OF.has(name):
		_orders.build(PLAN_OF[name])
		return
	if UNIT_OF.has(name):
		_orders.train(UNIT_OF[name], 5 if shift else 1)
		return
	match name:
		"back":
			_orders.back()
		"add":
			_orders.adding = not _orders.adding
		"army":
			_orders.select_all()
		"idle":
			_orders.idle_worker()
		"forge":
			_orders.select_forge()
		"rally", "ping", "aim", "burst":
			_orders.start(name)
		"squad":
			_orders.squad()
		"possess":
			_orders.possess(_orders.hovered)
		"hold":
			_orders.chained(shift, _orders.hold)
		"operate":
			_orders.chained(shift, _orders.operate)
		"out":
			_orders.chained(shift, _orders.get_out)
		"deploy":
			_orders.chained(shift, _orders.deploy)
		"one":
			_orders.chained(shift, _orders.fire.bind(false))
		"all":
			_orders.chained(shift, _orders.fire.bind(true))


# Runs the button this key belongs to. False when none that shows has it.
func press(code: Key, shift: bool) -> bool:
	if code != KEY_E and Time.get_ticks_msec() < _orders.stepping:
		return true
	var pages := _pages()
	for name: String in CARDS:
		if name != "back" and OS.find_keycode_from_string(CARDS[name][0]) == code and _shows(name, pages):
			if not (_cards[name] as Button).disabled:
				_run(name, shift)
			return true
	return false


func _shows(name: String, pages: Array) -> bool:
	# With a keyboard that is Shift.
	if name == "add" and not _touching():
		return false
	if name == "back" and _orders.placing != "":
		return true
	return pages.any(func(page: String) -> bool: return page in CARDS[name][3])


# What is selected, as the names CARDS uses. Kinds whose buttons would share a place do not show together.
func _pages() -> Array:
	var pages := {}
	for unit: Node3D in _orders.selected:
		pages["mlrs" if unit is Mlrs else "humvee" if unit is Humvee else "worker" if unit is Worker else "soldier"] = true
	if pages.is_empty():
		return ["forge"] if _orders.building != null and _orders.building == _orders.forge() else ["none"]
	if pages.has("mlrs"):
		return ["mlrs"]
	if pages.has("humvee"):
		pages.erase("worker")
	return pages.keys()


# A strip of its own for what is not an order: groups, and gestures to the other player.
func _build_strip() -> void:
	_strip = Ui.panel()
	_root.add_child(_strip)
	var row := Ui.row(_strip)
	_groups = Ui.row(row)
	for told: Array in [["nod", "N", FocusHead.Emote.NOD], ["shake", "K", FocusHead.Emote.SHAKE], ["laugh", "L", FocusHead.Emote.LAUGH]]:
		var button := Ui.button(row, "", _orders.emote.bind(told[2]), "%s%s" % [str(told[0]).capitalize(), _hint(told[1])])
		button.icon = Ui.icon(told[0])
		button.add_theme_constant_override("icon_max_width", 20)
	_help = Ui.label(_root, "", Ui.INK, 14)
	_help.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, 0.75), 6, 10, 3, Color.TRANSPARENT))


func _hint(key: String) -> String:
	return "" if _touching() else "  " + key


func _build_foot() -> void:
	_foot = Ui.panel()
	_root.add_child(_foot)
	var row := Ui.row(_foot)
	row.add_theme_constant_override("separation", 14)
	for art: String in ["health", "arms", "helmet", "charge", "squad", "metal", "oil", "humvee", "mlrs", "tyre", "fuel"]:
		var pair := Ui.row(row)
		pair.add_theme_constant_override("separation", 5)
		_vitals[art] = [Ui.picture(pair, art, Ui.INK, 24.0), Ui.label(pair, "", Ui.INK, 18)]
	_needs = VBoxContainer.new()
	_needs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_needs)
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
		_orders.trouble = _map.alert
		_orders.trouble_until = Time.get_ticks_msec() + TROUBLE_MS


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
	_needs.visible = foot
	_cross.visible = foot and me.possessed != null and is_instance_valid(me.possessed) and (me.possessed.ride == null or me.possessed.gunning())
	# The panels follow the match this often, and the player's own hand at once.
	_wait -= delta
	var hand := [_orders.selected, _orders.building, _orders.placing, _orders.adding, me.mode]
	if _wait <= 0.0 or hand != _hand:
		_wait = REFRESH
		_hand = [_orders.selected.duplicate(), _orders.building, _orders.placing, _orders.adding, me.mode]
		_refresh(me, director, table)
	_refresh_help(me)
	_watch(me)
	_age_alerts(delta)
	_place(foot or me.mode == Commander.Mode.SPECTATING)


func _refresh(me: Commander, director: MatchDirector, table: bool) -> void:
	_refresh_top(me, director)
	if table:
		_refresh_info(me, director)
		_refresh_cards(me, director)
		_refresh_groups()
	elif me.mode == Commander.Mode.POSSESSED:
		_refresh_needs(me)


# ---- Layout

func _place(foot: bool) -> void:
	var view := _root.size
	var edge := Ui.EDGE
	_top.position = Vector2(edge, 6.0)
	_top.size = Vector2(view.x - edge * 2.0, 0.0)
	# A narrow screen keeps the banks, the hearts and the menu.
	_sky.visible = view.x > 760.0
	(_top.get_child(0) as HBoxContainer).add_theme_constant_override("separation", 14 if view.x > 760.0 else 4)
	for name: String in ["soldier", "mine", "build", "operate"]:
		(_stock[name] as Label).get_parent().visible = view.x > 1000.0
	for who: String in _hearts:
		_hearts[who].bar.custom_minimum_size.x = clampf(view.x * 0.15, 138.0, 170.0) if view.x > 760.0 else 100.0
	var under := _top.position.y + _top.size.y + 6.0
	_bottom.size = Vector2.ZERO
	# On a phone the buttons would hide half of the table.
	var small := clampf(view.y / 560.0, 0.72, 1.0)
	_bottom.scale = Vector2.ONE * small
	_strip.scale = _bottom.scale
	var wide := _bottom.size.x * small
	var tall := maxf(_bottom.size.y * small, 104.0)
	_map.position = Vector2(edge, under) if foot else Vector2(edge, view.y - edge - _map.size.y)
	_bottom.position = Vector2(edge * 2.0 + _map.size.x, view.y - edge - _bottom.size.y * small)
	# Too narrow for all of it: the map goes first, since the table shows the same.
	_map.visible = foot or _bottom.position.x + wide <= view.x - edge
	if not _map.visible:
		_bottom.position.x = edge
	_strip.size = Vector2.ZERO
	# Over the map only, or the monitor on the table would be behind it.
	_strip.position = Vector2(edge, view.y - edge - 6.0 - (_map.size.y if _map.visible else tall) - _strip.size.y * small)
	_foot.size = Vector2.ZERO
	_foot.position = Vector2((view.x - _foot.size.x) * 0.5, view.y - edge - _foot.size.y)
	_needs.position = _map.position + Vector2(0.0, _map.size.y + 6.0)
	_cross.size = Vector2(40, 40)
	_cross.position = (view - _cross.size) * 0.5
	_cross.queue_redraw()
	for text: Label in [_help, _prompts]:
		text.size = Vector2.ZERO
	_help.position = Vector2((view.x - _help.size.x) * 0.5, minf(_strip.position.y, _bottom.position.y) - _help.size.y - 6.0 if _strip.visible else view.y * 0.5 + 40.0)
	_prompts.position = Vector2((view.x - _prompts.size.x) * 0.5, view.y * 0.64)
	_alerts.size = Vector2.ZERO
	_alerts.position = Vector2((view.x - _alerts.size.x) * 0.5, under)


# ---- Panels

func _write(label: Label, text: String, color := Ui.INK) -> void:
	label.text = text
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


func _refresh_top(me: Commander, director: MatchDirector) -> void:
	(_stock["fuel"] as Label).get_parent().visible = _root.size.x >= 700.0
	for told: Array in [["metal", director.metal_bank], ["oil", director.oil_bank], ["fuel", director.fuel_bank], ["arms", director.arms_bank]]:
		(_stock[told[0]] as Label).text = str(int((told[1] as Dictionary).get(me.slot, 0)))
	var arms: int = director.arms_bank.get(me.slot, 0)
	_write(_stock["arms"], str(arms), Ui.BAD if arms < Rules.ARMS_KEEP else Ui.INK)
	if arms < Rules.ARMS_KEEP and director.arms_bank.has(me.slot):
		if not _low:
			_alert("Arms are low. The forge needs spare metal", Ui.BAD)
		_low = true
	elif arms > Rules.ARMS_KEEP * 3 / 2:
		_low = false
	(_stock["soldier"] as Label).text = str(Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot and s.hp > 0).size())
	var jobs := {"mine": 0, "build": 0, "operate": 0, "idle": 0}
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == me.slot and worker.hp > 0:
			var job := "mine" if worker.task == "O" else "operate" if worker.task == "F" else "build" if worker.task != "" else "idle" if worker.idle() else ""
			if job != "":
				jobs[job] += 1
	for job: String in ["mine", "build", "operate"]:
		(_stock[job] as Label).text = str(jobs[job])
	var rest := _stock["idle"] as Button
	rest.text = str(jobs["idle"])
	rest.visible = jobs["idle"] > 0
	# It breathes, so that somebody who waits is noticed.
	rest.modulate = Color.WHITE.lerp(Ui.ACCENT, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005))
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


# The panel in the middle: who is selected, or else the building that is, or else the forge.
func _refresh_info(me: Commander, director: MatchDirector) -> void:
	var units := _orders.selected
	var at: Node3D = _orders.building if _orders.building != null else _orders.forge()
	_refresh_forge(me, director)
	var forge := units.is_empty() and at is Machine and (at as Machine).kind == 0
	_forge_bar.visible = forge
	_queue.visible = forge
	# A squad is one unit, here as on the board.
	var squad := _orders.one_squad() and units.size() > 1 and units.all(func(unit: Node3D) -> bool: return unit is Soldier)
	_faces.visible = units.size() > 1 and not squad
	_life.visible = squad or units.size() == 1 or units.is_empty() and at != null and not at is Dome
	_show_faces(units)
	if units.is_empty():
		if at is Machine:
			_describe("forge" if forge else "still", "Forge" if forge else "Still", _forge_line.text if forge else "Turns oil into fuel" if (at as Machine).hp > 0 else "Down", float((at as Machine).hp) / Rules.MACHINE_HP)
		elif at is Dome:
			_describe("dome", "Dome", "%d shots. It takes more from the arms of the base" % (at as Dome).ammo, 1.0)
		elif at is Heart:
			_describe("heart", "Your heart", "%d hp, %d glass" % [(at as Heart).hp, (at as Heart).glass_hp], float((at as Heart).hp) / Rules.HEART_HP)
		return
	_forge_line.add_theme_color_override("font_color", Ui.MUTED)
	if units.size() == 1:
		var unit: Node3D = units[0]
		if unit is Soldier:
			_describe("soldier", "Soldier", "%s, %d of %d rounds%s" % [_duty_word(unit), (unit as Soldier).rounds, Rules.ROUNDS, (", a charge" if (unit as Soldier).charge else "") + ("" if (unit as Soldier).helmet else ", no helmet")], float(unit.hp) / Rules.SOLDIER_HP)
		elif unit is Worker:
			_describe("worker", "Worker", _task_word(unit) + (", with metal" if (unit as Worker).carry_metal > 0 else ""), float(unit.hp) / 3.0)
		elif unit is Mlrs:
			_describe("mlrs", "MLRS", "%s, %d arms, fuel %d%%" % [Ui.mlrs_status(unit), (unit as Mlrs).arms, ceili(100.0 * (unit as Humvee).tank / Rules.TANK)], float(unit.hp) / Rules.MLRS_HP)
		else:
			var ride := unit as Humvee
			_describe("humvee", "Humvee", "%d of %d aboard, metal %d/%d, arms %d, fuel %d%%" % [ride.people(), ride.seats(), ride.hauled(), Rules.HUMVEE_CARGO, ride.arms, ceili(100.0 * ride.tank / Rules.TANK)], float(ride.hp) / Rules.HUMVEE_HP)
		return
	if squad:
		var health := 0
		var rounds := 0
		for soldier: Soldier in units:
			health += soldier.hp
			rounds += soldier.rounds
		_describe("squad", "Squad", "%d soldiers, %d of %d rounds" % [units.size(), rounds, Rules.ROUNDS * units.size()], float(health) / (Rules.SOLDIER_HP * units.size()))
		return
	var kinds := {}
	for unit: Node3D in units:
		var art := _art(unit)
		kinds[art] = kinds.get(art, 0) + 1
	var words: PackedStringArray = []
	for art: String in kinds:
		words.append("%d %s" % [kinds[art], "MLRS" if art == "mlrs" else art + ("s" if kinds[art] > 1 else "")])
	_describe("army", "%d selected" % units.size(), ", ".join(words), 1.0)


func _describe(art: String, title: String, line: String, health: float) -> void:
	_face.texture = Ui.icon(art)
	_title.text = title
	_forge_line.text = line
	_life.value = health
	_life.modulate = Ui.GOOD if health > 0.5 else Ui.ACCENT if health > 0.25 else Ui.BAD


func _art(unit: Node3D) -> String:
	return "mlrs" if unit is Mlrs else "humvee" if unit is Humvee else "worker" if unit is Worker else "soldier"


# One picture for each unit, with its health. A click keeps only that one, and Shift takes it out. A squad is one picture.
func _show_faces(units: Array) -> void:
	var shown: Array = []
	for unit: Node3D in units:
		if not shown.any(func(other: Node3D) -> bool: return _orders.mates(other).has(unit)):
			shown.append(unit)
	if units.size() > 1 and shown != _faced:
		_faced = shown.duplicate()
		_empty(_faces)
		for unit: Node3D in shown.slice(0, PORTRAITS):
			var face := _chip(_faces, "", func() -> void:
				if is_instance_valid(unit):
					_orders._select(unit, Input.is_key_pressed(KEY_SHIFT) or _orders.adding), "Click: only this one. Shift: take it out.")
			face.icon = Ui.icon("squad" if _orders.mates(unit).size() > 1 else _art(unit))
			face.expand_icon = true
			face.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			face.custom_minimum_size = Vector2(38, 32)
			var number := Ui.label(face, "", Ui.INK, 13)
			number.name = "Count"
			number.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			number.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			number.offset_right = -3
			number.add_theme_color_override("font_outline_color", Color.BLACK)
			number.add_theme_constant_override("outline_size", 5)
			var bar := _thin_bar(_faces)
			bar.reparent(face)
			bar.name = "Life"
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_top = -4
		if shown.size() > PORTRAITS:
			Ui.label(_faces, "+%d" % (shown.size() - PORTRAITS), Ui.MUTED)
	for i in mini(_faced.size(), PORTRAITS):
		var unit: Variant = _faced[i]
		if units.size() < 2 or not is_instance_valid(unit) or i >= _faces.get_child_count():
			continue
		var health := 0.0
		var most := 0.0
		var count := _orders.mates(unit).size()
		(_faces.get_child(i).get_node("Count") as Label).text = str(count) if count > 1 else ""
		for mate: Node3D in _orders.mates(unit):
			health += mate.hp
			most += Rules.MLRS_HP if mate is Mlrs else Rules.HUMVEE_HP if mate is Humvee else Rules.SOLDIER_HP
		var bar := _faces.get_child(i).get_node("Life") as ProgressBar
		bar.value = health / maxf(most, 1.0)
		bar.modulate = Ui.GOOD if bar.value > 0.5 else Ui.ACCENT if bar.value > 0.25 else Ui.BAD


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
	if queue == _queued:
		return
	_queued = queue
	_empty(_queue)
	if queue == "":
		Ui.label(_queue, "Queue is empty", Ui.MUTED, Ui.SMALL)
	for i in queue.length():
		var chip := _chip(_queue, "", func() -> void: Simulated.send_command(Ui.me().cancel_unit, [i]), "Cancel this %s" % KINDS[queue[i]].to_lower())
		chip.custom_minimum_size.x = 30
		chip.icon = Ui.icon(PICTURES[queue[i]])
		chip.add_theme_constant_override("icon_max_width", 18)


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


# The buttons for what is selected. Each shows its key, what it costs in red when that is too much, and how far it is.
func _refresh_cards(me: Commander, director: MatchDirector) -> void:
	var pages := _pages()
	var metal: int = director.metal_bank.get(me.slot, 0)
	var states := {}
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == me.slot:
			states["bridge"] = "Built" if bridge.built() else "%d/%d" % [bridge.metal, Rules.BRIDGE_COST]
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == me.slot:
			states["pipe"] = (("%d L/s" % roundi(Rules.PIPE_LITERS / Rules.PIPE_FLOW) if pipe.oil >= pipe.holds() else "Filling") if pipe.flowing() else "Leaks") if pipe.built() else "%d/%d" % [pipe.metal, Rules.PIPE_COST]
	var mlrs_up := director.built_mlrs(me.slot)
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == me.slot:
			states["mlrs"] = "Aim" if mlrs.built() else "%d/%d" % [mlrs.metal, Rules.MLRS_COST]
	var digging := 0
	var dug := 0
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == me.slot and not trench.built():
			digging += trench.metal
			dug += Rules.TRENCH_COST
	if dug > 0:
		states["trench"] = "%d/%d" % [digging, dug]
	if mlrs_up != null:
		states["deploy"] = _deploy_word(mlrs_up)
		states["all"] = "Fire %d" % mlrs_up.left if mlrs_up.left > 1 else "Fire all"
	if _orders.one_squad():
		states["squad"] = "Split"
	var names: Array = pages.map(func(page: String) -> String: return PAGES[page])
	_path.text = "Commands" + ("" if pages == ["none"] else " › " + " + ".join(names)) + (" › Place: " + _placing() if _orders.placing != "" else "")
	var full := str(director.forge_queue.get(me.slot, "")).length() >= Rules.FORGE_MAX
	for name: String in CARDS:
		var card := _cards[name] as Button
		card.visible = _shows(name, pages)
		if not card.visible:
			continue
		(card.get_node("Key") as Label).text = "" if _touching() else "Esc" if name == "back" else CARDS[name][0]
		(card.get_node("Sub") as Label).text = states.get(name, CARDS[name][2])
		var cost: int = director.unit_cost(UNIT_OF[name]) if UNIT_OF.has(name) else PLAN_COSTS[PLAN_OF[name]] if PLAN_OF.has(name) and not states.has(name) else 0
		_write(card.get_node("Cost"), str(cost) if cost > 0 else "", Ui.INK if metal >= cost else Ui.BAD)
		card.disabled = UNIT_OF.has(name) and full or name == "squad" and _orders.selected.size() < 2 or name == "idle" and not (_stock["idle"] as Button).visible
		card.toggle_mode = true
		card.set_pressed_no_signal(name == "add" and _orders.adding or _orders.placing != "" and (_orders.placing == PLAN_OF.get(name, name) or name == "mlrs" and _orders.placing == "aim"))
	(_cards["squad"] as Button).icon = Ui.icon("split" if states.has("squad") else "squad")


func _placing() -> String:
	return PLANS.get(_orders.placing, _orders.placing.capitalize())


func _refresh_groups() -> void:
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


func _duty_word(soldier: Soldier) -> String:
	if soldier.operates():
		return "At the forge"
	if soldier.board_for != null:
		return "Getting in"
	return {Soldier.Duty.MOVE: "Walking", Soldier.Duty.ATTACK: "Attacking", Soldier.Duty.FOLLOW: "Following", Soldier.Duty.FETCH: "Fetching rounds"}.get(soldier.duty, "Holding")


func _task_word(worker: Worker) -> String:
	if worker.task == "O":
		return "Mining"
	if worker.task == "F":
		return "Operates the forge"
	if worker.task == "S":
		return "Boils a pond" if worker.job == Worker.Job.BOIL else "Brings oil to a pond" if worker.carry_oil > 0 else "Waits for oil" if worker.oil_left() <= 0 else "Fetches oil"
	if worker.task != "":
		return "Building: %s" % PLANS[worker.task]
	return "Idle" if worker.idle() else "Walking"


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
	if _orders.placing in PLAN_COSTS and not _touching() and _orders.workers().is_empty():
		cancel = " Hold Shift to send an idle worker." + cancel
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
			return "Click where the trench goes next: %d metal. Hold Shift to send an idle worker. Right-click stops." % (_orders.trench_count * Rules.TRENCH_COST)
		"M":
			return "%s your side to place it.%s" % [pick, cancel]
		"aim":
			return "%s any ground inside the ring to aim the MLRS.%s" % [pick, cancel]
		"burst":
			return "%s under the cloud you want open, inside the ring. Each click sends one rocket.%s" % [pick, cancel]
		"rally":
			return "%s where new soldiers should go.%s" % [pick, cancel]
		"ping":
			return "%s a spot to mark it for both players." % pick
	if _orders.adding:
		return "Add: tap more units to select them too, or ground for the next order"
	if _orders.selected.is_empty() and _orders.building != null and _orders.building == _orders.forge():
		return "%s where new soldiers should go." % ("Tap Rally, then" if _touching() else "Right-click")
	if not _orders.workers().is_empty() and _orders.workers().size() == _orders.selected.size():
		return "%s metal to mine it, a plan to build it, a pond to boil it into cloud, or the forge to run it.%s" % (["Tap", ""] if _touching() else ["Right-click", " Shift adds it after the last."])
	if _orders.selected.is_empty() and (_stock["idle"] as Button).visible:
		return "Your worker is idle. %s it, then %s metal or a plan." % ([pick, "tap"] if _touching() else [pick, "right-click"])
	if _orders.selected.any(func(unit: Node3D) -> bool: return unit is Mlrs):
		return "Airburst, then %s under a cloud: one rocket opens it. Aim, then Fire 1 or Fire all, hits the ground." % pick.to_lower()
	if _touching():
		return "Tap a soldier to select it" if _orders.selected.is_empty() else "Tap ground to move, an enemy to attack, or a humvee to get in"
	if _orders.selected.is_empty():
		return "Click a soldier or drag a box to select. Wheel or hold F zooms, arrows look around."
	if _orders.selected.any(func(unit: Node3D) -> bool: return unit is Humvee and not unit is Mlrs):
		return "Right-click ground to drive, metal to haul it or a plan to build it with the workers aboard, or an MLRS to bring it arms. Shift adds the order after the last."
	return "Right-click to move or attack, Shift adds the order after the last. E steps into the soldier."


# Only what would work right now.
func _foot_prompts(me: Commander) -> PackedStringArray:
	var out: PackedStringArray = []
	for air: Air in Simulated.find_all(Air):
		if air.in_pond(me.possessed.position):
			out.append("Water slows you")
		elif air.rains(me.possessed.position):
			out.append("Rain slows you")
	var told := _orders.field_verb()
	if told != "":
		out.append(_prompt("X", "Order", ("squad: " if me.possessed.squad_size() > 0 else "%d selected: " % _orders.listeners().size()) + told))
	if me.possessed.ride != null:
		if me.swap_mate() != null:
			out.append(_prompt("C", "Charge", "take the gun" if me.possessed.ride.driver == me.possessed else "take the wheel"))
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
	var charges := me.planters().size()
	if charges > 0 and (Rules.bank(me.possessed.position) < 0.0) == (me.slot == 0):
		out.append(_prompt("C", "Charge", "plant %s" % ("a charge" if charges == 1 else "%d charges" % charges)))
	if me.ride_near() != null:
		out.append(_prompt("E", "Ride", "get in"))
	var look: Vector3 = _rig.sight()
	if me.faces_head(look):
		out.append(_prompt("Q", "Hop", "return to the table"))
	elif me.hop_target(look) != null:
		out.append(_prompt("Q", "Hop", "hop into this soldier"))
	elif out.size() < 3:
		out.append(_prompt("Hold Q", "Hold Hop", "return to the table"))
	return out


func _prompt(key: String, button: String, what: String) -> String:
	return "%s: %s" % [button if _touching() else "[%s]" % key, what]


func _vital(art: String, text: String, color := Ui.INK) -> void:
	var picture := _vitals[art][0] as TextureRect
	(picture.get_parent() as Control).visible = true
	picture.modulate = color
	_write(_vitals[art][1], text, color)


# A picture and a number for each thing. What is missing stays dim, and what runs out turns red.
func _refresh_body(me: Commander) -> void:
	var body := me.possessed
	for art: String in _vitals:
		(_vitals[art][0].get_parent() as Control).visible = false
	_vital("health", "%d/%d" % [body.hp, Rules.SOLDIER_HP], Ui.BAD if body.hp <= 1 else Ui.INK)
	_vital("arms", "%d" % body.rounds, Ui.BAD if body.rounds <= Rules.ROUNDS / 4 else Ui.INK)
	_vital("helmet", "", Ui.INK if body.helmet else Color(Ui.MUTED, 0.35))
	_vital("charge", "", Ui.INK if body.charge else Color(Ui.MUTED, 0.35))
	if body.squad_size() > 0:
		_vital("squad", "%d" % body.squad_size())
	if me.carry_metal > 0:
		_vital("metal", "%d" % me.carry_metal)
	if me.carry_oil > 0:
		_vital("oil", "%d L" % me.carry_oil)
	var ride := body.ride
	if ride == null:
		return
	var most := Rules.MLRS_HP if ride is Mlrs else Rules.HUMVEE_HP
	_vital("mlrs" if ride is Mlrs else "humvee", "%d/%d" % [ride.hp, most] + ("  %s, arms %d" % [Ui.mlrs_status(ride as Mlrs), ride.arms] if ride is Mlrs else ""), Ui.BAD if ride.hp * 3 <= most else Ui.INK)
	if ride.flat_tyres() > 0:
		_vital("tyre", "%d flat" % ride.flat_tyres(), Ui.BAD)
	if ride.hauled() > 0:
		_vital("metal", "%d/%d" % [ride.hauled(), Rules.HUMVEE_CARGO])
	_vital("fuel", "%d%%" % ceili(100.0 * ride.tank / Rules.TANK), Ui.BAD if ride.tank <= Rules.TANK * 0.25 else Ui.INK)


func _refresh_needs(me: Commander) -> void:
	var told := MonitorView.needs(me).slice(0, 4)
	while _needs.get_child_count() < told.size():
		_outline(Ui.label(_needs, "", Ui.INK, 15))
	for i in _needs.get_child_count():
		var line := _needs.get_child(i) as Label
		line.visible = i < told.size()
		if line.visible:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_write(line, str(told[i][0]).capitalize(), told[i][1])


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
