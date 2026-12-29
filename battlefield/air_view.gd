class_name AirView
extends MeshInstance3D

# Draws Air's clouds, fog and rain. Nothing here can turn them off, because they hide units.

# Finer than the grid, so its square cells do not show.
const FINE := 4
# Drops over the whole table, and the drops and splashes in the squares around a camera on foot, with their widths.
const DROPS := 7000
const DROPS_NEAR := 3500
const NEAR := 26.0
const SPLASHES := 900
const SPLASH_NEAR := 22.0

# How many steps each pixel takes through the air, for each detail in the menu.
const STEPS: Array[int] = [24, 12, 8]
# Below this many frames a second for SLOW_SEC, the detail drops by itself until the game closes.
const SLOW := 45.0
const SLOW_SEC := 4

# The small map's picture of the same air, one pixel a cell.
static var cover: ImageTexture

# How far the detail has dropped below the one chosen in the menu.
static var dropped := 0

var _old: ImageTexture
var _new: ImageTexture
var _mat: ShaderMaterial
var _busy: ImageTexture
var _misty := false
var _wet: Array[ShaderMaterial] = []
var _close: Array[MultiMeshInstance3D] = []
var _label: Label
var _seen := -1.0
var _blend := 1.0
var _time := 0.0
var _frames := 0
var _worst := 0.0
var _slow := 0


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
	if _mat == null:
		_setup()
	for air: Air in Simulated.find_all(Air):
		if air.warm.is_empty():
			return
		# The grid changes on its own beat. Draw from the last one toward the next.
		if air.wait < _seen:
			var image := _paint(air)
			_old.update(_new.get_image())
			_new.update(image)
			_busy.update(_mark(air))
			_blend = 0.0
			var foggy := false
			var misty := false
			for i in air.fog.size():
				foggy = foggy or air.fog[i] > 0.03 or air.pour[i] > 0.03
				# Less than this rounds to nothing in the picture.
				misty = misty or air.fog[i] > 0.003
			_mat.set_shader_parameter("low", 0.0 if foggy else Air.CLOUD_LOW)
			# The last grid can still hold the end of the fog.
			_mat.set_shader_parameter("misty", misty or _misty)
			_misty = misty
		_seen = air.wait
		_blend = minf(1.0, _blend + delta / Air.STEP)
		_mat.set_shader_parameter("blend", _blend)
		_mat.set_shader_parameter("steps", STEPS[detail()])
		_mat.set_shader_parameter("lamp", air.lamp() if air.lamp().y > 0.0 else Vector3(90.0, 300.0, 160.0))
		var day := smoothstep(0.0, SkyView.FULL, air.lamp().y)
		_mat.set_shader_parameter("day", day)
		var swirls := Vector4(air.swirl(0), air.swirl(1), air.swirl(2), air.swirl(3))
		_mat.set_shader_parameter("swirls", swirls)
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
	_measure(delta)


func _setup() -> void:
	var blank := Image.create(Air.COLS * FINE, Air.ROWS * FINE, false, Image.FORMAT_RGBA8)
	_old = ImageTexture.create_from_image(blank)
	_new = ImageTexture.create_from_image(blank)
	_busy = ImageTexture.create_from_image(Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.06
	var slices := noise.get_seamless_image_3d(32, 32, 32)
	for slice in slices:
		slice.convert(Image.FORMAT_R8)
	var puff := ImageTexture3D.new()
	puff.create(Image.FORMAT_R8, 32, 32, 32, false, slices)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://battlefield/air.gdshader")
	_mat.set_shader_parameter("air_old", _old)
	_mat.set_shader_parameter("air_new", _new)
	_mat.set_shader_parameter("puff", puff)
	_mat.set_shader_parameter("busy", _busy)
	# Over smoke and glass, and under the rings that show orders.
	_mat.render_priority = 1
	material_override = _mat
	var drop := _drop_mesh()
	_shower(drop, DROPS, "res://battlefield/rain.gdshader", 0.0)
	_close.append(_shower(drop, DROPS_NEAR, "res://battlefield/rain.gdshader", NEAR))
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE
	_close.append(_shower(ring, SPLASHES, "res://battlefield/splash.gdshader", SPLASH_NEAR))
	(get_node("../WarView") as WarView)._mud.set_shader_parameter("air_new", _new)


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
	_wet.append(wet)
	var rain := MultiMeshInstance3D.new()
	rain.multimesh = many
	rain.material_override = wet
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.top_level = true
	rain.custom_aabb = AABB(Vector3(-Rules.TABLE_HX, 0.0, -Rules.TABLE_HZ), Vector3(Rules.TABLE_HX * 2.0, Rules.GLASS_H, Rules.TABLE_HZ * 2.0))
	add_child(rain)
	return rain


# Lightning lights the drops and the clouds round it.
func flash(at: Vector3, force: float) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("strike", Vector4(at.x, Air.CLOUD_LOW + 4.0, at.z, force))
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
# Smoothing spreads each cell into the next one, and the wind carries rain up to 28 m, two cells more.
func _mark(air: Air) -> Image:
	var marks := Image.create(Air.COLS, Air.ROWS, false, Image.FORMAT_RGBA8)
	for i in air.pour.size():
		# The shader draws rain above 0.02. Smoothing can overshoot a little.
		if air.pour[i] > 0.015:
			marks.fill_rect(Rect2i(i % Air.COLS, i / Air.COLS, 1, 1).grow(3).intersection(Rect2i(0, 0, Air.COLS, Air.ROWS)), Color.WHITE)
	return marks


static func detail() -> int:
	return mini(Prefs.clouds + dropped, STEPS.size() - 1)


func _measure(delta: float) -> void:
	# A tab in the background stops drawing. That is not a slow machine.
	if delta > 0.5:
		return
	_time += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _time < 1.0:
		return
	var rate := _frames / _time
	_label.text = "%d frames a second, slowest %d ms" % [roundi(rate), roundi(_worst * 1000.0)]
	_slow = _slow + 1 if rate < SLOW else 0
	if _slow >= SLOW_SEC and detail() < STEPS.size() - 1:
		dropped += 1
		_slow = 0
	_time = 0.0
	_frames = 0
	_worst = 0.0
