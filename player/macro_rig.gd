extends Node3D

# How far the head turns from the table center, in radians.
const TURN := 0.6
const TILT_UP := 0.7
const TILT_DOWN := 0.3
const TURN_SPEED := 0.9
# Rest slightly toward your own base.
const REST := 0.12
# Where the flight into a soldier has finished turning toward it, and where it starts turning to the soldier's own view.
const FLIGHT_TURNED := 0.45
const FLIGHT_LEVELS := 0.5

var _turn := REST
var _tilt := 0.0
var _input := PlayInput.new()
var _yaw := 0.0
var _pitch := 0.0
# The local commander's mode as last drawn. Only _change_view() sets it.
var _mode := Commander.Mode.TABLE
# The view the flight started from.
var _from := Vector3.ZERO
var _from_yaw := 0.0
var _from_pitch := 0.0
var _from_fov := Rules.CAM_FOV
var _cam: Camera3D
var _touch: CanvasLayer
# Where a finger tapped, kept until the next tap so a short tap still reaches a tick.
var _tap := Vector2.INF
var _tap_frames := 0
# The table button this tap was for, or "" when it possesses.
var _tap_action := ""
var _click_held := false
var _mortar_button := false


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_touch = get_parent().get_node_or_null("TouchPad") as CanvasLayer
	if _touch:
		_touch.visible = DisplayServer.is_touchscreen_available()
		_touch.tapped.connect(_on_tap)


# A tap is held for a few frames: a press shorter than a tick can otherwise be missed.
func _on_tap(at: Vector2) -> void:
	_tap = at
	_tap_frames = 6
	_tap_action = ""
	for action: String in _touch.PLANS:
		if _touching(action):
			_tap_action = action
		_touch.held[action] = false


func look(relative: Vector2) -> void:
	# The aim is fixed during the flight, so the camera has one place to land.
	if _menu_open() or _mode == Commander.Mode.POSSESSING or _mode == Commander.Mode.LEAVING:
		return
	var rise := -relative.y if not Prefs.invert else relative.y
	_yaw -= relative.x * 0.005 * Prefs.look
	_pitch = clampf(_pitch + rise * 0.005 * Prefs.look, -1.2, 1.4)


func turn_table(relative: Vector2) -> void:
	if _menu_open() or _mode == Commander.Mode.LEAVING:
		return
	_turn_head(-relative.x * 0.002 * Prefs.look, -relative.y * 0.002 * Prefs.look)


func _menu_open() -> bool:
	var menu := get_parent().get_node_or_null("Menu")
	return menu != null and bool(menu.get("settings_open"))


func _touching(action: String) -> bool:
	return _touch != null and _touch.visible and bool(_touch.held.get(action, false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseMotion and _mode == Commander.Mode.TABLE and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_RIGHT:
		turn_table((event as InputEventMouseMotion).relative)
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()
		if event.button_index == MOUSE_BUTTON_RIGHT and _mode == Commander.Mode.POSSESSED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var commander := _local_commander()
	var slot := 0 if commander == null else commander.slot
	var mode := Commander.Mode.TABLE if commander == null else commander.mode
	if mode != _mode:
		_change_view(mode, commander)
	match _mode:
		Commander.Mode.TABLE, Commander.Mode.SPECTATING:
			_place_macro(slot, delta)
		Commander.Mode.POSSESSING:
			_place_flight(commander)
		Commander.Mode.LEAVING:
			_place_return(commander)
		Commander.Mode.POSSESSED:
			_place_possessed(commander)
	_fill_input()
	Purr.set_input(_input)


func _change_view(next: Commander.Mode, commander: Commander) -> void:
	var slot := 0 if commander == null else commander.slot
	var was_inside := _is_inside(_mode)
	var hopped := _mode == Commander.Mode.POSSESSED and next == Commander.Mode.POSSESSING
	_mode = next
	if _is_inside(next) != was_inside:
		# A touch screen has no pointer to capture: a finger drag looks around instead.
		var touching := _touch != null and _touch.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if was_inside or touching else Input.MOUSE_MODE_CAPTURED
		# Step into the body facing the enemy base.
		_yaw = PI * 0.5 if slot == 0 else -PI * 0.5
		_pitch = -0.1
	if hopped and commander != null and is_instance_valid(commander.possessed):
		# The new soldier keeps its own facing, so the camera lands looking that way.
		var forward := commander.possessed.quaternion * Vector3(0.0, 0.0, -1.0)
		_yaw = atan2(-forward.x, -forward.z)
		_pitch = -0.1
	if next == Commander.Mode.POSSESSING or next == Commander.Mode.LEAVING:
		_from = _cam.global_position
		_from_yaw = _cam.rotation.y
		_from_pitch = _cam.rotation.x
		_from_fov = _cam.fov


func _is_inside(mode: Commander.Mode) -> bool:
	return mode == Commander.Mode.POSSESSING or mode == Commander.Mode.POSSESSED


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
	# A dead soldier can be gone a frame before the mode says so. Hold the view until then.
	if not is_instance_valid(commander.possessed):
		return
	_cam.fov = Rules.SOLDIER_FOV
	_cam.global_position = _eye(commander.possessed)
	_cam.rotation = Vector3(_pitch, _yaw, 0.0)


# The zoom into a soldier: turn toward it, fly at it, then level out into its own view.
# It ends exactly on _place_possessed(), so the last step is not a cut.
func _place_flight(commander: Commander) -> void:
	if not is_instance_valid(commander.possessed):
		return
	var t := clampf(commander.possess_time / Rules.POSSESS_SEC, 0.0, 1.0)
	var eye := _eye(commander.possessed)
	var way := _from.direction_to(eye)
	var turned := _ease(t / FLIGHT_TURNED)
	var levelled := _ease((t - FLIGHT_LEVELS) / (1.0 - FLIGHT_LEVELS))
	var yaw := lerp_angle(lerp_angle(_from_yaw, atan2(-way.x, -way.z), turned), _yaw, levelled)
	var pitch := lerpf(lerpf(_from_pitch, asin(clampf(way.y, -1.0, 1.0)), turned), _pitch, levelled)
	_cam.global_position = _from.lerp(eye, _ease(t))
	_cam.rotation = Vector3(pitch, yaw, 0.0)
	_cam.fov = lerpf(_from_fov, Rules.SOLDIER_FOV, _ease(t))


# The zoom back out: fly from the soldier's eyes to the seat and settle on the table view.
func _place_return(commander: Commander) -> void:
	var seat := FocusHead.seat(commander.slot)
	var table_pitch := -atan2(Rules.CAM_H, Rules.CAM_OUT) + _tilt
	var table_yaw := (PI if commander.slot == 0 else 0.0) + _turn
	var eased := _ease(clampf(commander.possess_time / Rules.POSSESS_SEC, 0.0, 1.0))
	_cam.global_position = _from.lerp(seat, eased)
	_cam.rotation = Vector3(lerpf(_from_pitch, table_pitch, eased), lerp_angle(_from_yaw, table_yaw, eased), 0.0)
	_cam.fov = lerpf(_from_fov, Rules.CAM_FOV, eased)


func _eye(soldier: Soldier) -> Vector3:
	return soldier.global_position + Vector3(0.0, Rules.EYE_H, 0.0)


# Starts and stops with no speed and no jolt.
func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _fill_input() -> void:
	var play := not _typing() and not _menu_open()
	var table := play and _mode == Commander.Mode.TABLE
	var inside := play and _mode == Commander.Mode.POSSESSED
	_input.yaw = _yaw
	_input.pitch = _pitch
	_input.move = _move() if inside else Vector2.ZERO
	_input.focus = _aim_on_table()
	var commander := _local_commander()
	var aiming := commander != null and commander.aiming
	var built := false
	if commander != null:
		for mortar: Mortar in Simulated.find_all(Mortar):
			if mortar.slot == commander.slot and mortar.built():
				built = true
	# A tap on the table stands in for the E key. Aiming a mortar owns that tap.
	_input.possess = table and not aiming and (Input.is_physical_key_pressed(KEY_E) or _tapped(""))
	_input.plan = table and (Input.is_physical_key_pressed(KEY_B) or _tapped("bridge"))
	_input.pipe = table and (Input.is_physical_key_pressed(KEY_P) or _tapped("pipe"))
	# A built mortar starts aiming on M, or on the Mortar button. An unbuilt plan still waits for the table tap.
	var mortar_button := _touching("mortar")
	_input.mortar = table and (Input.is_physical_key_pressed(KEY_M) or _tapped("mortar") or (mortar_button and not _mortar_button and built))
	_mortar_button = mortar_button
	_input.trench = table and (Input.is_physical_key_pressed(KEY_T) or _tapped("trench"))
	var menu := get_parent().get_node_or_null("Menu")
	var over_menu := menu != null and bool(menu.call("covers", get_viewport().get_mouse_position()))
	var click := table and not over_menu and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var tap_lock: bool = aiming and _tap_frames > 0 and _tap_action != "order"
	_input.order = table and ((click and not _click_held) or _tapped("order") or tap_lock)
	_click_held = click
	_input.hop = inside and (Input.is_physical_key_pressed(KEY_Q) or _touching("hop"))
	# Esc only cancels the flight in. Leaving a soldier is a hop aimed at your own head.
	_input.leave = play and _mode == Commander.Mode.POSSESSING and (Input.is_physical_key_pressed(KEY_ESCAPE) or _touching("back"))
	_input.gather = inside and (Input.is_physical_key_pressed(KEY_F) or _touching("gather"))
	_input.deliver = inside and (Input.is_physical_key_pressed(KEY_R) or _touching("deliver"))
	# Godot reports a finger as a left click too, so with touch controls up only a captured mouse may fire.
	var mouse_fires := _touch == null or not _touch.visible or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_input.fire = inside and ((mouse_fires and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or _touching("fire"))
	if _tap_frames > 0:
		_tap_frames -= 1
		if _tap_frames == 0:
			_tap = Vector2.INF


func _tapped(action: String) -> bool:
	return _tap_frames > 0 and _tap_action == action


func _move() -> Vector2:
	if _typing() or _menu_open():
		return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var stick := _touch.stick as Vector2 if _touch != null and _touch.visible else Vector2.ZERO
	return (keys + stick + Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")).limit_length(1.0)


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func _aim_on_table() -> Vector3:
	var at := get_viewport().get_visible_rect().size * 0.5 if _is_inside(_mode) else get_viewport().get_mouse_position()
	if _tap != Vector2.INF and not _is_inside(_mode):
		at = _tap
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
