extends Node3D

var _mesh: MeshInstance3D


func _ready() -> void:
	visible = false
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	_rebuild()


func _rebuild() -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 0.9, 0.3)
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	_box(im, Vector3.ZERO, Vector3(Rules.TABLE_HX, 0.02, Rules.TABLE_HZ))
	_box(im, Vector3(0.0, Rules.GLASS_H * 0.5, 0.0), Vector3(Rules.TABLE_HX + 0.4, Rules.GLASS_H * 0.5, Rules.TABLE_HZ + 0.4))
	_box(im, Vector3(Rules.BASE_X, 0.08, 0.0), Vector3(7.0, 0.08, 8.0))
	_box(im, Vector3(-Rules.BASE_X, 0.08, 0.0), Vector3(7.0, 0.08, 8.0))
	im.surface_end()
	_mesh.mesh = im
	_mesh.material_override = mat


func _box(im: ImmediateMesh, center: Vector3, half: Vector3) -> void:
	var p: Array[Vector3] = []
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				p.append(center + Vector3(half.x * x, half.y * y, half.z * z))
	var edges := [0, 1, 0, 2, 0, 4, 1, 3, 1, 5, 2, 3, 2, 6, 3, 7, 4, 5, 4, 6, 5, 7, 6, 7]
	for i in range(0, edges.size(), 2):
		im.surface_add_vertex(p[edges[i]])
		im.surface_add_vertex(p[edges[i + 1]])


func _process(_delta: float) -> void:
	if not visible:
		return
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	_box(im, Vector3.ZERO, Vector3(Rules.TABLE_HX, 0.02, Rules.TABLE_HZ))
	_box(im, Vector3(0.0, Rules.GLASS_H * 0.5, 0.0), Vector3(Rules.TABLE_HX + 0.4, Rules.GLASS_H * 0.5, Rules.TABLE_HZ + 0.4))
	for head: FocusHead in Simulated.find_all(FocusHead):
		im.surface_set_color(Color(0.9, 0.8, 0.2))
		im.surface_add_vertex(head.position)
		im.surface_add_vertex(head.aim)
	var cam := get_viewport().get_camera_3d()
	var rules: Rules = null
	for r: Rules in Simulated.find_all(Rules):
		rules = r
	if cam != null and rules != null:
		for soldier: Soldier in Simulated.find_all(Soldier):
			var to := soldier.global_position + Vector3(0.0, 0.6, 0.0)
			var blocked := rules.blocker(cam.global_position, to)
			if rules.weather == Rules.Weather.FOG and cam.global_position.distance_to(soldier.global_position) > Rules.FOG_SIGHT:
				blocked = "fog"
			im.surface_set_color(Color(0.2, 0.9, 0.3) if blocked == "" else Color(0.95, 0.25, 0.2))
			im.surface_add_vertex(cam.global_position)
			im.surface_add_vertex(to)
	im.surface_end()
	_mesh.mesh = im
