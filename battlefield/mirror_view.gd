class_name MirrorView
extends SubViewport

# What the ponds, the oil and the puddles mirror: the scene once more, seen by a camera as far under the ground as the real one is over it.
# It is half as wide and high as the screen, has no shadows, and is not drawn at all with reflections off.

# Things on these layers are left out of it: what lies in the ground would stand in the way, and rain and glass would not show.
# The lights shine on both, the first as on the table and the second as in the hall.
const HIDDEN := 8
const HIDDEN_HALL := 16
const PART := 0.5

var _cam := Camera3D.new()
var _air := Environment.new()
@onready var _real := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	# After the camera has moved.
	process_priority = 110
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cam.cull_mask = 0xFFFFF & ~(HIDDEN | HIDDEN_HALL)
	_cam.environment = _air
	add_child(_cam)
	_cam.current = true
	_air.background_mode = Environment.BG_COLOR
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR


func _process(_delta: float) -> void:
	var on := bool(get_node("/root/Prefs").call("now", "mirror"))
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for mat in _surfaces():
		mat.set_shader_parameter("mirror_on", on)
		if not mat.has_meta("mirror"):
			mat.set_meta("mirror", true)
			mat.set_shader_parameter("mirror", get_texture())
	if not on:
		return
	var eye := get_tree().root.get_camera_3d()
	size = Vector2i((Vector2(get_tree().root.size) * PART * get_tree().root.scaling_3d_scale).max(Vector2(64, 64)))
	_cam.fov = eye.fov
	_cam.near = eye.near
	_cam.far = eye.far
	_cam.global_transform = flipped(eye.global_transform)
	_air.background_color = _real.background_color
	_air.ambient_light_color = _real.ambient_light_color
	_air.ambient_light_energy = _real.ambient_light_energy
	_air.fog_enabled = _real.fog_enabled
	_air.fog_light_color = _real.fog_light_color
	_air.fog_light_energy = _real.fog_light_energy
	_air.fog_density = _real.fog_density


# The same view from under the ground. A camera cannot be inside out, so left and right change places and the shaders swap them back.
static func flipped(at: Transform3D) -> Transform3D:
	var up_down := Basis.from_scale(Vector3(1.0, -1.0, 1.0))
	return Transform3D(up_down * at.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), up_down * at.origin)


func _surfaces() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = [get_node("../SkyView").get("_water"), get_node("../WarView").get("_mud")]
	for river: OilRiver in Simulated.find_all(OilRiver):
		for view in river.find_children("*", "MeshInstance3D", true, false):
			if view.get("_oil") != null:
				out.append(view.get("_oil"))
	return out
