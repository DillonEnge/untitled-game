class_name VisorView
extends Node3D

# The glasses of a player. What is not really on the table, names, orders and the panels, shows only through them. They lie by the seat
# until the match is on, and then the left hand puts them on. The player can look and give orders all the while.

# Seconds into the match: the hand has them, they are held up before the eyes, they are on, and the hand is back.
const TAKEN := 0.6
const UP := 1.5
const WORN := 2.4
const DONE := 3.1
# Where they lie, seen from the middle of the table with the player at +Z.
const LIES := Vector3(-34.0, 10.0, 160.0)
# The middle of the eyes in the head, and how far before the eyes the lens is while it is held up and once it is on.
const EYES := Vector3(0.0, 5.0, -11.0)
const HELD := Vector3(0.0, -3.0, -50.0)
const SITS := Vector3(0.0, 0.0, -15.0)
# The inside of the frame, as visor.sculta has it.
const LENS := Vector2(23.5, 9.0)

# A machine without a picture has them on at once. Tests that look at this turn it off.
static var brisk := DisplayServer.get_name() == "headless"
var _items: Array[CanvasItem] = []
var _through := Rect2()


func _ready() -> void:
	# After the camera and the head, which both have a say in where this is.
	process_priority = 50
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.35, 0.8, 1.0, 0.13)
	glass.metallic = 0.4
	glass.roughness = 0.08
	($Model.find_child("lens", true, false) as MeshInstance3D).material_override = glass


# Seconds since the match is on, or -1 before.
static func since() -> float:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if director.stage != MatchDirector.Stage.SEATS and director.stage != MatchDirector.Stage.OPENING:
			return DONE if brisk else Rules.MATCH_SEC - director.time_left
	return -1.0


# How far the left hand has come to them, and has not gone again.
static func held() -> float:
	var t := since()
	return smoothstep(0.0, TAKEN - 0.15, t) * (1.0 - smoothstep(WORN + 0.1, DONE, t))


# How far its thumb and finger have closed on them.
static func shut() -> float:
	var t := since()
	return smoothstep(TAKEN - 0.2, TAKEN, t) * (1.0 - smoothstep(WORN, WORN + 0.15, t))


# How far they have come up from the table.
static func raised() -> float:
	return smoothstep(TAKEN, UP, since())


func _process(_delta: float) -> void:
	var head := get_parent() as FocusHead
	var view := head.get_node("View") as Node3D
	var me := Ui.me()
	var t := since()
	var own := me != null and me.slot == head.slot and me.mode == Commander.Mode.TABLE
	var cam := get_viewport().get_camera_3d()
	var eyes := cam.global_transform.orthonormalized() if own and not me.away else view.global_transform * Transform3D(Basis.IDENTITY, EYES)
	var body := head.get_node("Body") as BodyView
	var lies := body.global_transform * Transform3D(Basis.IDENTITY, LIES)
	var up := eyes * Transform3D(Basis.IDENTITY, HELD)
	global_transform = lies.interpolate_with(up, raised()).interpolate_with(eyes * Transform3D(Basis.IDENTITY, SITS), smoothstep(UP, WORN, t))
	# The ends of the arms go over the ears, and then they come down on the nose.
	var above := smoothstep(0.3, 0.6, (t - UP) / (WORN - UP)) * (1.0 - smoothstep(0.65, 0.95, (t - UP) / (WORN - UP)))
	global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, -0.16 * above), Vector3(0.0, 5.0 * above, 0.0))
	# Once they are on, they are part of the head, which its own player does not see.
	visible = t < WORN or view.visible
	if held() > 0.0:
		body.pose()
	if own:
		_reveal(cam, t)


# Shows the names and panels only where the lens is, until it is before the eyes.
func _reveal(cam: Camera3D, t: float) -> void:
	if t < 0.0 or t >= WORN:
		for item in _items:
			item.draw.disconnect(_clip)
			item.queue_redraw()
		_items.clear()
		return
	if _items.is_empty():
		for layer: String in ["MarkLayer", "Hud"]:
			for item: CanvasItem in get_tree().current_scene.get_node(layer).get_children():
				_items.append(item)
				item.draw.connect(_clip.bind(item))
	# The largest upright box inside the four corners, as they are on the screen.
	var at: Array[Vector2] = []
	for corner: Vector2 in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
		var spot := global_transform * Vector3(corner.x * LENS.x, corner.y * LENS.y, 0.0)
		at.append(Vector2.ZERO if cam.is_position_behind(spot) else cam.unproject_position(spot))
	var from := Vector2(maxf(at[0].x, at[3].x), maxf(at[0].y, at[1].y))
	_through = Rect2(from, (Vector2(minf(at[1].x, at[2].x), minf(at[2].y, at[3].y)) - from).max(Vector2.ZERO))
	for item in _items:
		item.queue_redraw()


# A control sets its own bounds each time it is drawn, and this comes right after that.
func _clip(item: CanvasItem) -> void:
	RenderingServer.canvas_item_set_custom_rect(item.get_canvas_item(), true, item.get_global_transform().affine_inverse() * _through)
	RenderingServer.canvas_item_set_clip(item.get_canvas_item(), true)
