class_name AirView
extends MeshInstance3D

# Draws Air's clouds, fog and rain. Nothing here can turn them off during a match, because they hide units.

# Finer than the grid, so its square cells do not show.
const FINE := 4
# Drops over the whole table, and the drops and splashes in the squares around a camera on foot, with their widths.
const DROPS := 32000
const DROPS_NEAR := 14000
const NEAR := 26.0
const SPLASHES := 900
const SPLASH_NEAR := 22.0

# How many steps each pixel takes through the air, for each detail in the menu.
# They are uneven, and the eye evens them out over neighboring pixels. So a picture higher than this needs fewer, down to FEWEST of them.
const STEPS: Array[int] = [56, 32, 18]
const SHARP := 1080.0
const FEWEST := 0.6
# And how much of the rain is drawn.
const SHARE: Array[float] = [1.0, 0.6, 0.3]

# The small map's picture of the same air, one pixel a cell.
static var cover: ImageTexture

var _old: ImageTexture
var _new: ImageTexture
# What is in _new. Reading it back from the graphics card would stall it.
var _last: Image
var _mat: ShaderMaterial
# The same air, only where it is seen through the case of a heart. It is drawn before the glass.
var _far: ShaderMaterial
var _rains: Array[MultiMeshInstance3D] = []
var _pours := false
var _busy: ImageTexture
var _misty := false
var _wet: Array[ShaderMaterial] = []
var _close: Array[MultiMeshInstance3D] = []
var _label: Label
# The heat of the last grid drawn. It is never twice the same.
var _seen: PackedFloat32Array = []
var _blend := 1.0


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(Rules.TABLE_HX * 2.0, Rules.GLASS_H, Rules.TABLE_HZ * 2.0)
	mesh = box
	position.y = Rules.GLASS_H * 0.5
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 62)
	layer.add_child(_label)
	layer.visible = false


func _process(delta: float) -> void:
	(_label.get_parent() as CanvasLayer).visible = Prefs.fps
	_label.text = "%d frames a second, slowest %d ms" % [Prefs.rate, Prefs.worst]
	if _mat == null:
		_setup()
	for air: Air in Simulated.find_all(Air):
		if air.warm.is_empty():
			return
		# The grid changes on its own beat. Draw from the last one toward the next. Air.wait cannot tell when: it is smoothed
		# between ticks, so it falls over two frames.
		if air.warm != _seen:
			_seen = air.warm.duplicate()
			var image := _paint(air)
			_old.update(_last)
			_new.update(image)
			_last = image
			_busy.update(_mark(air))
			# A step can come a little before or after its time. What is left over is carried on, or the clouds would jump there.
			_blend = clampf(_blend - 1.0, -0.1, 0.1)
			var foggy := false
			var misty := false
			_pours = false
			for i in air.fog.size():
				_pours = _pours or air.pour[i] > 0.02
				foggy = foggy or air.fog[i] > 0.03 or air.pour[i] > 0.03
				# Less than this rounds to nothing in the picture.
				misty = misty or air.fog[i] > 0.003
			_tell("low", 0.0 if foggy else Air.CLOUD_LOW)
			# The last grid can still hold the end of the fog.
			_tell("misty", misty or _misty)
			_misty = misty
		_blend = minf(1.2, _blend + delta / Air.STEP)
		_tell("blend", _blend)
		_tell("thin", smoothstep(0.0, 0.8, Ceremony.closing()))
		var high := get_tree().root.size.y * get_tree().root.scaling_3d_scale
		_tell("steps", int(STEPS[int(Prefs.now("clouds"))] * clampf(SHARP / high, FEWEST, 1.0)))
		_tell("lamp", air.shine())
		var day := smoothstep(0.0, SkyView.FULL, air.lamp().y)
		_tell("day", day)
		var swirls := Vector4(air.swirl(0), air.swirl(1), air.swirl(2), air.swirl(3))
		_tell("swirls", swirls)
		var roofs := PackedVector2Array()
		for building: Building in Simulated.find_all(Building):
			roofs.append(Vector2(building.position.x, building.position.z))
		while roofs.size() < 8:
			roofs.append(Vector2(9999.0, 9999.0))
		for wet in _wet:
			wet.set_shader_parameter("day", day)
			wet.set_shader_parameter("roofs", roofs)
			wet.set_shader_parameter("swirls", swirls)
		for close in _close:
			close.visible = get_viewport().get_camera_3d().global_position.y < Rules.GLASS_H
		for rain in _rains:
			rain.multimesh.visible_instance_count = int(rain.multimesh.instance_count * SHARE[int(Prefs.now("clouds"))]) if _pours else 0
		var cases := Vector4(Rules.BASE_X, 0.0, -Rules.BASE_X, 0.0)
		for heart: Heart in Simulated.find_all(Heart):
			cases[1 + heart.slot * 2] = float(heart.glass_hp > 0)
		_tell("cases", cases)


func _setup() -> void:
	var blank := Image.create(Air.COLS * FINE, Air.ROWS * FINE, false, Image.FORMAT_RGBA8)
	_last = blank
	_old = ImageTexture.create_from_image(blank)
	_new = ImageTexture.create_from_image(blank)
	_busy = ImageTexture.create_from_image(Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8))
	# assets/cloud_noise.py bakes it: 64 slices, 8 in a row.
	var sheet := (load("res://assets/cloud_noise.png") as Texture2D).get_image()
	sheet.convert(Image.FORMAT_RGB8)
	var slices: Array[Image] = []
	for i in 64:
		slices.append(sheet.get_region(Rect2i(i % 8 * 64, i / 8 * 64, 64, 64)))
	var puff := ImageTexture3D.new()
	puff.create(Image.FORMAT_RGB8, 64, 64, 64, false, slices)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://battlefield/air.gdshader")
	_tell("air_old", _old)
	_tell("air_new", _new)
	_tell("puff", puff)
	_tell("busy", _busy)
	_tell("gust_a", _gusts(0))
	_tell("gust_b", _gusts(2))
	# Over smoke and glass, and under the rings that show orders.
	_mat.render_priority = 1
	material_override = _mat
	_far = _mat.duplicate()
	_far.set_shader_parameter("behind", true)
	_far.render_priority = -2
	for slot in 2:
		var case := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Rules.HEART_HALF * 2.0
		case.mesh = box
		case.material_override = _far
		case.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		case.layers = layers
		add_child(case)
		case.position = Vector3(Rules.BASE_X * (1.0 - slot * 2.0), Rules.HEART_HALF.y - position.y, 0.0)
	var drop := _drop_mesh()
	_rains.append(_shower(drop, DROPS, "res://battlefield/rain.gdshader", 0.0))
	_close.append(_shower(drop, DROPS_NEAR, "res://battlefield/rain.gdshader", NEAR))
	_rains.append(_close[0])
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE
	_close.append(_shower(ring, SPLASHES, "res://battlefield/splash.gdshader", SPLASH_NEAR))
	(get_node("../WarView") as WarView)._mud.set_shader_parameter("air_new", _new)
	(get_node("../SkyView") as SkyView)._water.set_shader_parameter("air_new", _new)


# The wind of one swirl in red and green, and of the next in blue and alpha.
func _gusts(first: int) -> ImageTexture:
	var image := Image.create(Air.COLS * 2, Air.ROWS * 2, false, Image.FORMAT_RGBAH)
	for row in Air.ROWS * 2:
		for col in Air.COLS * 2:
			var at := Vector3((col + 0.5) / (Air.COLS * 2) * 2.0 - 1.0, 0.0, (row + 0.5) / (Air.ROWS * 2) * 2.0 - 1.0) * Vector3(Rules.TABLE_HX, 0.0, Rules.TABLE_HZ)
			var a := Air.gust(at, 1.0 if first == 0 else 0.0, 0.0, 1.0 if first == 2 else 0.0, 0.0)
			var b := Air.gust(at, 0.0, 1.0 if first == 0 else 0.0, 0.0, 1.0 if first == 2 else 0.0)
			image.set_pixel(col, row, Color(a.x, a.y, b.x, b.y))
	return ImageTexture.create_from_image(image)


# The shader puts every one of them in its place, so they all start in the middle.
func _shower(what: Mesh, count: int, shader: String, around: float) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = what
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	var wet := ShaderMaterial.new()
	wet.shader = load(shader)
	wet.set_shader_parameter("air_new", _new)
	wet.set_shader_parameter("around", around)
	wet.set_shader_parameter("hill_map", WarView.hill_map)
	_wet.append(wet)
	var rain := MultiMeshInstance3D.new()
	rain.multimesh = many
	rain.material_override = wet
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.top_level = true
	rain.layers = MirrorView.HIDDEN
	rain.custom_aabb = AABB(Vector3(-Rules.TABLE_HX, 0.0, -Rules.TABLE_HZ), Vector3(Rules.TABLE_HX * 2.0, Rules.GLASS_H, Rules.TABLE_HZ * 2.0))
	add_child(rain)
	return rain


func _tell(what: String, value: Variant) -> void:
	_mat.set_shader_parameter(what, value)
	if _far != null:
		_far.set_shader_parameter(what, value)


# Lightning lights the drops and the clouds round it.
func flash(at: Vector3, force: float) -> void:
	if _mat == null:
		return
	_tell("strike", Vector4(at.x, Air.CLOUD_LOW + 4.0, at.z, force))
	for wet in _wet:
		wet.set_shader_parameter("flash", minf(0.6, force * 0.25))


func _drop_mesh() -> Mesh:
	var scene := (load("res://assets/sculta/rain.glb") as PackedScene).instantiate()
	var found := (scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
	var drop := found.mesh
	scene.free()
	return drop


func _paint(air: Air) -> Image:
	var image := Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8)
	var small := Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8)
	for row in Air.ROWS:
		for col in Air.COLS:
			var i := row * Air.COLS + col
			# As solid as the drawn cloud. Rain is blue.
			var lost := air.cover(i)
			var hides := 0.8 * (1.0 - exp(-lost * lost / 1.6))
			var falls := air.pour[i]
			var shade := Color(0.8, 0.82, 0.86).lerp(Color(0.3, 0.5, 0.88), smoothstep(0.05, 0.7, falls))
			shade.a = maxf(hides, 0.65 * falls)
			small.set_pixel(col, row, shade)
			var color := Color(air.cloud[i] * 0.5, air.fog[i] * 0.5, falls, minf(1.0, air.wet[i] * 1.4))
			image.set_pixel(col, row, color)
	image.resize(Air.COLS * FINE, Air.ROWS * FINE, Image.INTERPOLATE_CUBIC)
	if cover == null:
		cover = ImageTexture.create_from_image(small)
	else:
		cover.update(small)
	return image


# Marks the cells rain can fall through, for the shader's "busy" grid. Elsewhere it skips the wind and the rain.
# Smoothing spreads each cell into the next one, and the wind carries rain up to 15 m, two cells more.
func _mark(air: Air) -> Image:
	var marks := Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8)
	for i in air.pour.size():
		# The shader draws rain above 0.02. Smoothing can overshoot a little.
		if air.pour[i] > 0.015:
			marks.fill_rect(Rect2i(i % Air.COLS, i / Air.COLS, 1, 1).grow(3).intersection(Rect2i(0, 0, Air.COLS, Air.ROWS)), Color.WHITE)
	return marks
