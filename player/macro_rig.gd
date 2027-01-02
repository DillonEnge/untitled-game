extends Node3D

# How far the head turns from the table center, in radians.
const TURN := 0.8
const TILT_UP := 0.7
const TILT_DOWN := 0.5
# Rest a little lower than the middle of the table, which lifts the board clear of the panels along the bottom.
const LEAN := 0.07
# The narrowest view the wheel reaches, in degrees.
const ZOOM_FOV := 9.0
const ZOOM_STEP := 1.18
# Holding the zoom key narrows the view to this: at the table, and on foot.
const PEEK_FOV := 15.0
const AIM_FOV := 25.0
const TURN_SPEED := 0.9
# Rest slightly toward your own base.
const REST := 0.12
# On the way into a unit and back the camera does not travel. It closes in on the goal, jumps halfway, and opens up again.
# signal_view.gd hides the jump. This many meters around the goal are in view just before it.
const CLOSE_UP := 7.0
# The angle right after the jump, in degrees.
const WAKE_FOV := 112.0
# How many frames each view of _warm_up() stays. The lights and the haze follow the camera one frame late.
# A few more paints come into view with each of them, so that the bar keeps moving.
const WARM_FRAMES := 6

var _turn := REST
var _tilt := 0.0
var _input := PlayInput.new()
var _yaw := 0.0
var _pitch := 0.0
# The local commander's mode as last drawn. Only _change_view() sets it.
# The head of the soldier that died under control: its node, and where the view sits in it.
var _head := {}
var _mode := Commander.Mode.TABLE
# The view the flight started from.
var _from := Vector3.ZERO
var _from_yaw := 0.0
var _from_pitch := 0.0
var _from_fov := Rules.CAM_FOV
var _cam: Camera3D
# The table view's angle. The wheel sets the goal, and the spot under the pointer stays under it on the way.
var _fov := Rules.CAM_FOV
var _fov_goal := Rules.CAM_FOV
# The view with no zoom, for this shape of screen.
var _widest := Rules.CAM_FOV
var _zoom_spot := Vector3.ZERO
var _zoom_at := Vector2.ZERO
# While the zoom key is held at the table: the view to go back to, as angle, spot and screen point.
var _peek: Array = []
var _sight_fov := Rules.SOLDIER_FOV
var _touch: CanvasLayer
# True while the mouse is held on foot.
var _held := false
# The humvee being driven and its last heading, so the view turns with it.
var _ride: Humvee
var _ride_yaw := 0.0
# The arms, the rifle and the cab. fx.gd tells it of shots, and the crosshair reads it.
var hands: Node3D = preload("res://player/hands_view.gd").new()
var ceremony := Ceremony.new()
# How long the key to hop has been down, or -1 once it has done its work.
const HOP_HOLD := 0.3
var _hop_held := 0.0
# The eyes follow a step up or down a little late.
var _eye_y := 0.0
# Hides the views of _warm_up(). Gone once they are drawn.
var _cover: CanvasLayer
# How much of _warm_up() is done.
var _done: ProgressBar
var _warmed := 0
var _logo: TextureRect
# Holds one small box for each paint that is first seen in the middle of a match.
var _paints: Node3D
# A shader goes with the last material that uses it, and would be compiled again. So these stay.
var _kept: Array[Material] = []


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)
	add_child(hands)
	add_child(ceremony)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		_cover = CanvasLayer.new()
		_cover.layer = 120
		var sheet := ColorRect.new()
		# The ground of the logo.
		sheet.color = Color8(8, 8, 10)
		sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
		# A drawn line has a shader of its own, and the sight on foot would be the first. This one does not show.
		sheet.draw.connect(func() -> void: sheet.draw_line(Vector2.ZERO, Vector2(9.0, 9.0), sheet.color, 2.0))
		_cover.add_child(sheet)
		_logo = LogoView.new()
		_logo.anchor_right = 1.0
		_logo.anchor_top = 0.03
		_logo.anchor_bottom = 0.84
		_logo.modulate.a = 0.0
		sheet.add_child(_logo)
		var line := Label.new()
		line.text = "Setting up the table"
		line.set_anchors_preset(Control.PRESET_FULL_RECT)
		line.anchor_top = 0.86
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sheet.add_child(line)
		sheet.theme = Ui.theme()
		_done = ProgressBar.new()
		_done.show_percentage = false
		_done.max_value = 1.0
		_done.step = 0.0
		_done.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 4, 0, 0, Color.TRANSPARENT))
		_done.anchor_left = 0.5
		_done.anchor_right = 0.5
		_done.anchor_top = 0.86
		_done.anchor_bottom = 0.86
		_done.offset_left = -160.0
		_done.offset_right = 160.0
		_done.offset_top = 32.0
		_done.offset_bottom = 40.0
		sheet.add_child(_done)
		add_child(_cover)
		# Nothing of the match is drawn while the logo comes up, because the first look at it stops the picture.
		_cam.cull_mask = 0
	_touch = get_parent().get_node_or_null("TouchPad") as CanvasLayer
	if _touch:
		_touch.visible = DisplayServer.is_touchscreen_available()
		_touch.tapped.connect((get_node("../Orders") as Orders).tap)


func look(relative: Vector2) -> void:
	# The aim is fixed during the flight, so the camera has one place to land.
	if _menu_open() or _mode == Commander.Mode.POSSESSING or _mode == Commander.Mode.LEAVING:
		return
	var rise := -relative.y if not Prefs.invert else relative.y
	# Zoomed in, the same movement turns less, so the aim stays steady.
	var step := 0.005 * Prefs.look * _sight_fov / Rules.SOLDIER_FOV
	_yaw -= relative.x * step
	_pitch = clampf(_pitch + rise * step, -1.2, 1.4)


func turn_table(relative: Vector2) -> void:
	if _menu_open() or _mode == Commander.Mode.LEAVING:
		return
	# Zoomed in, the same drag turns less, so the board follows the pointer alike.
	var step := 0.002 * Prefs.look * _fov / Rules.CAM_FOV
	_turn_head(-relative.x * step, -relative.y * step)


func _menu_open() -> bool:
	var menu := get_parent().get_node_or_null("Menu")
	return ceremony.visible or menu != null and bool(menu.get("settings_open"))


func _touching(action: String) -> bool:
	return _touch != null and _touch.visible and bool(_touch.held.get(action, false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseMotion and _mode == Commander.Mode.TABLE and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		turn_table((event as InputEventMouseMotion).relative)
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()
		if _mode == Commander.Mode.TABLE and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(ZOOM_STEP, event.position)
		elif _mode == Commander.Mode.TABLE and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / ZOOM_STEP, event.position)
		# A browser lets go of the mouse on Esc. A click takes it back.
		if event.button_index == MOUSE_BUTTON_LEFT:
			grab_mouse()


# On foot the mouse aims, so it stays in the window. A touch screen has none to hold.
func grab_mouse() -> void:
	if _mode == Commander.Mode.POSSESSED and not _menu_open() and not (_touch != null and _touch.visible):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# More than 1 goes closer. The spot under this point of the screen stays there.
func zoom(by: float, at: Vector2) -> void:
	if _menu_open() or _mode != Commander.Mode.TABLE:
		return
	_fov_goal = clampf(_fov_goal / by, ZOOM_FOV, _widest)
	_zoom_at = at
	_zoom_spot = ground(at)


func _zoom_held() -> bool:
	if _typing() or _menu_open():
		return false
	if _mode == Commander.Mode.TABLE:
		return Input.is_physical_key_pressed(KEY_F)
	return Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _touching("zoom")


# Goes in on the pointer while the key is down, and back to the same view after.
func _peek_table() -> void:
	if _zoom_held() == not _peek.is_empty():
		return
	if _peek.is_empty():
		var at := get_viewport().get_mouse_position()
		_peek = [_fov_goal, ground(at), at]
		zoom(maxf(_fov_goal / PEEK_FOV, 1.5), at)
	else:
		_fov_goal = _peek[0]
		_zoom_spot = _peek[1]
		_zoom_at = _peek[2]
		_peek = []


# Turns the table view so this spot is in the middle.
func look_at_table(at: Vector3) -> void:
	_fov_goal = _fov
	_turn_by(-_cam.global_basis.z, _cam.global_position.direction_to(at))


func _turn_by(from: Vector3, to: Vector3) -> void:
	_turn_head(angle_difference(atan2(-from.x, -from.z), atan2(-to.x, -to.z)), asin(to.y) - asin(from.y))


# Where the view looks. The prompts on foot use it.
func sight() -> Vector3:
	return -_cam.global_basis.z


func _process(delta: float) -> void:
	var commander := _local_commander()
	if _cover != null:
		_logo.modulate.a = minf(1.0, _logo.modulate.a + minf(delta, 0.05) * 1.2)
	if _cover != null and commander != null and _warm_up(commander.slot):
		return
	var slot := 0 if commander == null else commander.slot
	var mode := Commander.Mode.TABLE if commander == null else commander.mode
	if mode != _mode:
		_change_view(mode, commander)
	var seat := Transform3D(Basis.from_euler(_table_view(slot)), FocusHead.seat(slot))
	match _mode if not ceremony.shoot(_cam, commander, seat) else -1:
		Commander.Mode.TABLE:
			_place_macro(slot, delta)
		Commander.Mode.SPECTATING:
			_ride_head()
		Commander.Mode.POSSESSING:
			_place_flight(commander, delta)
		Commander.Mode.LEAVING:
			_place_return(commander)
		Commander.Mode.POSSESSED:
			_place_possessed(commander, delta)
	# Nothing is close to the seat, and a far near plane keeps thin things on the ground from flickering through it.
	_cam.near = 0.05 if _cam.global_position.y < Rules.GLASS_H else 1.0
	# A browser keeps Esc for itself and only lets go of the mouse, so that opens the menu there.
	var free := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	if _held and free and _mode == Commander.Mode.POSSESSED and not _menu_open():
		get_node("../Menu").call("toggle")
	_held = not free
	_fill_input()
	Purr.set_input(_input)


# A shader is compiled when it is first drawn, which would stop the picture in the middle of the first flight.
# So look once from the ground, where the light and the haze differ, and from the way back to the seat. True until done.
func _warm_up(slot: int) -> bool:
	if _logo.modulate.a < 1.0 or Simulated.find_all(Soldier).is_empty():
		return true
	_cam.cull_mask = 0xFFFFF
	var seat := FocusHead.seat(slot)
	var middle := WarView.on_ground(Vector3(0.0, 0.0, seat.z * 0.4))
	var views: Array[Array] = [
		[middle + Vector3.UP * Rules.EYE_H, seat],
		[middle + Vector3.UP * Rules.EYE_H, Vector3(Rules.BASE_X, 0.0, 0.0)],
		[middle + Vector3.UP * Rules.EYE_H, Vector3(-Rules.BASE_X, 0.0, 0.0)],
		[(Simulated.find_all(Soldier)[0] as Soldier).position + Vector3(4.0, 2.0, 4.0), (Simulated.find_all(Soldier)[0] as Soldier).position],
		[middle + Vector3.UP * (Rules.GLASS_H + 5.0), seat],
		[seat.lerp(middle, 0.4), seat],
		[seat, Vector3.ZERO],
		# The same for the moon, which is a light of another kind.
		[middle + Vector3.UP * Rules.EYE_H, seat, "moon"],
		[seat, Vector3.ZERO, "moon"],
	]
	if _paints == null:
		_show_paints()
	# Last in the frame, so the lights stay as set here.
	process_priority = 100
	var step := _warmed / WARM_FRAMES
	_warmed += 1
	# The first views find the most to compile, so the bar runs ahead of the count to keep to the time it takes.
	_done.value = pow(float(_warmed) / float(views.size() * WARM_FRAMES), 0.35)
	if step >= views.size():
		_cover.queue_free()
		_cover = null
		_paints.queue_free()
		hands.call("enter", self)
		hands.call("enter", null)
		process_priority = 0
		return false
	_cam.fov = Rules.SOLDIER_FOV
	_cam.near = 0.05
	_cam.look_at_from_position(views[step][0], views[step][1])
	hands.call("warm", _cam, slot)
	var batch := ceilf(float(_paints.get_child_count()) / float(WARM_FRAMES - 1))
	for paint: Node3D in _paints.get_children():
		paint.visible = paint.get_index() < batch * ((_warmed - 1) % WARM_FRAMES)
	# In the views of the table they lie on it, where the moon and lightning reach them.
	_paints.global_position = Vector3(0.0, 1.0, 0.0) if views[step][1] == Vector3.ZERO else _cam.global_transform * Vector3(0.0, 0.0, -4.0)
	var lights: String = views[step][2] if views[step].size() > 2 else ""
	if lights == "moon":
		(get_node("../SkyView").get("_spot") as Light3D).visible = false
		(get_node("../SkyView").get("_light") as Light3D).visible = true
	return true


# A plan, lightning, a ring, what is being placed, and the flash of a shot. They stand in front of the camera in every view of _warm_up().
func _show_paints() -> void:
	_paints = Node3D.new()
	_paints.position.z = -4.0
	_cam.add_child(_paints)
	var plan := BoardView.material()
	plan.albedo_color = BoardView.GHOST
	plan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var storm := get_node("../Storm")
	var placed := get_node("../Orders").call("_make_ghost", "B") as MeshInstance3D
	var ring := Fx.make_ring(1.0, 0.1, Color.WHITE)
	# The lights of a humvee.
	var lit := BoardView.material()
	lit.emission_enabled = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.3
	# The bodies of the players, plain and glowing. The haze does not reach them, and only the light of the hall does.
	var body := BoardView.material()
	body.disable_fog = true
	var shining := body.duplicate() as StandardMaterial3D
	shining.emission_enabled = true
	var eye := ShaderMaterial.new()
	eye.shader = preload("res://battlefield/eye.gdshader")
	# Their clothes and shoes, painted on their points.
	var cloth := BoardView.painted(BoardView.material("suit"))
	cloth.disable_fog = true
	var leather := BoardView.painted(BoardView.material("shoe"))
	leather.disable_fog = true
	var hair := ShaderMaterial.new()
	hair.shader = preload("res://battlefield/hair.gdshader")
	var hall: Array[Material] = [body, shining, eye, cloth, leather, hair]
	# What the war leaves behind.
	var war := get_node("../WarView")
	# Drawing many at once is a shader of its own, and each one takes a while to compile. So only what is drawn that way gets it.
	var white := Fx._glow(Color.WHITE)
	var glazed := BoardView.material("clear")
	glazed.albedo_color = BoardView.PARTS["clear"]
	glazed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var burnt := war.call("_color", "char") as Material
	var single: Array[Material] = [WarView.wall_paint(), SpillView.paint(), Debris.paint(), BoardView.material("pane"), glazed, body, shining, eye, cloth, leather, hair, storm.get("_ink"), storm.get("_haze"), ring.material_override, Fx._glow(Color(1.0, 1.0, 1.0, 0.5)), plan, lit, placed.material_override, burnt, white]
	var many: Array[Material] = [WarView.lying(Color.WHITE), Damage._bright(), PipeView.glass(), PipeView.flow(), WarView.smoke_paint(), war.call("_color", "tree"), plan, lit, placed.material_override, burnt, white]
	for paint in single:
		_kept.append(paint)
		var one := MeshInstance3D.new()
		one.mesh = box
		one.material_override = paint
		one.position.x = _paints.get_child_count() * 0.12 - 1.0
		if paint in hall:
			one.layers = SkyView.HALL_LAYER
		_paints.add_child(one)
	for paint in many:
		_kept.append(paint)
		_paints.add_child(_many(box, paint, Vector3(_paints.get_child_count() * 0.12 - 2.6, 0.5, 0.0)))
	# Flying bits.
	var tinted := WarView.smoke_paint()
	tinted.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_kept.append(tinted)
	_paints.add_child(_many(box, tinted, Vector3.ZERO))
	placed.free()
	ring.free()


func _many(what: Mesh, paint: Material, at: Vector3) -> MultiMeshInstance3D:
	var bits := MultiMeshInstance3D.new()
	bits.multimesh = MultiMesh.new()
	bits.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	bits.multimesh.mesh = what
	bits.multimesh.instance_count = 1
	bits.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	bits.material_override = paint
	bits.position = at
	return bits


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
	if next != Commander.Mode.POSSESSED:
		hands.call("enter", null)
	_head = {}
	if hopped and commander != null and is_instance_valid(commander.possessed):
		# The new soldier keeps its own facing, so the camera lands looking that way.
		var forward := commander.possessed.quaternion * Vector3(0.0, 0.0, -1.0)
		_yaw = atan2(-forward.x, -forward.z)
		_pitch = -0.1
	if next == Commander.Mode.POSSESSING and commander != null and is_instance_valid(commander.possessed) and commander.possessed.ride != null:
		_yaw = commander.possessed.ride.global_rotation.y
	if next == Commander.Mode.POSSESSING or next == Commander.Mode.LEAVING:
		_from = _cam.global_position
		_from_yaw = _cam.rotation.y
		_from_pitch = _cam.rotation.x
		_from_fov = _cam.fov
		_sight_fov = Rules.SOLDIER_FOV


func _is_inside(mode: Commander.Mode) -> bool:
	return mode in [Commander.Mode.POSSESSING, Commander.Mode.POSSESSED, Commander.Mode.SPECTATING]


# The soldier blew up. The view stays in its head as that flies off, tumbles and comes to rest, until its signal is gone.
func _ride_head() -> void:
	var flying := (get_node("../WarView") as WarView).debris.flying
	# A rocket can blow up several at once, so look through them all.
	for unit: Array in flying if _head.is_empty() else []:
		for bit: Dictionary in unit:
			var skull := bit.node as Node3D
			if bit.kind != "plate" or skull.global_position.distance_to(_cam.global_position) > 0.8:
				continue
			# From inside, its own plates would hide everything.
			skull.visible = false
			bit.spin = (bit.spin as Vector3) * 0.35 * maxf(0.2, Prefs.shake)
			# It ends on its side, so the last look is along the ground and not into it.
			bit.lie = Basis(_cam.global_basis.z, 1.2 if randf() < 0.5 else -1.2) * skull.global_basis
			_head = {"node": skull, "seat": skull.global_transform.affine_inverse() * _cam.global_transform}
	if _head.is_empty() or not is_instance_valid(_head.node):
		return
	var seat := (_head.node as Node3D).global_transform * (_head.seat as Transform3D)
	seat.origin.y = maxf(seat.origin.y, WarView.ground(seat.origin) + 0.15)
	_cam.global_transform = seat.orthonormalized()


func _place_macro(slot: int, delta: float) -> void:
	var wide := Ui.table_fov(get_viewport().get_visible_rect().size)
	if wide != _widest:
		if _fov_goal > _widest - 0.1:
			_fov = wide
			_fov_goal = wide
		_widest = wide
	_peek_table()
	var turn := _move() * TURN_SPEED * delta * _fov / Rules.CAM_FOV
	_turn_head(-turn.x, -turn.y)
	position = FocusHead.seat(slot)
	_cam.global_position = position
	if absf(_fov - _fov_goal) > 0.02:
		_fov = lerpf(_fov, _fov_goal, 1.0 - exp(-delta * 16.0))
		_cam.fov = _fov
		_cam.rotation = _table_view(slot)
		_turn_by(_cam.project_ray_normal(_zoom_at), position.direction_to(_zoom_spot))
	_cam.fov = _fov
	_cam.rotation = _table_view(slot)


func _table_view(slot: int) -> Vector3:
	return Vector3(-atan2(Rules.CAM_H, Rules.CAM_OUT) - LEAN + _tilt, (PI if slot == 0 else 0.0) + _turn, 0.0)


func _turn_head(turn: float, tilt: float) -> void:
	_turn = clampf(_turn + turn, -TURN, TURN)
	_tilt = clampf(_tilt + tilt, -TILT_DOWN, TILT_UP)


func _place_possessed(commander: Commander, delta: float) -> void:
	# A dead soldier can be gone a frame before the mode says so. Hold the view until then.
	if not is_instance_valid(commander.possessed):
		return
	_sight_fov = lerpf(_sight_fov, AIM_FOV if _zoom_held() else Rules.SOLDIER_FOV, 1.0 - exp(-delta * 18.0))
	_cam.fov = _sight_fov
	_place_inside(commander, delta)


# The camera behind the eyes of the unit, with what they see of it.
func _place_inside(commander: Commander, delta: float) -> void:
	var body := commander.possessed
	var ride := body.ride
	var jolt := Vector2.ZERO
	if Fx.live != null and Fx.live.shake > 0.0:
		jolt = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * Fx.live.shake * 0.035 * Prefs.shake
	if body.gunning():
		# In the hatch they stand as on the ground, and the rifle stays on its mark while the humvee turns under them.
		_ride = null
		if hands.get("_unit") != body:
			hands.call("enter", body)
		hands.call("glide", body, _yaw, _pitch, _zoom_held(), Prefs.shake, delta)
		var stands := Basis.from_euler(Vector3(_pitch + jolt.x + hands.punch, _yaw + jolt.y, hands.roll))
		_eye_y = body.global_position.y
		_cam.global_transform = Transform3D(stands, BoardView.in_hatch(body).origin)
		hands.call("show_rifle", _cam, commander.slot)
		return
	if ride != null and is_instance_valid(ride):
		hands.call("enter", ride)
		# A look to the side stays to the side while the humvee turns. Getting in faces the view forward.
		var heading := ride.global_rotation.y
		if ride != _ride:
			_yaw = heading
			_pitch = -0.06
		else:
			_yaw += angle_difference(_ride_yaw, heading)
		_ride_yaw = heading
		_ride = ride
		var seat: Transform3D = hands.call("seat", ride, Prefs.shake, delta)
		var look := Basis.from_euler(Vector3(_pitch + jolt.x + hands.punch, _yaw - heading + jolt.y, hands.roll))
		_cam.global_transform = Transform3D(seat.basis * look, seat * (hands.shift as Vector3))
		if ride.driver != body:
			# The seat beside the driver.
			_cam.global_position -= seat.basis.x * ride.eye().x * 2.0
		hands.call("show_cab", ride, seat, _move().x if ride.driver == body else 0.0, commander.slot, delta)
		return
	_ride = null
	if hands.get("_unit") != body:
		hands.call("enter", body)
		_eye_y = body.global_position.y
	_eye_y = lerpf(_eye_y, body.global_position.y, 1.0 - exp(-delta * 16.0))
	_eye_y = clampf(_eye_y, body.global_position.y - 0.25, body.global_position.y + 0.25)
	hands.call("glide", body, _yaw, _pitch, _zoom_held(), Prefs.shake, delta)
	var turn := Basis.from_euler(Vector3(_pitch + jolt.x + hands.punch, _yaw + jolt.y, hands.roll))
	_cam.global_transform = Transform3D(turn, Vector3(body.global_position.x, _eye_y + Rules.EYE_H, body.global_position.z))
	hands.call("show_rifle", _cam, commander.slot)


# Into a unit: the view locks on it and closes in, and behind the rush the camera is already in its head.
# It ends exactly on _place_possessed(), so the last step is not a cut.
func _place_flight(commander: Commander, delta: float) -> void:
	if not is_instance_valid(commander.possessed):
		return
	var t := clampf(commander.possess_time / Rules.POSSESS_SEC, 0.0, 1.0)
	if t < 0.5:
		_close_in(_eye(commander.possessed), t * 2.0)
		return
	_cam.fov = lerpf(WAKE_FOV, Rules.SOLDIER_FOV, 1.0 - pow(1.0 - (t - 0.5) * 2.0, 3.0))
	_place_inside(commander, delta)


# Back out: a last look up at your own head, and then its eyes open on the table.
func _place_return(commander: Commander) -> void:
	var t := clampf(commander.possess_time / Rules.POSSESS_SEC, 0.0, 1.0)
	if t < 0.5:
		_close_in(FocusHead.seat(commander.slot), t * 2.0)
		return
	_cam.global_position = FocusHead.seat(commander.slot)
	_cam.rotation = _table_view(commander.slot)
	_cam.fov = lerpf(_fov * 0.8, _fov, _ease((t - 0.5) * 2.0))


func _close_in(goal: Vector3, part: float) -> void:
	var way := _from.direction_to(goal)
	var turned := _ease(part * 1.4)
	var near := clampf(rad_to_deg(2.0 * atan(CLOSE_UP * 0.5 / maxf(_from.distance_to(goal), 1.0))), 1.5, _from_fov * 0.7)
	_cam.global_position = _from
	_cam.rotation = Vector3(lerpf(_from_pitch, asin(clampf(way.y, -1.0, 1.0)), turned), lerp_angle(_from_yaw, atan2(-way.x, -way.z), turned), 0.0)
	# By parts and not by degrees, so it closes in at an even pace.
	_cam.fov = _from_fov * pow(near / _from_fov, part * part)


func _eye(soldier: Soldier) -> Vector3:
	if soldier.gunning():
		return BoardView.in_hatch(soldier).origin
	if soldier.ride != null and is_instance_valid(soldier.ride):
		return soldier.ride.global_transform * (soldier.ride.eye() * (Vector3.ONE if soldier.ride.driver == soldier else Vector3(-1.0, 1.0, 1.0)))
	return soldier.global_position + Vector3(0.0, Rules.EYE_H, 0.0)


# Starts and stops with no speed and no jolt.
func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _fill_input() -> void:
	var play := not _typing() and not _menu_open()
	var inside := play and _mode == Commander.Mode.POSSESSED
	_input.yaw = _yaw
	_input.pitch = _pitch
	if inside and _ride != null:
		# The seat leans with the ground, so what is in the middle of the view is somewhere else.
		var ahead := sight()
		_input.yaw = atan2(-ahead.x, -ahead.z)
		_input.pitch = asin(clampf(ahead.y, -1.0, 1.0))
	_input.move = _move() if inside else Vector2.ZERO
	_input.focus = pointer()
	_input.hop = _hops(inside)
	# Esc only cancels the flight in. Leaving a soldier is a hop aimed at your own head.
	_input.leave = play and _mode == Commander.Mode.POSSESSING and (Input.is_physical_key_pressed(KEY_ESCAPE) or _touching("back"))
	_input.gather = inside and (Input.is_physical_key_pressed(KEY_F) or _touching("gather"))
	_input.use = inside and (Input.is_physical_key_pressed(KEY_E) or _touching("ride"))
	_input.squad = inside and (Input.is_physical_key_pressed(KEY_G) or _touching("squad"))
	_input.deploy = inside and (Input.is_physical_key_pressed(KEY_U) or _touching("deploy"))
	_input.plant = inside and (Input.is_physical_key_pressed(KEY_C) or _touching("charge"))
	_input.deliver = inside and (Input.is_physical_key_pressed(KEY_R) or _touching("deliver"))
	# Godot reports a finger as a left click too, so with touch controls up only a captured mouse may fire.
	var mouse_fires := _touch == null or not _touch.visible or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_input.fire = inside and ((mouse_fires and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or _touching("fire"))


# A tap hops to what they look at. While the key stays down the soldier looks up at their own head, and then hops to that.
func _hops(inside: bool) -> bool:
	if not (Input.is_physical_key_pressed(KEY_Q) or _touching("hop")):
		_hop_held = 0.0
		return false
	# After a hop the key has to come up first, or it would go on from there.
	if not inside or _hop_held < 0.0:
		_hop_held = -1.0
		return false
	var delta := get_process_delta_time()
	_hop_held += delta
	if _hop_held < HOP_HOLD:
		return true
	var way := _cam.global_position.direction_to(FocusHead.seat(_local_commander().slot))
	var turn := 1.0 - exp(-delta * 9.0)
	_yaw = lerp_angle(_yaw, atan2(-way.x, -way.z), turn)
	_pitch = lerpf(_pitch, asin(way.y), turn)
	return sight().angle_to(way) < 0.03


func _move() -> Vector2:
	if _typing() or _menu_open():
		return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	# At the table those keys belong to the buttons, and the arrows look around.
	if _mode == Commander.Mode.TABLE:
		keys = Vector2.ZERO
	var stick := _touch.stick as Vector2 if _touch != null and _touch.visible else Vector2.ZERO
	return (keys + stick + Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")).limit_length(1.0)


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


# What the player points at: the pointer at the table, the crosshair on foot.
func pointer() -> Vector3:
	return ground(get_viewport().get_visible_rect().size * 0.5 if _is_inside(_mode) else get_viewport().get_mouse_position())


func ground(at: Vector2) -> Vector3:
	return WarView.land(_cam.project_ray_origin(at), _cam.project_ray_normal(at))


func _local_commander() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null
