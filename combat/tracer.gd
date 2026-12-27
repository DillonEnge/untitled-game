class_name Tracer
extends Node3D

# Only this machine's picture of a shot. The match decides the hit.
const SHOWN := 0.12


func show_shot(from: Vector3, to: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.9, 0.35)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat
	var length := from.distance_to(to)
	if length > 0.05:
		var way := (to - from) / length
		var up := Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP
		global_transform = Transform3D(Basis.looking_at(way, up) * Basis.from_scale(Vector3(1.0, 1.0, length)), (from + to) * 0.5)
	await get_tree().create_timer(SHOWN).timeout
	queue_free()
