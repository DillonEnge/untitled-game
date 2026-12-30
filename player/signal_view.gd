extends CanvasLayer

# Shows how much of the signal to the possessed soldier is left: the view fades and the sound with it.
# Cut off, the player is back at the table, and the view clears from there.

const INK := preload("res://player/signal.gdshader")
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


func _ready() -> void:
	# Under the HUD, so its text stays readable.
	layer = 0
	_ink.shader = INK
	_sheet.material = _ink
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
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
	_sound()


func _sound() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(1.0 - HUSH * lost))
	_filter.cutoff_hz = OPEN * pow(MUFFLED / OPEN, lost)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _filter:
			AudioServer.set_bus_effect_enabled(0, i, lost > 0.001)
