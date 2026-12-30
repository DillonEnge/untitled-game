extends MeshInstance3D

# The river's bed and the oil in it, along Rules.river_x. The ground's shader leaves the opening for it.

const OIL := preload("res://battlefield/oil.gdshader")
# How far the oil lies under the ground. The table is 1 thick.
const DEPTH := 0.8
const STEP := 2.0
# From the rim down one bank: how far out from the middle, how high, and how far each point may stray.
const BANK: Array[Vector3] = [Vector3(5.2, 0.02, 0.3), Vector3(4.25, 0.05, 0.1), Vector3(3.95, -0.3, 0.12), Vector3(3.6, -0.95, 0.1)]
const EARTH: Array[Color] = [Color(0.25, 0.19, 0.135), Color(0.3, 0.23, 0.16), Color(0.15, 0.11, 0.085), Color(0.05, 0.03, 0.05)]

var _oil := ShaderMaterial.new()


func _ready() -> void:
	_oil.shader = OIL
	_oil.set_shader_parameter("depth", DEPTH)
	var earth := StandardMaterial3D.new()
	earth.vertex_color_use_as_albedo = true
	earth.vertex_color_is_srgb = true
	earth.roughness = 1.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 1914
	var count := int(Rules.TABLE_HZ * 2.0 / STEP) + 1
	# Each side of the bed, as rows of points down its bank.
	var rows: Array[PackedVector3Array] = []
	var run := PackedFloat32Array([0.0])
	for i in count:
		var z := i * STEP - Rules.TABLE_HZ
		var x := Rules.river_x(z)
		if i > 0:
			run.append(run[i - 1] + Vector2(x - Rules.river_x(z - STEP), STEP).length())
		var row := PackedVector3Array()
		for side: float in [-1.0, 1.0]:
			for point in BANK:
				row.append(Vector3(x + side * (point.x + dice.randf_range(-point.z, point.z)), point.y, z))
		rows.append(row)
	var bed := SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	top.set_normal(Vector3.UP)
	var deep := BANK.size()
	for i in count - 1:
		for side in 2:
			for k in deep - 1:
				var a := side * deep + k
				# Clockwise from above on both sides.
				var ends := Vector2i(a, a + 1) if side == 0 else Vector2i(a + 1, a)
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
					var at := ends[corner.y]
					bed.set_smooth_group(-1)
					bed.set_color(EARTH[at % deep])
					bed.add_vertex(rows[i + corner.x][at])
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
			var z := (i + corner.x) * STEP - Rules.TABLE_HZ
			var off := (corner.y * 2.0 - 1.0) * (BANK[2].x)
			top.set_uv(Vector2(off, run[i + corner.x]))
			top.add_vertex(Vector3(Rules.river_x(z) + off, -DEPTH, z))
	# The bed is closed where it meets the glass.
	for z: float in [-Rules.TABLE_HZ, Rules.TABLE_HZ]:
		var x := Rules.river_x(z)
		var wide := BANK[1].x * signf(-z)
		for corner: Vector2 in [Vector2(-wide, 0.0), Vector2(wide, 0.0), Vector2(wide, -1.0), Vector2(-wide, 0.0), Vector2(wide, -1.0), Vector2(-wide, -1.0)]:
			bed.set_smooth_group(-1)
			bed.set_color(EARTH[2])
			bed.add_vertex(Vector3(x + corner.x, corner.y, z))
	bed.generate_normals()
	bed.set_material(earth)
	top.set_material(_oil)
	mesh = top.commit(bed.commit())
	layers = MirrorView.HIDDEN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	for air: Air in Simulated.find_all(Air):
		_oil.set_shader_parameter("lamp", air.lamp() if air.lamp().y > 0.0 else Vector3(90.0, 300.0, 160.0))
