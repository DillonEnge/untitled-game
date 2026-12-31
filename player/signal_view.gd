extends CanvasLayer

# Shows how much of the signal to the possessed soldier is left: the view fades and the sound with it.
# Cut off, the player is back at the table, and the view clears from there.
# It also draws the way into a unit and back, which covers the jump of the camera.

const INK := preload("res://player/signal.gdshader")
const MIND := preload("res://player/mind.gdshader")
const DIVE := preload("res://assets/sound/dive.wav")
# The camera jumps halfway through, see macro_rig.gd. The rush covers all from the second of these to the third, in parts of the way.
const RUSH: Array[float] = [0.3, 0.44, 0.56, 0.68]
# How often the static changes, in times a second.
const RATE := 14.0
# The part of the sound that a lost signal takes away, and the highest pitch it leaves, in hertz.
const HUSH := 0.8
const MUFFLED := 450.0
const OPEN := 18000.0

# What is shown now, 0 for a full signal and 1 for none.
var lost := 0.0

var _sheet := ColorRect.new()
var _ink := ShaderMaterial.new()
# ponytail: a browser plays sounds without bus effects, so there it only gets quieter. Muffled copies of the sounds would do it.
var _filter := AudioEffectLowPassFilter.new()
var _age := 0.0
# How much of the view the rush hides now, 0 to 1.
var rush := 0.0
var _way := ColorRect.new()
var _mind := ShaderMaterial.new()
var _dive := AudioStreamPlayer.new()
var _under := false


func _ready() -> void:
	# Under the HUD, so its text stays readable.
	layer = 0
	_ink.shader = INK
	_sheet.material = _ink
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_mind.shader = MIND
	_way.material = _mind
	_way.set_anchors_preset(Control.PRESET_FULL_RECT)
	_way.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_way)
	_dive.stream = DIVE
	add_child(_dive)
	AudioServer.add_bus_effect(0, _filter)
	_sound()


func _exit_tree() -> void:
	AudioServer.set_bus_volume_db(0, 0.0)
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == _filter:
			AudioServer.remove_bus_effect(0, i)


func _process(delta: float) -> void:
	var goal := 0.0
	var me := Ui.me()
	if me != null and me.mode == Commander.Mode.POSSESSED:
		goal = 1.0 - me.link
	elif me != null and me.mode == Commander.Mode.SPECTATING:
		# The blast shakes the head, and then it dies away.
		goal = lerpf(0.3, 1.0, pow(1.0 - me.spectator_left / Rules.RESPAWN, 1.5))
	elif me != null:
		goal = me.cut_left / Rules.CUT_SEC
	# A cut shows at once. All else eases, so a hop or a way out is no jump.
	lost = goal if goal > lost else move_toward(lost, goal, delta * 3.0)
	# Drawn once behind the first cover too: a shader is compiled when it is first drawn, and that stops the picture.
	_sheet.visible = lost > 0.001 or get_node("../MacroRig").get("_cover") != null
	_age += delta
	if _sheet.visible:
		_ink.set_shader_parameter("lost", lost)
		# With flashes off the static stands still.
		_ink.set_shader_parameter("beat", floorf(fmod(_age, 60.0) * RATE) if bool(get_node("/root/Prefs").get("flashes")) else 1.0)
	_travel(me)
	_sound()


func _travel(me: Commander) -> void:
	var goes_in := me != null and me.mode == Commander.Mode.POSSESSING
	var under := goes_in or (me != null and me.mode == Commander.Mode.LEAVING)
	var prefs := get_node("/root/Prefs")
	if under and not _under:
		_dive.volume_db = linear_to_db(maxf(float(prefs.get("sound")), 0.001)) - 7.0
		_dive.pitch_scale = 1.0 if goes_in else 0.82
		_dive.play()
	elif _under and not under:
		rush = 0.0
	_under = under
	_way.visible = under or get_node("../MacroRig").get("_cover") != null
	if not under:
		return
	var t := clampf(me.possess_time / Rules.POSSESS_SEC, 0.0, 1.0)
	rush = smoothstep(RUSH[0], RUSH[1], t) * (1.0 - smoothstep(RUSH[2], RUSH[3], t))
	var first := t < 0.5
	# In: from the player's open eyes into the robot's, which start up. Out: the robot's go off, and the player's open.
	_mind.set_shader_parameter("pull", smoothstep(0.0, RUSH[1], t) if first and goes_in else 0.0 if first else 0.5 * (1.0 - smoothstep(0.55, 0.9, t)))
	_mind.set_shader_parameter("open", (1.0 if goes_in else 1.0 - smoothstep(0.02, 0.38, t)) if first else smoothstep(0.56, 1.0, t))
	_mind.set_shader_parameter("lids", 0.0 if first or goes_in else 1.0)
	_mind.set_shader_parameter("rush", rush)
	_mind.set_shader_parameter("clock", fmod(_age, 60.0))
	_mind.set_shader_parameter("calm", 0.0 if bool(prefs.get("flashes")) else 1.0)
	_mind.set_shader_parameter("team", BoardView.team(me.slot))


func _sound() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(1.0 - HUSH * lost))
	_filter.cutoff_hz = OPEN * pow(MUFFLED / OPEN, lost)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _filter:
			AudioServer.set_bus_effect_enabled(0, i, lost > 0.001)
