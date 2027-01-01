class_name SkyView
extends Node3D

# Draws the heat lamp and the moon on their rail, the day and night it makes under the glass, and the ponds. All of it follows Air.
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
const MOON_FORCE := 0.7
const DAY_SHADE := 0.55
const NIGHT_SHADE := 1.2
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

# A second, dim and cool lamp, always across from the first.
var _moon: MeshInstance3D
var _pale := StandardMaterial3D.new()
var _lamp: MeshInstance3D
var _hood: MeshInstance3D
var _glow := StandardMaterial3D.new()
var _ponds: Array[MeshInstance3D] = []
var _beds: Array[ShaderMaterial] = []
var _outside := DirectionalLight3D.new()
# The lamp seen from the table: a light at the lamp itself, so its light and shadows spread out from there.
# One shadow picture of the whole table is too coarse on foot. There _light stands in, turned the way the lamp lies from the camera.
var _spot := SpotLight3D.new()
var _water := ShaderMaterial.new()
var _corners := MeshInstance3D.new()
var _halo := ShaderMaterial.new()
var _ray := ShaderMaterial.new()
var _glare := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
@onready var _light := get_node("../DirectionalLight3D") as DirectionalLight3D
@onready var _fill := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	var hall := ShaderMaterial.new()
	hall.shader = preload("res://battlefield/mirrored_hall.gdshader")
	var around := Sky.new()
	around.sky_material = hall
	_fill.sky = around
	_fill.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_light.light_cull_mask = 1 | MirrorView.HIDDEN
	# The ground takes no gloss from them. Flat plates facing a low lamp would turn white with more.
	for light: Light3D in [_light, _outside, _spot]:
		light.light_specular = 0.35
	_outside.light_cull_mask = HALL_LAYER | MirrorView.HIDDEN_HALL
	add_child(_outside)
	_spot.light_cull_mask = 1 | MirrorView.HIDDEN
	_spot.spot_range = 1600.0
	_spot.spot_angle_attenuation = 8.0
	_spot.shadow_bias = 0.05
	_spot.shadow_normal_bias = 0.5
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
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://battlefield/corners.gdshader")
	# First of all that is see-through.
	shade.render_priority = -100
	_corners.mesh = QuadMesh.new()
	_corners.material_override = shade
	_corners.layers = MirrorView.HIDDEN
	_corners.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_corners.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_corners)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.3, 0.31, 0.34)
	_part("res://assets/sculta/rail.glb", steel)
	_hood = _part("res://assets/sculta/lamp_hood.glb", steel)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp = _part("res://assets/sculta/lamp.glb", _glow)
	_pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_moon = _part("res://assets/sculta/moon.glb", _pale)
	_moon.add_child(_moon_hood(steel))
	_water.shader = preload("res://battlefield/water.gdshader")
	for spot in Air.pond_spots():
		for side: float in [1.0, -1.0]:
			# Each stands at its own height.
			var bed := ShaderMaterial.new()
			bed.shader = preload("res://battlefield/pond_bed.gdshader")
			_beds.append(bed)
			var bowl := _pool(spot, side, bed, true)
			bowl.position = Vector3(spot.x * side, 0.0, spot.z)
			var pond := _pool(spot, side, _water, false)
			pond.position = bowl.position
			_ponds.append(pond)


# The moon's own arm to the rail.
func _moon_hood(steel: Material) -> MeshInstance3D:
	var arm := _part("res://assets/sculta/moon_arm.glb", steel)
	remove_child(arm)
	return arm


# Where the light over the table comes from, and how strong it is in w: 1 for the lamp at full light.
static func shine(air: Air) -> Vector4:
	var at := air.shine()
	return Vector4(at.x, at.y, at.z, smoothstep(-BULB, FULL * 0.5, at.y) if air.lamp().y > 0.0 else 0.22 * smoothstep(0.0, FULL * 0.5, at.y))


static func shade(air: Air) -> Color:
	return LOW_LIGHT.lerp(DAY_LIGHT, smoothstep(0.0, FULL, air.lamp().y)) if air.lamp().y > 0.0 else MOON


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
		_glow.albedo_color = LOW_LIGHT.lerp(DAY_LIGHT, day) * smoothstep(-BULB, BULB, at.y) * 2.0
		_moon.position = -at
		_moon.visible = at.y < BULB
		_moon.rotation.z = _lamp.rotation.z + PI
		_pale.albedo_color = MOON.lerp(Color.WHITE, 0.45) * smoothstep(-BULB, BULB, -at.y) * 1.25
		var eye := get_viewport().get_camera_3d().global_position
		var on_foot := eye.y < Rules.GLASS_H
		var force := LAMP_FORCE * smoothstep(0.0, FULL * 0.4, at.y)
		var color := LOW_LIGHT.lerp(DAY_LIGHT, day)
		# The lamp and the moon are both out at the horizon, where they change places.
		if at.y > 0.0:
			var toward := Vector3(eye.x, 0.0, eye.z) if on_foot else Vector3.ZERO
			_light.light_energy = force * 0.7
			_light.light_color = color
			# Straight overhead has no sideways part, so the river's way is the up direction.
			_light.look_at_from_position(at, toward, Vector3.BACK)
			_spot.look_at_from_position(at, Vector3.ZERO, Vector3.BACK)
			_spot.spot_angle = minf(80.0, _reach(at) + 8.0)
			_spot.light_color = color
			# A light at a place fades with distance. This makes up for it in the middle of the table, and the whole table is seen darker than the ground underfoot.
			_spot.light_energy = force * Air.LAMP_R * 1.35
		else:
			_light.light_energy = MOON_FORCE * smoothstep(0.0, FULL, -at.y)
			_light.light_color = MOON
			_light.look_at_from_position(-at, Vector3.ZERO, Vector3.BACK)
		_spot.visible = at.y > 0.0 and not on_foot
		_light.visible = not _spot.visible
		var prefs := get_node("/root/Prefs")
		var shadows := int(prefs.call("now", "shadows"))
		for light: Light3D in [_spot, _light]:
			light.shadow_enabled = shadows > 0
			# Light from low down, or through cloud, has softer edges.
			light.shadow_blur = lerpf(2.2, 1.0, day) + 1.2 * _overcast(air) if shadows == 2 else 0.6
		_fill.glow_enabled = prefs.call("now", "bloom")
		_corners.visible = prefs.call("now", "ao")
		_fill.adjustment_brightness = prefs.get("bright")
		_water.set_shader_parameter("day", day)
		_light.directional_shadow_max_distance = SHADOW_NEAR if on_foot else SHADOW_FAR
		_outside.light_energy = _light.light_energy * HALL_PART
		_outside.light_color = _light.light_color
		_outside.global_transform = _light.global_transform
		# One glare and one beam serve both, since only one of them is up.
		var night := at.y < 0.0
		var burn := 0.3 * smoothstep(0.0, BULB * 3.0, -at.y) if night else smoothstep(-BULB, BULB * 2.0, at.y)
		if night:
			color = MOON
		var bulb := _moon if night else _lamp
		_glare.position = bulb.position
		_glare.visible = bulb.visible
		_halo.set_shader_parameter("tint", color)
		_halo.set_shader_parameter("force", burn)
		_beam.transform = bulb.transform.translated_local(Vector3.DOWN * (BEAM * 0.5 + 6.0))
		_beam.visible = bulb.visible
		_ray.set_shader_parameter("tint", color)
		_ray.set_shader_parameter("force", burn)
		var glow := smoothstep(-FULL * 0.5, FULL * 0.5, at.y)
		_fill.ambient_light_color = NIGHT_FILL.lerp(LOW_FILL, minf(1.0, glow * 2.0)).lerp(DAY_FILL, maxf(0.0, glow * 2.0 - 1.0))
		_fill.ambient_light_energy = lerpf(NIGHT_SHADE, DAY_SHADE, glow)
		# WarView sets the haze's color by day.
		_fill.fog_light_energy = lerpf(0.25, 1.0, glow)
		for i in _ponds.size():
			var pond := _ponds[i]
			# As the water falls it draws back down the bowl. A little wider than its line on the bank, so no gap shows.
			var filled := air.brim(i)
			pond.scale = Vector3(filled * 1.02, 1.0, filled * 1.02)
			pond.position.y = -Air.POND_DEEP * (1.0 - filled * filled)
			_beds[i].set_shader_parameter("filled", filled)


# The water of a pond, or the bowl it lies in, out to its uneven edge.
func _pool(spot: Vector3, side: float, paint: Material, bowl: bool) -> MeshInstance3D:
	const ROUND := 64
	const RINGS := 8
	var net := SurfaceTool.new()
	net.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		var out := float(ring) / RINGS
		for i in ROUND:
			var turn := TAU * i / ROUND
			var way := Vector2(cos(turn), sin(turn)) * out
			net.set_uv(Vector2(out, 0.0) if bowl else way)
			way *= spot.y * Air.shore(turn, spot)
			net.add_vertex(Vector3(way.x * side, -Air.POND_DEEP * (1.0 - out * out) if bowl else 0.0, way.y))
	for ring in RINGS:
		for i in ROUND:
			var a := ring * ROUND + i
			var b := ring * ROUND + (i + 1) % ROUND
			# The other half is a mirror picture, so it winds the other way.
			for corner: int in ([a, b, a + ROUND, b, b + ROUND, a + ROUND] if side < 0.0 else [a, a + ROUND, b, b, a + ROUND, b + ROUND]):
				net.add_index(corner)
	net.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = net.commit()
	made.material_override = paint
	made.layers = MirrorView.HIDDEN
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


# How much of the table lies under thick cloud, 0 to 1.
func _overcast(air: Air) -> float:
	var under := 0.0
	for cloud in air.cloud:
		under += minf(1.0, cloud)
	return under / air.cloud.size()
