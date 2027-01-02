class_name VisorView
extends Node3D

# The glasses of a player. What is not really on the table, names, orders and the panels, shows only through them. They lie by the seat
# until the match is on, and then the left hand puts them on. The player can look and give orders all the while.

# Seconds into the match: the hand has them, they are held up before the eyes, they are on, and the hand is back.
const TAKEN := 0.6
const UP := 1.5
const WORN := 2.4
# So near before the eyes nobody sees them any more, as nobody sees their own nose: they fade from here to there.
const BLURS := 2.0
const GONE := 2.2
const DONE := 3.1
# Where they lie, seen from the middle of the table with the player at +Z.
const LIES := Vector3(-34.0, 10.0, 160.0)
# The middle of the eyes in the head, and how far before the eyes the lens is while it is held up and once it is on.
const EYES := Vector3(0.0, 5.0, -11.0)
const HELD := Vector3(0.0, -3.0, -50.0)
const SITS := Vector3(0.0, 0.0, -15.0)
const CLEAR := 0.13
# The glass inside the frame, from one end to the other, in so many strips.
const WIDE := 22.0
const STRIPS := 44

# A machine without a picture has them on at once. Tests that look at this turn it off.
static var brisk := DisplayServer.get_name() == "headless"
var _shows := 1.0
var _items: Array[CanvasItem] = []
# One for each layer: what it covers is what shows of the items under it.
var _masks: Array[RID] = []
# The glass on the screen, its upper edge and then its lower one, both from the left to the right.
var _through := PackedVector2Array()


func _ready() -> void:
	# After the camera and the head, which both have a say in where this is.
	process_priority = 50
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.35, 0.8, 1.0, CLEAR)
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


# How far they have faded from the view of who puts them on.
static func faded() -> float:
	return smoothstep(BLURS, GONE, since())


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
	_fade(1.0 - faded() if own and not me.away and t < WORN else 1.0)
	if own:
		_reveal(cam, t)


func _fade(shows: float) -> void:
	if shows == _shows:
		return
	_shows = shows
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			continue
		if mesh.name == "lens":
			mat.albedo_color.a = CLEAR * shows
			continue
		mat.albedo_color.a = shows
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if shows < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED


# A point on the edge of the glass, seen from behind: the same curves as in visor.sculta, less what the frame and the pads on the nose cover.
static func rim(x: float, upper: bool) -> Vector3:
	var out := pow(absf(x) / 24.5, 5.0)
	var high := 8.2 - 5.0 * out * absf(x) / 24.5 - 1.7
	var low := -8.4 + 7.6 * pow(maxf(0.0, 1.0 - x * x / 56.25), 1.5) + 11.5 * out + 0.7
	if absf(x) < 7.5:
		low = maxf(low, -1.5)
	return Vector3(x, high if upper else minf(low, high), 6.5 * x * x / 552.25)


# Shows the names and panels only through the glass, until it is before the eyes.
func _reveal(cam: Camera3D, t: float) -> void:
	if t < 0.0 or t >= WORN:
		for item in _items:
			if is_instance_valid(item):
				RenderingServer.canvas_item_set_parent(item.get_canvas_item(), item.get_canvas())
		for mask in _masks:
			RenderingServer.free_rid(mask)
		_items.clear()
		_masks.clear()
		return
	if _masks.is_empty():
		for layer: String in ["MarkLayer", "Hud"]:
			var on := get_tree().current_scene.get_node(layer) as CanvasLayer
			var mask := RenderingServer.canvas_item_create()
			RenderingServer.canvas_item_set_parent(mask, on.get_canvas())
			RenderingServer.canvas_item_set_canvas_group_mode(mask, RenderingServer.CANVAS_GROUP_MODE_CLIP_ONLY)
			_masks.append(mask)
			for item: CanvasItem in on.get_children():
				_items.append(item)
				RenderingServer.canvas_item_set_parent(item.get_canvas_item(), mask)
	_through.clear()
	# With the frame and the nose out of sight, nothing is left that the glass would end at.
	var open := smoothstep(0.5, 1.0, faded()) * 40.0
	for upper: bool in [true, false]:
		for i in STRIPS + 1:
			var at := rim((float(i) / STRIPS * 2.0 - 1.0) * WIDE, upper)
			at.y += open if upper else -open
			var spot := global_transform * at
			_through.append(Vector2.ZERO if cam.is_position_behind(spot) else cam.unproject_position(spot))
	var corners := PackedInt32Array()
	for i in STRIPS:
		corners.append_array([i, i + 1, i + STRIPS + 1, i + 1, i + STRIPS + 2, i + STRIPS + 1])
	for mask in _masks:
		RenderingServer.canvas_item_clear(mask)
		RenderingServer.canvas_item_add_triangle_array(mask, corners, _through, PackedColorArray([Color.WHITE]))


func _exit_tree() -> void:
	for mask in _masks:
		RenderingServer.free_rid(mask)
	_masks.clear()
