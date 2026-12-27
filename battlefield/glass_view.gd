extends Node3D


func _ready() -> void:
	_paint(self)


func _paint(node: Node) -> void:
	if node is MeshInstance3D:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.75, 0.85, 0.95, 0.18)
		mat.metallic_specular = 0.0
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_paint(child)
