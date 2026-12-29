extends SceneTree

# Points a player's head all over the table and checks that no part of it goes into the body.

var _failed := false


func _initialize() -> void:
	_run()


func _run() -> void:
	for slot in 2:
		var head: FocusHead = load("res://player/head.tscn").instantiate()
		head.slot = slot
		head.position = FocusHead.seat(slot)
		root.add_child(head)
		await process_frame
		var view := head.get_node("View") as Node3D
		var trunk := _mesh(head.get_node("Body/Model"), "body")
		var solid := trunk.mesh.generate_triangle_mesh()
		var worst := 0
		var where := Vector3.ZERO
		var gap := 0.0
		for x in range(-150, 151, 30):
			for z in range(-100, 101, 20):
				head.aim = Vector3(x, 0.0, z)
				await process_frame
				var inside := 0
				for mesh: MeshInstance3D in view.get_node("Model").find_children("*", "MeshInstance3D", true, false):
					var to_body := trunk.global_transform.affine_inverse() * mesh.global_transform
					for point in mesh.mesh.get_faces():
						var at := to_body * point
						var hit := solid.intersect_ray(at, Vector3.UP)
						if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.0:
							inside += 1
				if inside > worst:
					worst = inside
					where = head.aim
				# The neck has to end inside the skull.
				var top := (view.get_node("Neck") as Node3D).global_transform * Vector3.UP
				gap = maxf(gap, (view.global_transform.affine_inverse() * top).distance_to(Vector3(0.0, -24.0, 14.0)))
		_check(worst == 0, "seat %d: the head stays out of the body (%d points in at %s)" % [slot, worst, where])
		_check(gap < 0.5, "seat %d: the neck reaches the head" % slot)
		head.queue_free()
	quit(1 if _failed else 0)


func _mesh(node: Node, part: String) -> MeshInstance3D:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with(part):
			return mesh
	return null


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("FAIL " + what)
