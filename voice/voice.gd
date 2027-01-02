class_name Voice
extends Node

# Spoken orders on this machine. While the player holds the key, their giant holds the key of its microphone. When they let go, what
# they said becomes orders. Everything goes out as commands, as from Orders, so the match knows nothing of any of this.

const KEY := KEY_TAB
const BUTTON := MOUSE_BUTTON_XBUTTON1
# The microphone runs a little before the key goes down, or the first sound would be lost. That much is kept and the rest forgotten.
const BEFORE := 0.35
# Shorter than this is a slip of the finger, and longer than the last one is cut off.
const LEAST := 0.35
const MOST := 20.0
const POINTING := ["here", "there", "this", "that"]

var scene := VoiceScene.new()
var plan := VoicePlan.new()
var store := VoiceStore.new()
var engine := VoiceEngine.new()
var knowledge := BotKnowledge.new()
var holding := false
# While it works out what was said.
var busy := false
var heard := ""
var answer := ""

var _sound := PackedFloat32Array()
var _rate := 48000
var _open := false
# Where the player pointed while they talked: [seconds, spot].
var _points: Array = []
# The enemy at the crosshair when the player let go of the key inside a soldier, for "hit that".
var _aimed: Node3D
var _held := 0.0
var _loud := 0
var _told := 0.0
var _match: MatchDirector
var _selected: Array = []

@onready var _orders: Orders = get_node("../Orders")
@onready var _rig := get_node("../MacroRig")
@onready var _prefs := get_node("/root/Prefs")
@onready var _hud := get_node("../Hud")


# Whether this machine can have it at all.
static func offered() -> bool:
	return VoiceStore.allowed() or VoiceStore.given_home() != ""


func _ready() -> void:
	add_child(store)
	add_child(engine)
	_orders.by_hand.connect(func(units: Array) -> void: plan.take(units))


func wanted() -> bool:
	return bool(_prefs.voice) and offered() and store.whole()


func _process(delta: float) -> void:
	_run_programs()
	var me := Ui.me()
	if me == null or not wanted():
		_microphone(false)
		_release(me)
		return
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	if director != _match:
		_match = director
		knowledge = BotKnowledge.new()
		scene = VoiceScene.new()
		plan.clear()
	knowledge.look(me)
	scene.look(me, knowledge, _orders.selected, _rig.pointer())
	plan.tick(me, delta)
	for line in plan.told:
		_hud.call("_alert", line.text, Ui.INK if line.good else Ui.BAD)
	plan.told.clear()
	_microphone(engine.ready_to_hear and _orders.on_radio())
	_listen()
	if holding:
		if not _orders.on_radio():
			_release(me)
			return
		_held += delta
		_points.append([_held, _rig.pointer()])
		_told -= delta
		if _told <= 0.0:
			_told = 0.1
			Simulated.send_command(me.talk, [_loud])
		if _held > MOST:
			let_go()


func _run_programs() -> void:
	if wanted() and not engine.running() and engine.error == "":
		engine.start(store.home)
	elif not wanted() and engine.running():
		engine.stop()
	if not bool(_prefs.voice):
		engine.error = ""


func _microphone(on: bool) -> void:
	if on == _open:
		return
	if not engine.open_microphone(on):
		engine.error = "The microphone does not open. Does Windows allow it for desktop apps?"
		_prefs.voice = false
		return
	if not on:
		_sound.clear()
	_open = on
	_rate = int(AudioServer.get_input_mix_rate())


func _listen() -> void:
	if not _open:
		return
	var count := AudioServer.get_input_frames_available()
	if count <= 0:
		return
	var loudest := 0.0
	for frame in AudioServer.get_input_frames(count):
		var one := (frame.x + frame.y) * 0.5
		_sound.append(one)
		loudest = maxf(loudest, absf(one))
	_loud = clampi(int(sqrt(loudest) * 7.0), 0, FocusHead.LOUDEST)
	var keep := int(BEFORE * _rate)
	if not holding and _sound.size() > keep:
		_sound = _sound.slice(_sound.size() - keep)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var button := event as InputEventMouseButton
	if key != null and key.physical_keycode == KEY and not key.echo or button != null and button.button_index == BUTTON:
		if event.is_pressed():
			press()
		else:
			let_go()


func press() -> void:
	var me := Ui.me()
	if holding or me == null or not wanted() or not _orders.on_radio() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if not engine.ready_to_hear:
		_hud.call("_alert", engine.error if engine.error != "" else "The radio is still warming up", Ui.MUTED)
		return
	holding = true
	_held = 0.0
	_points = []
	_told = 0.0
	# The battle would be heard as well.
	_hush(true)


func let_go() -> void:
	if not holding:
		return
	var sound := _sound.duplicate()
	var points := _points
	var long := _held
	_aimed = null if _orders.at_table() or not _orders.on_radio() else _orders.aimed_at()
	_release(Ui.me())
	if long < LEAST or busy:
		return
	busy = true
	heard = await engine.hear(sound, _rate)
	if heard == "":
		_hud.call("_alert", engine.error if engine.error != "" else "Say again?", Ui.MUTED)
	else:
		await obey(heard, spots(heard, points))
	busy = false


func _release(me: Commander) -> void:
	if not holding:
		return
	holding = false
	_hush(false)
	_loud = 0
	if me != null:
		Simulated.send_command(me.talk, [-1])


func _hush(on: bool) -> void:
	AudioServer.set_bus_volume_db(0, -18.0 if on else 0.0)


# Turns these words into orders and has them carried out.
func obey(said: String, heres: Array) -> void:
	heard = said
	_hud.call("_alert", "\"%s\"" % said, Ui.MUTED)
	answer = await engine.think(scene.text(), scene.grammar(), said)
	if answer == "" or Ui.me() == null:
		_hud.call("_alert", "No answer on the radio", Ui.BAD)
		return
	var read := VoicePlan.read(answer)
	var words := said.to_lower().replace(",", " ").replace(".", " ").replace("!", " ").split(" ", false)
	plan.add(read, scene, heres, _aimed if is_instance_valid(_aimed) and ("this" in words or "that" in words) else null)
	_aimed = null
	if not read.orders.is_empty():
		scene.last = read.orders[-1][1]


# The spot pointed at for each "here" and "there", by how far into the sentence the word comes.
static func spots(said: String, points: Array) -> Array:
	if points.is_empty():
		return []
	var out := []
	var words := said.to_lower().replace(",", " ").replace(".", " ").replace("?", " ").split(" ", false)
	for i in words.size():
		if words[i] in POINTING:
			var at := (i + 0.5) / words.size() * float(points[-1][0])
			out.append(points[mini(points.bsearch_custom([at], func(a: Array, b: Array) -> bool: return a[0] < b[0]), points.size() - 1)][1])
	return out if not out.is_empty() else [points[-1][1]]
