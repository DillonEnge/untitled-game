extends CanvasLayer

# On-screen controls for a touch screen. Each control feeds the same actions as the keys and mouse.
# At the table a finger taps, drags the view and pinches to zoom. The buttons there belong to the HUD.

signal tapped(at: Vector2)

const STICK := 120.0
const KNOB := 50.0
const BUTTON := Vector2(76.0, 46.0)
const EDGE := 14.0

var stick := Vector2.ZERO
var held := {}

var _mode := Commander.Mode.TABLE
var _stick_touch := -1
var _stick_home := Vector2.ZERO
var _look_touch := -1
# Last place each finger was seen. The web export's drag.relative jumps while another finger is down.
var _seen := {}
var _taps := {}
# Which button each finger holds.
var _presses := {}
var _base: Control
var _knob: Control
var _buttons := {}


func _ready() -> void:
	layer = 5
	_base = _disc(STICK, Color(1, 1, 1, 0.12))
	_knob = _disc(KNOB, Color(1, 1, 1, 0.35))
	add_child(_base)
	add_child(_knob)
	for action in ["fire", "gather", "deliver", "hop", "ride", "squad", "zoom", "order", "deploy", "charge", "back"]:
		held[action] = false
		var button := Button.new()
		button.text = action.capitalize()
		button.focus_mode = Control.FOCUS_NONE
		# Fingers are read in _input: Godot only turns the first finger into a click, and that one is often on the stick.
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 16)
		_paint(button)
		add_child(button)
		_buttons[action] = button
	get_viewport().size_changed.connect(_layout)
	_layout()


func _disc(size: float, color: Color) -> Control:
	var disc := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(size))
	disc.add_theme_stylebox_override("panel", style)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.size = Vector2.ONE * size
	return disc


func _paint(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.11, 0.13, 0.82)
		if state == "pressed" or state == "hover":
			style.bg_color = Color(0.28, 0.24, 0.18, 0.92)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.93, 0.94, 0.95))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var edge := EDGE
	_stick_home = Vector2(edge, view.y - edge - STICK)
	_base.position = _stick_home
	_reset_stick()
	var order: Array = []
	if _mode == Commander.Mode.POSSESSING:
		order = ["back"]
	elif _on_foot(_mode):
		order = ["fire", "gather", "deliver", "hop", "ride", "squad", "zoom", "order", "deploy", "charge"]
	for action in _buttons:
		(_buttons[action] as Button).visible = action in order
	for i in order.size():
		var button := _buttons[order[i]] as Button
		button.size = BUTTON
		# Only one of the last two shows.
		var place := mini(i, 8)
		var row := place / 3
		var column := place % 3
		button.position = Vector2(view.x - edge - (column + 1) * (BUTTON.x + edge * 0.5), view.y - edge - (row + 1) * (BUTTON.y + edge * 0.5))


func _process(_delta: float) -> void:
	var mode := Commander.Mode.TABLE
	var launcher := false
	var charges := false
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			mode = commander.mode
			charges = not commander.planters().is_empty() or commander.swap_mate() != null
			launcher = commander.possessed != null and is_instance_valid(commander.possessed) and commander.possessed.ride is Mlrs
	if mode != _mode:
		_change_mode(mode)
	for action in _buttons:
		(_buttons[action] as Button).set_pressed_no_signal(held[action])
	(_buttons["deploy"] as Button).visible = launcher and _on_foot(_mode)
	(_buttons["charge"] as Button).visible = charges and not launcher and _on_foot(_mode)
	_base.visible = _on_foot(_mode)
	_knob.visible = _on_foot(_mode)


# The soldier controls are up while the camera is still flying in, so a thumb can settle, or stay put through a hop.
func _on_foot(mode: Commander.Mode) -> bool:
	return mode == Commander.Mode.POSSESSING or mode == Commander.Mode.POSSESSED


func _change_mode(next: Commander.Mode) -> void:
	var was_on_foot := _on_foot(_mode)
	_mode = next
	if _on_foot(next) != was_on_foot:
		# A finger already down has to lift before it does anything in the new view.
		_stick_touch = -1
		_look_touch = -1
		_seen.clear()
		_taps.clear()
		_presses.clear()
		for action in held:
			held[action] = false
	_layout()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		# Only a press belongs to a panel. A finger that lifts over it still lets go of its button or stick.
		if touch.pressed and Ui.covers(get_tree(), touch.position):
			return
		if touch.pressed:
			_seen[touch.index] = touch.position
			var action := _button_at(touch.position)
			if action != "":
				_presses[touch.index] = action
				held[action] = true
				return
			_taps[touch.index] = touch.position
			if _on_foot(_mode) and _stick_touch < 0 and touch.position.distance_to(_stick_home + _base.size * 0.5) < STICK:
				_stick_touch = touch.index
				_drag_stick(touch.position)
			# On foot the left half belongs to the stick: only the right half aims.
			elif _look_touch < 0 and (not _on_foot(_mode) or touch.position.x >= get_viewport().get_visible_rect().size.x * 0.5):
				_look_touch = touch.index
		else:
			if _presses.has(touch.index):
				held[_presses[touch.index]] = false
				_presses.erase(touch.index)
			if touch.index == _stick_touch:
				_stick_touch = -1
				_reset_stick()
			if touch.index == _look_touch:
				_look_touch = -1
			# A finger that barely moved is a tap.
			if _taps.has(touch.index) and (_taps[touch.index] as Vector2).distance_to(touch.position) < 12.0:
				tapped.emit(touch.position)
			_taps.erase(touch.index)
			_seen.erase(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var step: Vector2 = drag.position - (_seen.get(drag.index, drag.position) as Vector2)
		if not _on_foot(_mode) and _seen.size() == 2 and _seen.has(drag.index):
			_pinch(drag.index, drag.position)
			return
		_seen[drag.index] = drag.position
		if drag.index == _stick_touch:
			_drag_stick(drag.position)
		elif drag.index == _look_touch:
			var rig := get_parent().get_node("MacroRig")
			if _on_foot(_mode):
				rig.call("look", step)
			else:
				rig.call("turn_table", step)


# Two fingers at the table zoom around the spot between them.
func _pinch(finger: int, to: Vector2) -> void:
	var other: Vector2 = _seen[_seen.keys().filter(func(index: int) -> bool: return index != finger)[0]]
	var was: float = maxf(other.distance_to(_seen[finger]), 1.0)
	_seen[finger] = to
	get_node("../MacroRig").call("zoom", maxf(other.distance_to(to), 1.0) / was, (other + to) * 0.5)


func _button_at(at: Vector2) -> String:
	for action: String in _buttons:
		var button := _buttons[action] as Button
		if button.visible and button.get_global_rect().has_point(at):
			return action
	return ""


func _drag_stick(at: Vector2) -> void:
	var middle := _stick_home + _base.size * 0.5
	var pull := (at - middle).limit_length(STICK * 0.5)
	_knob.position = middle + pull - _knob.size * 0.5
	stick = pull / (STICK * 0.5)


func _reset_stick() -> void:
	stick = Vector2.ZERO
	_knob.position = _stick_home + (_base.size - _knob.size) * 0.5
