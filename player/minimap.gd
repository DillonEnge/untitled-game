extends Control

# The whole table from above, own base on the left: the ground, the weather and what your side has. Of the enemy it shows only where
# the base is. To find the rest, look at the table. A click turns the view there. A right click sends the selection.

const SIZE := Vector2(196.0, 104.0)

# Set by the HUD: the spot of the newest alert, and how long it still blinks.
var alert := Vector3.ZERO
var alert_left := 0.0

# It is drawn this often, in seconds. That is smooth enough at its size.
const REDRAW := 0.05

var _wait := 0.0
var _side := 1.0
@onready var _orders := get_node("../../Orders") as Orders
@onready var _rig := get_node("../../MacroRig")


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	add_to_group("ui")


func _process(delta: float) -> void:
	alert_left = maxf(0.0, alert_left - delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = REDRAW
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if not _orders.at_table():
		return
	if (button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT) or (motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_rig.look_at_table(_world((event as InputEventMouse).position))
	elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT and not _orders.selected.is_empty():
		_orders.chained(button.shift_pressed or _orders.adding, _orders._move.bind(_orders.selected, _world(button.position)))
	accept_event()


func _map(at: Vector3) -> Vector2:
	return Vector2(0.5 - _side * at.x / (2.0 * Rules.TABLE_HX), 0.5 - _side * at.z / (2.0 * Rules.TABLE_HZ)).clampf(0.0, 1.0) * size


func _world(at: Vector2) -> Vector3:
	return Vector3((0.5 - at.x / size.x) * _side * 2.0 * Rules.TABLE_HX, 0.0, (0.5 - at.y / size.y) * _side * 2.0 * Rules.TABLE_HZ)


func _dot(at: Vector3, color: Color, wide: float) -> void:
	draw_rect(Rect2(_map(at) - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.105, 0.12, 0.94))
	var me := Ui.me()
	if me == null:
		return
	_side = 1.0 if me.slot == 0 else -1.0
	if _side > 0.0:
		draw_set_transform(size, 0.0, -Vector2.ONE)
	draw_texture_rect(WarView.relief, Rect2(Vector2.ZERO, size), false)
	draw_set_transform(Vector2.ZERO)
	var river := Rules.RIVER_HX / Rules.TABLE_HX * size.x
	var course := PackedVector2Array()
	for i in 49:
		var z := (i / 24.0 - 1.0) * Rules.TABLE_HZ
		course.append(_map(Vector3(Rules.river_x(z), 0.0, z)))
	draw_polyline(course, Color(0.5, 0.27, 0.66), river)
	var skies := Simulated.find_all(Air)
	var pond := 0
	for spot in Air.pond_spots():
		for side: float in [1.0, -1.0]:
			var filled: float = 0.85 if skies.is_empty() else (skies[0] as Air).brim(pond)
			pond += 1
			var edge := PackedVector2Array()
			for i in 24:
				var out := spot.y * filled * Air.shore(TAU * i / 24.0, spot)
				edge.append(_map(Vector3((spot.x + cos(TAU * i / 24.0) * out) * side, 0.0, spot.z + sin(TAU * i / 24.0) * out)))
			draw_colored_polygon(edge, Color(0.16, 0.45, 0.62))
	for building: Building in Simulated.find_all(Building):
		_dot(building.position, Color(0.42, 0.4, 0.36), 4.0)
	# Cloud, fog and rain, under everything that moves.
	if AirView.cover != null:
		if _side > 0.0:
			draw_set_transform(size, 0.0, -Vector2.ONE)
		draw_texture_rect(AirView.cover, Rect2(Vector2.ZERO, size), false)
		draw_set_transform(Vector2.ZERO)
	# The wind, which is where the clouds go.
	for air: Air in skies:
		for i in 18:
			var at := Vector3((i % 6 - 2.5) / 3.0 * Rules.TABLE_HX, 0.0, (i / 6 - 1) * 0.6 * Rules.TABLE_HZ)
			var push := air.wind(at)
			var way := (_map(at + Vector3(push.x, 0.0, push.y)) - _map(at)).normalized() * clampf(push.length(), 0.0, 10.0)
			if way.length() > 2.0:
				var tip := _map(at) + way
				draw_line(_map(at), tip, Color(1, 1, 1, 0.45), 1.0, true)
				draw_polyline([tip - way.normalized().rotated(0.6) * 3.5, tip, tip - way.normalized().rotated(-0.6) * 3.5], Color(1, 1, 1, 0.45), 1.0, true)
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0:
			_dot(deposit.position, Color(0.75, 0.82, 0.92), 2.5)
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == me.slot:
			_dot(bridge.position, Color(Ui.team(bridge.slot), 1.0 if bridge.built() else 0.45), 5.0)
	for slot in 2:
		_dot(Vector3(Rules.BASE_X if slot == 0 else -Rules.BASE_X, 0.0, 0.0), Color(Ui.team(slot), 0.45), 10.0)
	for kind: Script in [Worker, Soldier, Humvee]:
		for unit: Node3D in Simulated.find_all(kind):
			var slot: int = unit.slot if unit is Humvee else unit.team_slot
			if slot == me.slot and unit.visible:
				_dot(unit.position, Color.WHITE if _orders.selected.has(unit) else Ui.team(slot), 3.0 if unit is Worker else 4.0)
	for fact in _orders.scouted.facts():
		_dot(fact.at, Color(Ui.team(1 - me.slot), clampf(1.0 - (Match.time - float(fact.when)) / BotKnowledge.GLASSES, 0.0, 1.0)), 4.0)
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.ping_left > 0.0:
			draw_arc(_map(head.ping_at), 4.0 + 4.0 * fmod(head.ping_left, 1.0), 0.0, TAU, 16, Color.WHITE, 1.5)
	if alert_left > 0.0 and fmod(alert_left, 0.5) > 0.2:
		draw_arc(_map(alert), 7.0, 0.0, TAU, 16, Ui.BAD, 2.0)
	if me.possessed != null and is_instance_valid(me.possessed):
		var at := _map(me.possessed.position)
		var forward := -get_viewport().get_camera_3d().global_basis.z
		draw_line(at, at + Vector2(-forward.x, -forward.z).normalized() * _side * 11.0, Color.WHITE, 2.0)
		draw_circle(at, 3.0, Color.WHITE)
	elif me.mode == Commander.Mode.TABLE:
		var view := get_viewport_rect().size
		var line := PackedVector2Array()
		for corner: Vector2 in [Vector2.ZERO, Vector2(view.x, 0.0), view, Vector2(0.0, view.y), Vector2.ZERO]:
			line.append(_map(_rig.ground(corner)))
		draw_polyline(line, Color(1, 1, 1, 0.55), 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Ui.LINE, false, 1.0)
