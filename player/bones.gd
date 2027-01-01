class_name Bones

# Gives a model bones, so that one skin bends where they meet. Sculta only exports still shapes.


# joints are where the bones turn, in the model, and parents which bone each hangs from, -1 for none.
# weigh takes a point of the model and returns two bones and how much of the second one moves it: [bone, bone, part].
static func give(model: Node3D, joints: Array[Vector3], parents: Array[int], weigh: Callable) -> Skeleton3D:
	var frame := Skeleton3D.new()
	frame.name = "Bones"
	for i in joints.size():
		frame.add_bone(str(i))
		if parents[i] >= 0:
			frame.set_bone_parent(i, parents[i])
		frame.set_bone_rest(i, Transform3D(Basis.IDENTITY, joints[i] - (joints[parents[i]] if parents[i] >= 0 else Vector3.ZERO)))
	frame.reset_bone_poses()
	model.add_child(frame)
	var skin := frame.create_skin_from_rest_transforms()
	for part: MeshInstance3D in ([model] if model is MeshInstance3D else model.find_children("*", "MeshInstance3D", true, false)):
		part.mesh = _weighed(part.mesh, weigh)
		part.skin = skin
		part.skeleton = part.get_path_to(frame)
		# A bent limb reaches out of the box of the straight one.
		part.extra_cull_margin = 200.0
	return frame


static func _weighed(from: Mesh, weigh: Callable) -> ArrayMesh:
	var made := ArrayMesh.new()
	for i in from.get_surface_count():
		var parts := from.surface_get_arrays(i)
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var shares := PackedFloat32Array()
		for at in points:
			var pull: Array = weigh.call(at)
			bones.append_array([pull[0], pull[1], 0, 0])
			shares.append_array([1.0 - float(pull[2]), pull[2], 0.0, 0.0])
		parts[Mesh.ARRAY_BONES] = bones
		parts[Mesh.ARRAY_WEIGHTS] = shares
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made
