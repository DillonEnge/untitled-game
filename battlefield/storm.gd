class_name Storm
extends Node3D

# Shows the bolts that Air's storms throw, with their thunder, and sounds the rain. Air decides when and where: only the heart
# of a heavy storm strikes. It hurts nothing and changes nothing in the match.
# Under the glass it overwhelms. From the seats the glass keeps nearly all of it in.

const THUNDER := preload("res://assets/sound/thunder.wav")
const RAIN := preload("res://assets/sound/rain.wav")
# A bolt is up to three strokes down the same path: when each comes, and how bright.
const STROKES: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.09, 0.7), Vector2(0.21, 0.55)]
const STROKE_SEC := 0.05
# The glow left in the air after them.
const GLOW_SEC := 0.3
const OVER := 1.8
# Where a bolt leaves the cloud.
const CLOUD_Y := Air.CLOUD_LOW + 5.0
# Sound crosses the table at this many meters a second.
const SOUND := 340.0
# How much of the light and the sound comes through the glass.
const LIGHT_OUT := 0.12
# A bolt goes for a tree this near.
const TREE_PULL := 14.0
# The light a bolt throws on the ground, and how far.
const FORCE := 45.0
const REACH := 640.0

# The flash now, 0 to 1, as bright as it is where the camera stands.
var glare := 0.0
var strikes := 0

var _seen := -1
var _age := OVER
var _at := Vector3.ZERO
# The part of its full force. A bolt that stays in the cloud is dimmer and quieter.
var _force := 1.0
var _bolt := MeshInstance3D.new()
var _halo := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _white: ColorRect
var _ink := StandardMaterial3D.new()
var _haze := StandardMaterial3D.new()
# Thunder on its way: seconds left before it is heard, and its pitch.
var _coming: Array[Vector2] = []
var _thunder := AudioStreamPlayer.new()
var _hiss := AudioStreamPlayer.new()
# The rain on foot, and through the glass.
var _rains: Array[AudioStream] = []
var _wet := 0.0
@onready var _fill := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	for mat: StandardMaterial3D in [_ink, _haze]:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_fog = true
	_bolt.material_override = _ink
	_halo.material_override = _haze
	for part: MeshInstance3D in [_bolt, _halo]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		add_child(part)
	_light.omni_range = REACH
	_light.light_color = Color(0.72, 0.8, 1.0)
	_light.light_cull_mask = 1 | MirrorView.HIDDEN
	_light.light_specular = 0.1
	# It is always on, mostly at no strength. Each thing it reaches is drawn by another shader than one without it, and the first
	# flash would have to wait for them all. So its reach is the whole table from anywhere.
	_light.light_energy = 0.0
	_light.position.y = 40.0
	add_child(_light)
	# Under the HUD, so its text stays readable through a flash.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_white = ColorRect.new()
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_white)
	_thunder.stream = THUNDER
	_thunder.max_polyphony = 3
	add_child(_thunder)
	var loop := RAIN.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_hiss.stream = loop
	_rains = [loop, Fx.endless(Fx.behind_glass(RAIN))]
	add_child(_hiss)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var inside := Rules.under_glass(cam.global_position)
	for air: Air in Simulated.find_all(Air):
		_watch(air)
		_sound_rain(air, cam.global_position, inside, delta)
	_age += delta
	var near := clampf(1.2 - cam.global_position.distance_to(_at) / 350.0, 0.35, 1.0) * _force
	var soft := not bool(get_node("/root/Prefs").get("flashes"))
	var glow := 0.4 * exp(-_age / GLOW_SEC) if _age < OVER else 0.0
	var stroke := 0.0
	if _age < OVER and not soft:
		for one in STROKES:
			if _age >= one.x:
				stroke = maxf(stroke, one.y * exp(-(_age - one.x) / STROKE_SEC))
	glare = minf(1.0, glow + stroke) * (near if inside else LIGHT_OUT * _force)
	if soft:
		glare = minf(glare, LIGHT_OUT)
	# The whole screen whitens once and fades. Only the light in the world flickers.
	var blind := exp(-_age / 0.16) if _age < OVER else 0.0
	var close := clampf(1.15 - cam.global_position.distance_to(_at) / 140.0, 0.0, 1.0) * _force
	_white.color = Color(0.93, 0.95, 1.0, blind * close * close * 0.8 if inside and not soft else 0.0)
	# SkyView sets the fill light each frame, just before this adds to it.
	_fill.ambient_light_energy += glare * 1.2
	_light.light_energy = glare * FORCE
	# By name: AirView reads the settings, which a test cannot compile against.
	get_node("../AirView").call("flash", _at, glare * (2.0 if inside else 3.0))
	var shown := (glow + stroke) * (1.0 if inside else 0.75)
	if soft:
		shown = minf(shown, 0.3)
	_bolt.visible = _age < 0.45
	_halo.visible = _bolt.visible
	# On foot it stands out through the rain. From above, the cloud covers it and only glows.
	_ink.render_priority = 2 if inside else 0
	_haze.render_priority = _ink.render_priority
	_ink.albedo_color = Color(0.95, 0.96, 1.0, minf(1.0, shown))
	_haze.albedo_color = Color(0.5, 0.6, 1.0, minf(1.0, shown) * 0.22)

	# The volume follows the camera, so stepping out cuts a roll short.
	_thunder.volume_db = loudness(cam.global_position)
	for i in range(_coming.size() - 1, -1, -1):
		_coming[i].x -= delta
		if _coming[i].x <= 0.0:
			_thunder.pitch_scale = _coming[i].y
			_coming.remove_at(i)
			_thunder.stream = THUNDER if inside else Fx.behind_glass(THUNDER)
			_thunder.play()
			if inside and Fx.live != null:
				Fx.live.shake = maxf(Fx.live.shake, near)


# In decibels. Inside, a far bolt still keeps half its force.
func loudness(at: Vector3) -> float:
	var part := clampf(1.2 - at.distance_to(_at) / 500.0, 0.5, 1.0) if Rules.under_glass(at) else db_to_linear(Fx.GLASS_DB)
	return linear_to_db(maxf(part * _force * float(get_node("/root/Prefs").get("sound")), 0.00001))


# Loud under a downpour, faint near one, and a whisper from the seats.
func _sound_rain(air: Air, at: Vector3, inside: bool, delta: float) -> void:
	var here := 0.0
	if air.pour.is_empty():
		here = 0.0
	elif inside:
		here = 0.75 * air.downpour(at)
		for turn in 4:
			here += 0.1 * air.downpour(at + Vector3(35.0, 0.0, 0.0).rotated(Vector3.UP, turn * PI * 0.5))
	else:
		for strength in air.pour:
			here += strength
		here = minf(1.0, here / 40.0) * db_to_linear(Fx.GLASS_DB)
	_wet = lerpf(_wet, here, minf(1.0, delta * 3.0))
	var loud := _wet * float(get_node("/root/Prefs").get("sound"))
	if loud < 0.001:
		_hiss.stop()
		return
	var stream := _rains[0 if inside else 1]
	if _hiss.stream != stream:
		_hiss.stream = stream
	if not _hiss.playing:
		_hiss.play()
	_hiss.volume_db = linear_to_db(loud) - 4.0
	# A downpour sounds deeper than a drizzle.
	_hiss.pitch_scale = 1.15 - 0.3 * minf(1.0, _wet)


func _watch(air: Air) -> void:
	# A match that corrects itself can take the last bolt back and throw it again. That must not show twice. A new match starts over.
	if _seen < 0 or air.bolts < _seen - 2:
		_seen = air.bolts
	if air.bolts <= _seen:
		return
	_seen = air.bolts
	strike(air.bolt_at(), air.bolt_down)


func strike(at: Vector3, down := true) -> void:
	strikes += 1
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(at)
	_at = at
	_age = 0.0
	_force = 1.0 if down else 0.55
	var from := at + Vector3(dice.randf_range(-7.0, 7.0), CLOUD_Y, dice.randf_range(-7.0, 7.0))
	var to := WarView.on_ground(at)
	if down:
		var nearest := TREE_PULL
		for tree: BoardTree in Simulated.find_all(BoardTree):
			if tree.position.distance_to(at) < nearest:
				nearest = tree.position.distance_to(at)
				to = tree.position + Vector3(0.0, Rules.TREE_HALF.y * 2.0, 0.0)
	else:
		# It crawls along under the cloud.
		from.y = Air.CLOUD_LOW + 1.0
		to = from + Vector3(dice.randf_range(28.0, 55.0), dice.randf_range(-1.5, 2.0), 0.0).rotated(Vector3.UP, dice.randf() * TAU)
	var paths: Array[PackedVector3Array] = [_crooked(from, to, 6, dice)]
	for i in dice.randi_range(3, 6):
		var trunk := paths[0]
		var root := trunk[dice.randi_range(4, trunk.size() * 3 / 4)]
		var out := Vector3(dice.randf_range(5.0, 12.0), 0.0, 0.0).rotated(Vector3.UP, dice.randf() * TAU)
		out.y = -dice.randf_range(0.2, 0.7) * root.y if down else dice.randf_range(-3.0, 1.0)
		paths.append(_crooked(root, root + out, 4, dice))
	_light.position = (from + to) * 0.5 if down else from + Vector3.DOWN * 4.0
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(at) if cam != null else 100.0
	# Never thinner than a pixel or so, from anywhere.
	var wide := maxf(0.1, far * 0.0011)
	_bolt.mesh = _draw(paths, wide)
	_halo.mesh = _draw(paths, wide * 6.0)
	# Close by it cracks at once. From far off it comes late and rolls low.
	_coming.append(Vector2(far / SOUND, clampf(1.15 - far / 600.0, 0.6, 1.15) * dice.randf_range(0.92, 1.08) * (1.0 if down else 0.8)))


# A line broken in half again and again, each time bent a little less.
func _crooked(from: Vector3, to: Vector3, times: int, dice: RandomNumberGenerator) -> PackedVector3Array:
	var line: PackedVector3Array = [from, to]
	var bend := from.distance_to(to) * 0.16
	for i in times:
		var next: PackedVector3Array = [line[0]]
		for k in range(1, line.size()):
			next.append((line[k - 1] + line[k]) * 0.5 + Vector3(dice.randf_range(-bend, bend), dice.randf_range(-bend, bend) * 0.4, dice.randf_range(-bend, bend)))
			next.append(line[k])
		line = next
		bend *= 0.52
	return line


# Three sided sticks along each path. Branches are thinner, and every path thins toward its end.
func _draw(paths: Array[PackedVector3Array], wide: float) -> Mesh:
	var points := PackedVector3Array()
	for p in paths.size():
		var line := paths[p]
		var thick := wide * (1.0 if p == 0 else 0.5)
		for k in range(1, line.size()):
			var a := line[k - 1]
			var b := line[k]
			var way := (b - a).normalized()
			var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			var ra := thick * (1.0 - 0.6 * float(k - 1) / line.size())
			var rb := thick * (1.0 - 0.6 * float(k) / line.size())
			for turn in 3:
				var u := side.rotated(way, turn * TAU / 3.0)
				var v := side.rotated(way, (turn + 1) * TAU / 3.0)
				points.append_array([a + u * ra, b + u * rb, b + v * rb, a + u * ra, b + v * rb, a + v * ra])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
