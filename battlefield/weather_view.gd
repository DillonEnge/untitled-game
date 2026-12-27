extends Node3D

var _rain: MultiMeshInstance3D
var _fog: MeshInstance3D


func _ready() -> void:
	_rain = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 700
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
	_fog.scale = Vector3(0.98, 0.97, 0.98)
	var fog_mat := StandardMaterial3D.new()
	fog_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog_mat.albedo_color = Color(0.7, 0.7, 0.75, 0.18)
	_fog.material_override = fog_mat
	add_child(_fog)


func _process(_delta: float) -> void:
	var weather := Rules.Weather.CLEAR
	for rules: Rules in Simulated.find_all(Rules):
		weather = rules.weather
	_rain.visible = weather == Rules.Weather.RAIN
	_fog.visible = weather == Rules.Weather.FOG
	_draw_clouds(weather)
	if weather != Rules.Weather.RAIN:
		return
	var t := Time.get_ticks_msec() * 0.001
	for i in _rain.multimesh.instance_count:
		# Irrational steps spread the drops evenly over the table.
		var x := (fmod(float(i) * 0.7549, 1.0) * 2.0 - 1.0) * Rules.TABLE_HX
		var z := (fmod(float(i) * 0.5698, 1.0) * 2.0 - 1.0) * Rules.TABLE_HZ
		var y := fposmod(-t * 14.0 - float(i) * 3.7, Rules.GLASS_H - 1.0) + 0.5
		_rain.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(x, y, z)))


func _draw_clouds(weather: Rules.Weather) -> void:
	var fog := weather == Rules.Weather.FOG
	for cloud: Cloud in Simulated.find_all(Cloud):
		var show := cloud.smoke and cloud.up
		if not cloud.smoke:
			show = weather != Rules.Weather.CLEAR and cloud.low == fog
		var mesh := cloud.get_node_or_null("Body") as MeshInstance3D
		if mesh == null:
			mesh = MeshInstance3D.new()
			mesh.name = "Body"
			var packed := load("res://assets/sculta/cloud.glb") as PackedScene
			var made := packed.instantiate()
			if made is MeshInstance3D:
				mesh.mesh = (made as MeshInstance3D).mesh
			for child in made.get_children():
				if child is MeshInstance3D:
					mesh.mesh = (child as MeshInstance3D).mesh
			made.free()
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.42, 0.42, 0.44, 0.82) if cloud.smoke else (Color(0.82, 0.84, 0.88, 0.72) if not cloud.low else Color(0.7, 0.72, 0.76, 0.55))
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.material_override = mat
			cloud.add_child(mesh)
		mesh.visible = show
		mesh.scale = cloud.half * 2.0
