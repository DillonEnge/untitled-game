extends Node3D

# How far the head turns from the table center, in radians.
const TURN := 0.6
const TILT_UP := 0.7
const TILT_DOWN := 0.3
const TURN_SPEED := 0.9
# Rest slightly toward your own base.
const REST := 0.12

var _turn := REST
var _tilt := 0.0
var _input := PlayInput.new()
var _yaw := 0.0
var _pitch := 0.0
var _possessed := false
var _cam: Camera3D


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * 0.005
		_pitch = clampf(_pitch - motion.relative.y * 0.005, -1.2, 1.4)
	elif event is InputEventMouseMotion and not _possessed and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_RIGHT:
		var drag := event as InputEventMouseMotion
		_turn_head(-drag.relative.x * 0.002, -drag.relative.y * 0.002)
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()
		if event.button_index == MOUSE_BUTTON_RIGHT and _possessed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var commander := _local_commander()
	var slot := 0 if commander == null else commander.slot
	var possessed := commander != null and commander.mode == 1 and commander.possessed != null
	if possessed != _possessed:
		_possessed = possessed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if possessed else Input.MOUSE_MODE_VISIBLE
		# Step into the body facing the enemy base.
		_yaw = PI * 0.5 if slot == 0 else -PI * 0.5
		_pitch = -0.1
	if possessed:
		_place_possessed(commander)
	else:
		_place_macro(slot, delta)
	_fill_input()
	Purr.set_input(_input)


func _place_macro(slot: int, delta: float) -> void:
	var turn := _move() * TURN_SPEED * delta
	_turn_head(-turn.x, -turn.y)
	position = FocusHead.seat(slot)
	_cam.fov = Rules.CAM_FOV
	_cam.global_position = position
	_cam.rotation = Vector3(-atan2(Rules.CAM_H, Rules.CAM_OUT) + _tilt, (PI if slot == 0 else 0.0) + _turn, 0.0)


func _turn_head(turn: float, tilt: float) -> void:
	_turn = clampf(_turn + turn, -TURN, TURN)
	_tilt = clampf(_tilt + tilt, -TILT_DOWN, TILT_UP)


func _place_possessed(commander: Commander) -> void:
	_cam.fov = Rules.SOLDIER_FOV
	_cam.global_position = commander.possessed.global_position + Vector3(0.0, Rules.EYE_H, 0.0)
	_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _fill_input() -> void:
	var play := not _typing()
	_input.yaw = _yaw
	_input.pitch = _pitch
	_input.move = _move() if _possessed else Vector2.ZERO
	_input.focus = _aim_on_table()
	_input.possess = play and Input.is_physical_key_pressed(KEY_E)
	_input.hop = play and Input.is_physical_key_pressed(KEY_Q)
	_input.leave = play and Input.is_physical_key_pressed(KEY_ESCAPE)
	_input.gather = play and Input.is_physical_key_pressed(KEY_F)
	_input.deliver = play and Input.is_physical_key_pressed(KEY_R)
	_input.strike = play and Input.is_physical_key_pressed(KEY_C)
	_input.fire = play and _possessed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _move() -> Vector2:
	if _typing():
		return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return (keys + Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")).limit_length(1.0)


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func _aim_on_table() -> Vector3:
	var at := get_viewport().get_visible_rect().size * 0.5 if _possessed else get_viewport().get_mouse_position()
	var from := _cam.project_ray_origin(at)
	var dir := _cam.project_ray_normal(at)
	# Level or upward looks never meet the table: aim far ahead instead.
	if dir.y > -0.02:
		return Vector3(from.x + dir.x * 100.0, 0.0, from.z + dir.z * 100.0)
	return from + dir * (-from.y / dir.y)


func _local_commander() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null
