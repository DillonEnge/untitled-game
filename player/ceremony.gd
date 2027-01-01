class_name Ceremony
extends CanvasLayer

# How a match opens and closes. Both players walk to the table and shake hands, and their hearts are plugged in. At the end the
# loser looks down at their heart, sees it stop, and falls over the table. The winner watches from across. The match counts the seconds, so both see the same. body_view.gd moves
# the bodies, and this moves the camera and says who won. macro_rig.gd asks it for the view while the player is away from the table.

# Seconds into the opening: the last step, the hands meet and part, the hearts are plugged in, and the look goes down to the board.
const WALKED := 3.0
const MEET := 3.8
const PART := 5.0
const PLUG := 5.5
const SIT := 5.7
# Seconds into the closing: the eyes are on the heart, its last beat, the look up from it, the fall, the blow on the table, and the words.
const SEES := 1.3
const STOPS := 3.8
const LOOK := 4.6
const FALL := 5.6
const LANDS := 6.2
const SAYS := 6.6

# A machine without a picture does not wait for one. Tests that look at this turn it off.
var brisk := DisplayServer.get_name() == "headless"
var _told := -1
var _fell := false
var _dark := ColorRect.new()
var _words := Label.new()
var _hint := Label.new()


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.theme = Ui.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	for part: Control in [_dark, _words, _hint]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(part)
	_dark.color = Color.BLACK
	_words.add_theme_font_size_override("font_size", 84)
	# High up, clear of who lies on the table.
	_words.anchor_bottom = 0.36
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.offset_bottom = -28.0
	for line: Label in [_words, _hint]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visible = false


# Seconds since the players came in, or -1.
static func opening() -> float:
	return _since(MatchDirector.Stage.OPENING)


# Seconds since a heart stopped, or -1.
static func closing() -> float:
	return _since(MatchDirector.Stage.CLOSING)


static func _since(stage: MatchDirector.Stage) -> float:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if director.stage == stage:
			return director.stage_age
	return -1.0


# The side whose heart stopped, or -1.
static func loser() -> int:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.hp <= 0:
			return heart.slot
	return -1


# How much is left of the beat of a heart: all, less and less once it stops, and none.
static func life(heart: Heart) -> float:
	if heart.hp > 0:
		return 1.0
	var t := closing()
	return clampf(1.0 - t / STOPS, 0.0, 1.0) if t >= 0.0 else 0.0


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var key := event as InputEventKey
	if visible and (button != null and button.pressed or key != null and key.pressed and key.physical_keycode == KEY_SPACE):
		_tell(true)
		get_viewport().set_input_as_handled()


func _tell(skip: bool) -> void:
	var me := Ui.me()
	if me != null and _told != Match.tick:
		_told = Match.tick
		Simulated.send_command(me.show_up, [skip])


# Places the camera for this moment. False when the player is at the table and looks for themselves.
func shoot(cam: Camera3D, me: Commander, table: Transform3D) -> bool:
	visible = me != null and me.away and me.mode == Commander.Mode.TABLE
	if not visible:
		_fell = false
		return false
	if not me.here or brisk and not me.hurry:
		_tell(brisk)
	var start := opening()
	var end := closing()
	_hint.text = "Click to skip" if not me.hurry else "Waiting for the other player to skip"
	if start == 0.0:
		_hint.text = "Waiting for the other player"
	_words.text = ""
	_dark.modulate.a = 0.0
	if start >= 0.0:
		_shoot_opening(cam, me.slot, table, start)
	elif end >= 0.0:
		_shoot_closing(cam, me.slot, table, end)
	return true


func _shoot_opening(cam: Camera3D, slot: int, table: Transform3D, t: float) -> void:
	if t < WALKED:
		# From the side of the hall, slowly closer.
		cam.fov = 58.0
		cam.look_at_from_position(Vector3(800.0 - t * 45.0, 70.0 + t * 12.0, 190.0), Vector3(0.0, 0.0, 0.0))
		_dark.modulate.a = 1.0 - smoothstep(0.0, 0.7, t)
		return
	var other := _body(1 - slot)
	var mine := _body(slot)
	if other == null or mine == null:
		return
	# Through their own eyes: the other's face and both hands, then down to the board.
	var eye := mine.carry * FocusHead.seat(slot)
	var face := other.carry * FocusHead.seat(1 - slot)
	var look := Transform3D(Basis.IDENTITY, eye).looking_at(face.lerp(BodyView.GRIP, 0.4))
	var down := smoothstep(SIT, Rules.OPENING - 0.1, t)
	cam.global_transform = look.interpolate_with(table, down)
	cam.fov = lerpf(62.0, Ui.table_fov(get_viewport().get_visible_rect().size), down)


func _shoot_closing(cam: Camera3D, slot: int, table: Transform3D, t: float) -> void:
	var lost := loser()
	var body := _body(lost)
	if body == null:
		return
	# Down to the heart and close in on it, and up again once it is still.
	var near := smoothstep(0.1, SEES, t) * (1.0 - smoothstep(LOOK, FALL - 0.2, t))
	if t > LANDS and not _fell:
		_fell = true
		if Fx.live != null:
			Fx.live.call("_flat", "thud", 4.0)
	var said := smoothstep(SAYS, SAYS + 0.6, t)
	_words.text = "You died" if slot == lost else "You win"
	_words.add_theme_color_override("font_color", Ui.BAD if slot == lost else Ui.GOOD)
	_words.modulate.a = said
	var heart := Transform3D(Basis.IDENTITY, FocusHead.seat(slot)).looking_at(body.own_heart)
	# The view of the loser stays in the head, and falls with it. The winner looks at who dies.
	var after := (body.get_parent().get_node("View") as Node3D).global_transform.orthonormalized() if slot == lost else table.looking_at(body.carry * Vector3(0.0, 120.0, FocusHead.seat(lost).z) * Vector3(1.0, 0.7, 1.0))
	var from := table if t < LOOK else after
	cam.global_transform = from.interpolate_with(heart, near)
	cam.fov = lerpf(Rules.CAM_FOV if t < LOOK else 60.0 if slot == lost else 46.0, 9.0, near)
	if slot == lost:
		# All goes black for who dies, before the table is there.
		_dark.modulate.a = smoothstep(FALL + 0.1, LANDS, t)


static func _body(slot: int) -> BodyView:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			var body := head.get_node("Body") as BodyView
			body.pose()
			return body
	return null
