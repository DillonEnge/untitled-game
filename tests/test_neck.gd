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
		var body := head.get_node("Body") as BodyView
		var trunk := _mesh(head.get_node("Body/Model"), "suit")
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
					var to_body := (body.global_transform * body.chest).affine_inverse() * mesh.global_transform
					for point in mesh.mesh.get_faces():
						# The neck belongs in the collar.
						if point.y < -30.0 and point.z > -4.0:
							continue
						var at := to_body * point
						var hit := solid.intersect_ray(at, Vector3.UP)
						if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.0:
							inside += 1
				if inside > worst:
					worst = inside
					where = head.aim
				# The neck has to end in the collar, wherever the chest is.
				var bones := view.find_child("Bones", true, false) as Skeleton3D
				var foot := bones.global_transform * bones.get_bone_global_pose(1).origin
				gap = maxf(gap, foot.distance_to(body.global_transform * body.chest * Vector3(0.0, 157.0, 242.0)))
		_check(worst == 0, "seat %d: the head stays out of the body (%d points in at %s)" % [slot, worst, where])
		_check(gap < 0.5, "seat %d: the neck reaches the collar" % slot)
		# The eyes meet on what they look at.
		for far: float in [60.0, 220.0]:
			head.aim = Vector3.ZERO
			for i in 60:
				await process_frame
			# A board across the look, wide enough for eyes that dart about.
			var thing := StaticBody3D.new()
			var board := CollisionShape3D.new()
			board.shape = BoxShape3D.new()
			(board.shape as BoxShape3D).size = Vector3(200.0, 200.0, 2.0)
			thing.add_child(board)
			root.add_child(thing)
			thing.global_transform = view.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, (view.get_node("Eyes/Left") as Node3D).position * Vector3(0.0, 1.0, 1.0) + Vector3(0.0, 0.0, -far - 1.0))
			for i in 60:
				await physics_frame
				await process_frame
			var left := view.get_node("Eyes/Left") as Node3D
			var right := view.get_node("Eyes/Right") as Node3D
			var turned: float = right.rotation.y - left.rotation.y + 2.0 * (view.get_script() as Script).get_script_constant_map()["STRAIGHT"].y
			var due := 2.0 * atan(right.position.x / far)
			_check(absf(turned - due) < 0.01, "seat %d: the eyes meet on a thing %.0f away: %.3f of %.3f" % [slot, far, turned, due])
			thing.queue_free()
			await process_frame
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
