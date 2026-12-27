extends Node3D

var _input := PlayInput.new()
var _yaw := 0.0
var _pitch := 0.0
var _possessed := false
var _cam: Camera3D


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = Rules.CAM_FOV
	_cam.current = true
	add_child(_cam)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * 0.005
		_pitch = clampf(_pitch - motion.relative.y * 0.005, -1.2, 0.6)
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
	# Slot 0's base is at +X, so it looks from -Z to have that base on the left.
	var side := -1.0 if slot == 0 else 1.0
	position.x = clampf(position.x + _move().x * side * 6.0 * delta, -Rules.CAM_PAN, Rules.CAM_PAN)
	position.y = Rules.CAM_H
	position.z = side * Rules.CAM_OUT
	_cam.global_position = global_position
	_cam.look_at(Vector3(position.x, 0.0, 0.0), Vector3.UP)


func _place_possessed(commander: Commander) -> void:
	_cam.global_position = commander.possessed.global_position + Vector3(0.0, 1.15, 0.0)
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
		return Vector3(from.x + dir.x * 50.0, 0.0, from.z + dir.z * 50.0)
	return from + dir * (-from.y / dir.y)


func _local_commander() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null
