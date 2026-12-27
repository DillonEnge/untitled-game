extends Node3D

var _input := PlayInput.new()
var _yaw := 0.0
var _pitch := -0.45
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
		_pitch = clampf(_pitch - motion.relative.y * 0.005, -1.2, 0.2)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var commander := _local_commander()
	var slot := 0 if commander == null else commander.slot
	var mode := 0 if commander == null else commander.mode
	if mode == 1 and commander != null and commander.possessed != null:
		_place_possessed(commander)
	else:
		_place_macro(slot, delta)
	_fill_input(commander)
	Purr.set_input(_input)


func _place_macro(slot: int, delta: float) -> void:
	var side := 1.0 if slot == 0 else -1.0
	var pan := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	position.x = clampf(position.x + pan.x * 6.0 * delta, -Rules.CAM_PAN, Rules.CAM_PAN)
	position.y = Rules.CAM_H
	position.z = side * Rules.CAM_OUT
	var target := Vector3(position.x, 0.0, 0.0)
	_cam.global_position = global_position
	_cam.look_at(target, Vector3.UP)
	_yaw = _cam.rotation.y
	_pitch = _cam.rotation.x


func _place_possessed(commander: Commander) -> void:
	var body := commander.possessed
	_cam.global_position = body.global_position + Vector3(0.0, 1.15, 0.0)
	_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _fill_input(commander: Commander) -> void:
	_input.yaw = _yaw
	_input.pitch = _pitch
	_input.move = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	_input.pan = _input.move
	_input.focus = _mouse_on_table()
	if commander != null and commander.mode != 1:
		_input.move = Vector2.ZERO


func _mouse_on_table() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var from := _cam.project_ray_origin(mouse)
	var dir := _cam.project_ray_normal(mouse)
	if absf(dir.y) < 0.0001:
		return Vector3.ZERO
	var t := -from.y / dir.y
	if t < 0.0:
		return Vector3.ZERO
	return from + dir * t


func _local_commander() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null
