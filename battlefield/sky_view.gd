class_name SkyView
extends Node3D

# Draws the heat lamp on its rail, the day and night it makes under the glass, and the ponds. All of it follows Air.
# The hall is dim, so the lamp is the only strong light there is.

const DAY_LIGHT := Color(1.0, 0.97, 0.9)
const LOW_LIGHT := Color(1.0, 0.5, 0.2)
const MOON := Color(0.5, 0.64, 1.0)
const DAY_FILL := Color(0.72, 0.78, 0.9)
const LOW_FILL := Color(0.6, 0.5, 0.62)
const NIGHT_FILL := Color(0.42, 0.52, 0.9)
# How strong the lamp and the moonlight are, and the fill light that reaches the shade by day and by night.
# Night is dark, but units and ground must still read.
const LAMP_FORCE := 2.5
const MOON_FORCE := 0.4
const DAY_SHADE := 0.32
const NIGHT_SHADE := 0.5
# What stands in the hall is on this layer, and gets this part of the lamp and the moonlight.
const HALL_LAYER := 2
const HALL_PART := 0.2
# How far the moon's shadows reach from the table's cameras, and any shadows from a soldier's eyes.
const SHADOW_FAR := 1100.0
const SHADOW_NEAR := 170.0
# Half the width of the lamp's glare, in meters.
const GLARE := 280.0
const BEAM := 250.0
# The lamp's height over the table when it is at full light, in meters.
const FULL := 200.0
# The bulb's radius. Below the table it is off, and nothing shows where it is.
const BULB := 14.0

var _lamp: MeshInstance3D
var _hood: MeshInstance3D
var _glow := StandardMaterial3D.new()
var _ponds: Array[MeshInstance3D] = []
var _outside := DirectionalLight3D.new()
# The lamp seen from the table: a light at the lamp itself, so its light and shadows spread out from there.
# One shadow picture of the whole table is too coarse on foot. There _light stands in, turned the way the lamp lies from the camera.
var _spot := SpotLight3D.new()
var _halo := ShaderMaterial.new()
var _ray := ShaderMaterial.new()
var _glare := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
@onready var _light := get_node("../DirectionalLight3D") as DirectionalLight3D
@onready var _fill := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	_light.light_cull_mask = 1
	# Flat ground facing a low lamp would turn white.
	for light: Light3D in [_light, _outside, _spot]:
		light.light_specular = 0.08
	_outside.light_cull_mask = HALL_LAYER
	add_child(_outside)
	_spot.light_cull_mask = 1
	_spot.spot_range = 1600.0
	_spot.spot_angle_attenuation = 8.0
	_spot.shadow_bias = 0.05
	_spot.shadow_normal_bias = 0.5
	_spot.shadow_blur = 0.6
	add_child(_spot)
	var square := QuadMesh.new()
	square.size = Vector2.ONE * GLARE * 2.0
	_show(_glare, square, _halo)
	var cone := CylinderMesh.new()
	cone.top_radius = 13.0
	cone.bottom_radius = 120.0
	cone.height = BEAM
	cone.cap_top = false
	cone.cap_bottom = false
	_show(_beam, cone, _ray)
	_ray.set_shader_parameter("beam", true)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.3, 0.31, 0.34)
	_part("res://assets/sculta/rail.glb", steel)
	_hood = _part("res://assets/sculta/lamp_hood.glb", steel)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp = _part("res://assets/sculta/lamp.glb", _glow)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.17, 0.36, 0.4)
	water.roughness = 0.25
	for spot in Air.pond_spots():
		for side: float in [1.0, -1.0]:
			var pond := _part("res://assets/sculta/pond.glb", water)
			pond.position = Vector3(spot.x * side, 0.0, spot.z)
			pond.set_meta("wide", spot.y)
			_ponds.append(pond)


func _show(what: MeshInstance3D, shape: Mesh, mat: ShaderMaterial) -> void:
	mat.shader = preload("res://battlefield/glare.gdshader")
	what.mesh = shape
	what.material_override = mat
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(what)


# Half the angle that holds the whole table, seen from the lamp.
func _reach(at: Vector3) -> float:
	var most := 0.0
	for x: float in [-Rules.TABLE_HX, Rules.TABLE_HX]:
		for z: float in [-Rules.TABLE_HZ, Rules.TABLE_HZ]:
			most = maxf(most, (Vector3(x, 0.0, z) - at).angle_to(-at))
	return rad_to_deg(most)


func _part(path: String, mat: Material) -> MeshInstance3D:
	var scene := (load(path) as PackedScene).instantiate()
	var part := MeshInstance3D.new()
	part.mesh = ((scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D).mesh
	part.material_override = mat
	# The lamp must not stand in its own light.
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.free()
	add_child(part)
	return part


func _process(_delta: float) -> void:
	for air: Air in Simulated.find_all(Air):
		if air.warm.is_empty():
			return
		var at := air.lamp()
		var day := smoothstep(0.0, FULL, at.y)
		_lamp.position = at
		_lamp.visible = at.y > -BULB
		# Both models look straight down. The reflector always faces the table.
		_lamp.rotation.z = atan2(at.y, at.x) - PI * 0.5
		_hood.transform = _lamp.transform
		_hood.visible = _lamp.visible
		_glow.albedo_color = LOW_LIGHT.lerp(DAY_LIGHT, day) * smoothstep(-BULB, BULB, at.y)
		var eye := get_viewport().get_camera_3d().global_position
		var on_foot := eye.y < Rules.GLASS_H
		var force := LAMP_FORCE * smoothstep(0.0, FULL * 0.4, at.y)
		var color := LOW_LIGHT.lerp(DAY_LIGHT, day)
		# The lamp and the moon are both out at the horizon, where they change places.
		if at.y > 0.0:
			var toward := Vector3(eye.x, 0.0, eye.z) if on_foot else Vector3.ZERO
			_light.light_energy = force
			_light.light_color = color
			# Straight overhead has no sideways part, so the river's way is the up direction.
			_light.look_at_from_position(at, toward, Vector3.BACK)
			_spot.look_at_from_position(at, Vector3.ZERO, Vector3.BACK)
			_spot.spot_angle = minf(80.0, _reach(at) + 8.0)
			_spot.light_color = color
			# A light at a place fades with distance. This makes it as strong as _light in the middle of the table.
			_spot.light_energy = force * Air.LAMP_R
		else:
			_light.light_energy = MOON_FORCE * smoothstep(0.0, FULL, -at.y)
			_light.light_color = MOON
			_light.look_at_from_position(Vector3(90.0, 300.0, 160.0), Vector3.ZERO, Vector3.BACK)
		_spot.visible = at.y > 0.0 and not on_foot
		_light.visible = not _spot.visible
		var shadows := bool(get_node("/root/Prefs").get("shadows"))
		_spot.shadow_enabled = shadows
		_light.shadow_enabled = shadows
		_light.directional_shadow_max_distance = SHADOW_NEAR if on_foot else SHADOW_FAR
		_outside.light_energy = _light.light_energy * HALL_PART
		_outside.light_color = _light.light_color
		_outside.global_transform = _light.global_transform
		var burn := smoothstep(-BULB, BULB * 2.0, at.y)
		_glare.position = at
		_glare.visible = _lamp.visible
		_halo.set_shader_parameter("tint", color)
		_halo.set_shader_parameter("force", burn)
		_beam.transform = _lamp.transform.translated_local(Vector3.DOWN * (BEAM * 0.5 + 6.0))
		_beam.visible = _lamp.visible
		_ray.set_shader_parameter("tint", color)
		_ray.set_shader_parameter("force", burn)
		var glow := smoothstep(-FULL * 0.5, FULL * 0.5, at.y)
		_fill.ambient_light_color = NIGHT_FILL.lerp(LOW_FILL, minf(1.0, glow * 2.0)).lerp(DAY_FILL, maxf(0.0, glow * 2.0 - 1.0))
		_fill.ambient_light_energy = lerpf(NIGHT_SHADE, DAY_SHADE, glow)
		# WarView sets the haze's color by day.
		_fill.fog_light_energy = lerpf(0.25, 1.0, glow)
		for pond in _ponds:
			var wide := float(pond.get_meta("wide")) * air.level
			pond.scale = Vector3(wide, 1.0, wide)
