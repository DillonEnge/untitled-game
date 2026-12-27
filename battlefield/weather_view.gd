extends Node3D

var _rain: MultiMeshInstance3D
var _fog: MeshInstance3D


func _ready() -> void:
	_rain = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 80
	var rain_scene := load("res://assets/sculta/rain.glb") as PackedScene
	var rain_node := rain_scene.instantiate()
	var rain_mesh: Mesh = null
	for child in rain_node.get_children():
		if child is MeshInstance3D:
			rain_mesh = (child as MeshInstance3D).mesh
	if rain_node is MeshInstance3D:
		rain_mesh = (rain_node as MeshInstance3D).mesh
	mm.mesh = rain_mesh
	rain_node.free()
	_rain.multimesh = mm
	add_child(_rain)
	_fog = MeshInstance3D.new()
	var glass_scene := load("res://assets/sculta/glass.glb") as PackedScene
	var glass_node := glass_scene.instantiate()
	var fog_mesh: Mesh = null
	if glass_node is MeshInstance3D:
		fog_mesh = (glass_node as MeshInstance3D).mesh
	for child in glass_node.get_children():
		if child is MeshInstance3D:
			fog_mesh = (child as MeshInstance3D).mesh
	_fog.mesh = fog_mesh
	glass_node.free()
	_fog.position = Vector3(0.0, Rules.GLASS_H * 0.5, 0.0)
	var fog_mat := StandardMaterial3D.new()
	fog_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog_mat.albedo_color = Color(0.7, 0.7, 0.75, 0.18)
	_fog.material_override = fog_mat
	add_child(_fog)


func _process(_delta: float) -> void:
	var weather := 0
	for rules: Rules in Simulated.find_all(Rules):
		weather = rules.weather
	_rain.visible = weather == 1
	_fog.visible = weather == 2
	if weather != 1:
		return
	var t := Time.get_ticks_msec() * 0.001
	for i in _rain.multimesh.instance_count:
		var x := fmod(float(i) * 1.7, Rules.TABLE_HX * 2.0) - Rules.TABLE_HX
		var z := fmod(float(i) * 2.3, Rules.TABLE_HZ * 2.0) - Rules.TABLE_HZ
		var y := fmod(Rules.GLASS_H - t * 3.0 - float(i) * 0.13, Rules.GLASS_H - 0.2) + 0.1
		_rain.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(x, y, z)))
