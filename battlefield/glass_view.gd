extends Node3D

# The glass over the table and round each heart. Both mirror the hall and the lamp.

var _case := _glass(Vector3(270.5, Rules.GLASS_H, 144.5), 0.9)
var _box := _glass(Vector3(9.5, 32.5, 13.5), 0.35)


func _ready() -> void:
	_glaze(self, _case)


func _process(_delta: float) -> void:
	for heart: Heart in Simulated.find_all(Heart):
		if not heart.has_meta("glazed"):
			heart.set_meta("glazed", true)
			_glaze(heart.get_node("GlassBox"), _box)
	var on_foot := get_viewport().get_camera_3d().global_position.y < Rules.GLASS_H
	_case.set_shader_parameter("inside", on_foot)
	# From outside the clouds are behind it, from inside they are in front of it.
	_case.render_priority = 0 if on_foot else 2
	for air: Air in Simulated.find_all(Air):
		var at := air.lamp()
		for mat: ShaderMaterial in [_case, _box]:
			mat.set_shader_parameter("lamp", Vector4(at.x, at.y, at.z, smoothstep(-SkyView.BULB, SkyView.FULL * 0.5, at.y)))
			mat.set_shader_parameter("lamp_color", SkyView.LOW_LIGHT.lerp(SkyView.DAY_LIGHT, smoothstep(0.0, SkyView.FULL, at.y)))


func _glass(size: Vector3, edge: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/glass.gdshader")
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("edge", edge)
	return mat


func _glaze(node: Node, mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_glaze(child, mat)
