extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	await process_frame
	await process_frame
	var rig := current_scene.get_node_or_null("MacroRig") as Node3D
	_check(rig != null and rig.position.y >= 12.0, "camera is high enough to read the board")
	await _ticks(20)
	await _check_view()
	await _ticks(4)
	var marks := current_scene.get_node("MarkLayer/Marks")
	_check("YOUR BASE" in marks.shown, "your base is named from the seat")
	var floating: Array = marks._items.map(func(item: Dictionary) -> Node3D: return item.node)
	var kept := true
	var bare := true
	for piece: Script in [Soldier, Worker, Humvee, Heart, Machine, Dome]:
		for node: Node3D in Simulated.find_all(piece):
			var mine: bool = int(node.get("team_slot") if piece in [Soldier, Worker] else node.get("slot")) == me.slot
			kept = kept and (not mine or node in floating)
			bare = bare and (mine or not node in floating)
	_check(kept and bare and not current_scene.get_node("BaseSlot%d" % (1 - me.slot)) in floating, "labels float over your own pieces and never over the enemy's")
	_check(marks.shown.any(func(text: String) -> bool: return text.begins_with("Metal")), "deposits show their metal")
	_check(marks.shown.any(func(text: String) -> bool: return text.begins_with("Soldier") and "holding" in text), "a soldier that holds says so")
	# Thin cloud dims a mark, thick cloud takes it away.
	var ore := func() -> Array: return marks._items.filter(func(item: Dictionary) -> bool: return item.shape == "metal").map(func(item: Dictionary) -> float: return item.clear)
	var clouds := func(much: float) -> void:
		for i in 12:
			Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, much, 0.0])
			await _ticks(5)
		# A mark looks again a few times a second of real time, and tests run faster than that.
		var until := Time.get_ticks_msec() + 900
		while Time.get_ticks_msec() < until:
			Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, much, 0.0])
			await _ticks(5)
	await clouds.call(0.35)
	var dim: Array = ore.call()
	_check(dim.max() < 0.95 and dim.max() > 0.05, "thin cloud dims the marks of deposits: %.2f to %.2f" % [dim.min(), dim.max()])
	await clouds.call(1.5)
	_check(ore.call().max() < 0.03 and not marks.shown.any(func(text: String) -> bool: return text.begins_with("Metal")), "thick cloud hides them")
	await clouds.call(0.0)
	_check(ore.call().max() > 0.95, "they come back with a clear sky")
	# An order lights up the terminal of the forge.
	var works: Node3D = (Simulated.find_all(Machine).filter(func(one: Machine) -> bool: return one.kind == 0 and one.slot == me.slot)[0] as Machine).get_node("Works")
	_check(director.operator_of(me.slot) != null and works._told == 0.0, "an operator waits at the forge")
	Simulated.send_command(me.order_unit, ["A"])
	await _until(func() -> bool: return works._told > 0.0, 3.0)
	_check(works._told > 0.0, "an order reaches the operator")
	rig.look_at_table(Vector3(Rules.BASE_X, 0.0, 0.0))
	await process_frame
	rig.zoom(100.0, root.get_visible_rect().size * 0.5)
	await _ticks(60)
	for start: String in ["Heart", "Forge", "Still", "Dome", "Soldier"]:
		_check(marks.shown.any(func(text: String) -> bool: return text.begins_with(start)), "%s is named up close" % start)
	var hud := current_scene.get_node("Hud")
	_check(str(hud._help.text) != "" and (hud._stock["metal"] as Label).text.is_valid_int(), "help and the bank are on screen")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(844, 390)]:
		root.size = size
		for i in 4:
			await process_frame
		for panel: Control in [hud._top, hud._bottom, hud._strip]:
			_check(root.get_visible_rect().encloses(panel.get_global_rect()), "%s fits in %s" % [panel.name, size])
		_check(not hud._strip.get_global_rect().intersects(hud._bottom.get_global_rect()), "the panels do not overlap in %s" % size)
	_finish("LEGIBLE")


func _check_view() -> void:
	var table := _box_of("Table")
	var glass := _box_of("Glass")
	_check(table.size.y < 2.0 and table.size.x > 20.0 and table.size.z > 10.0, "table lies flat")
	_check(absf(table.end.y) < 0.01, "table top is at y 0")
	_check(absf(glass.position.y) < 0.01 and glass.end.y > 4.0, "glass stands on the table")
	for piece: Script in [Soldier, Machine, Heart, Dome, Deposit, Building, Mlrs]:
		for node: Node3D in Simulated.find_all(piece):
			var box := _box(node)
			_check(box.position.y > -0.1 and box.end.y > 0.05, "%s stands on the table" % node.name)
	for trench: Trench in Simulated.find_all(Trench):
		var pit := _box(trench.get_node("Model"))
		_check(pit.position.y < -Rules.TRENCH_HALF.y and pit.position.y > table.position.y and pit.end.y < 0.35, "a trench is dug into the ground")
	for river: OilRiver in Simulated.find_all(OilRiver):
		var bed := _box(river)
		_check(bed.position.y < -0.7 and bed.position.y >= table.position.y and bed.end.y < 0.1, "the river lies in the ground")
		_check(bed.size.x > 30.0 and bed.end.x < Rules.RIVER_REACH + 1.0 and bed.size.z >= Rules.TABLE_HZ * 2.0 - 0.1, "the river winds from edge to edge")
	for heart: Heart in Simulated.find_all(Heart):
		var panes := heart.get_node("GlassBox").find_children("*", "MeshInstance3D", true, false)
		if heart.get_node("GlassBox") is MeshInstance3D:
			panes.append(heart.get_node("GlassBox"))
		_check(not panes.is_empty() and panes.all(func(pane: MeshInstance3D) -> bool: return pane.material_override is ShaderMaterial), "the heart's case is shaded as glass")
		_check(_box(heart.get_node("GlassBox")).grow(-0.05).encloses(_box(heart.get_node("Model"))), "the heart fits inside its glass")
		_check(_box(heart.get_node("GlassBox")).grow(-1.0).encloses(_box(heart.get_node("GlassBox/Fluid"))), "liquid fills the case, inside glass over a meter thick")
	var cam := root.get_camera_3d()
	var down := -cam.global_basis.z
	_check(cam.global_position.y > glass.end.y and down.y < -0.6, "camera looks down from above the glass")
	var lid := _hits_lid(cam.global_position, down, glass.end.y)
	_check(lid, "the view passes through the glass lid")
	var screen := root.get_visible_rect()
	var mine := Vector3(Rules.BASE_X, 0, 0)
	_check(screen.has_point(cam.unproject_position(mine)), "own base is on screen at rest")
	_check(cam.unproject_position(mine).x < cam.unproject_position(-mine).x, "own base is on the left")
	_check_body(cam, screen)
	_check(table.size.x > 80.0 * 1.2, "the table is a battlefield: over 80 soldiers long")
	var rig := current_scene.get_node("MacroRig")
	rig.call("_turn_head", -0.35, 0.0)
	await process_frame
	await process_frame
	_check(screen.has_point(cam.unproject_position(-mine)), "a small head turn shows the enemy base")
	rig.call("_turn_head", 0.35, 1.0)
	await process_frame
	await process_frame
	var opponent := FocusHead.seat(1)
	_check(not cam.is_position_behind(opponent) and screen.has_point(cam.unproject_position(opponent)), "looking up shows the opponent's seat")
	rig.look_at_table(Vector3.ZERO)


# The body hangs under the head, out of the resting view, and its cable joins the heart to the chest.
func _check_body(cam: Camera3D, screen: Rect2) -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != me.slot:
			continue
		var heart: Heart = null
		for other: Heart in Simulated.find_all(Heart):
			if other.slot == me.slot:
				heart = other
		var chest := head.global_position + Vector3(18.0 if me.slot == 0 else -18.0, -109.0, 19.0 if me.slot == 0 else -19.0)
		var to_heart := INF
		var to_chest := INF
		var shown := 0
		for at in _points(head.get_node("Body/HeartCable")):
			to_heart = minf(to_heart, at.distance_to(heart.global_position + Vector3(0.0, 28.0, 0.0)))
			to_chest = minf(to_chest, at.distance_to(chest))
			shown += 1 if not cam.is_position_behind(at) and screen.has_point(cam.unproject_position(at)) else 0
		_check(to_heart < 8.0 and to_chest < 14.0, "a cable joins your heart to the left of your chest")
		_check(shown > 0, "you see your own cable leave the heart")
		# On a person, a heart is about 9 cm tall and the eyes are at 1.67 m, 0.67 m over this table.
		var tall_heart := _box(heart.get_node("Model")).size.y / head.global_position.y * 0.67
		_check(tall_heart > 0.07 and tall_heart < 0.12, "the heart is the size of the player's own")
		var low := INF
		for part: MeshInstance3D in head.get_node("Body/Model").find_children("*", "MeshInstance3D", true, false):
			for at in _posed(part):
				low = minf(low, at.y)
		# On a person, the stomach is a bit over half way up.
		var tall := head.global_position.y + Rules.HEAD_HALF - low
		_check(-low / tall > 0.5 and -low / tall < 0.62, "the table is at the player's stomach")
		# The hands rest on the rim, at the foot of the picture, where the microphone is too.
		var hidden := true
		var highest := INF
		for part: MeshInstance3D in head.get_node("Body/Model").find_children("*", "MeshInstance3D", true, false):
			var arms: Array[bool] = []
			var points := _posed(part, arms)
			for i in points.size():
				var at := points[i]
				if not cam.is_position_behind(at) and screen.has_point(cam.unproject_position(at)):
					hidden = hidden and arms[i]
					highest = minf(highest, cam.unproject_position(at).y)
		_check(hidden, "your own body stays out of the resting view")
		_check(highest > screen.size.y * 0.75, "your hands stay in its lowest quarter: %.0f of %.0f" % [highest, screen.size.y])


func _points(node: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mesh: MeshInstance3D in ([node] if node is MeshInstance3D else node.find_children("*", "MeshInstance3D", true, false)):
		out.append_array(mesh.global_transform * mesh.mesh.get_faces())
	return out


# The corners of a part as its bones bend it, in the world, and which of them belong to an arm. Without a screen the engine does not bend it.
func _posed(part: MeshInstance3D, arms: Array[bool] = []) -> PackedVector3Array:
	if part.skin == null:
		return part.global_transform * part.mesh.get_faces()
	var frame := part.get_node(part.skeleton) as Skeleton3D
	var out := PackedVector3Array()
	for i in part.mesh.get_surface_count():
		var parts := part.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = parts[Mesh.ARRAY_BONES]
		var shares: PackedFloat32Array = parts[Mesh.ARRAY_WEIGHTS]
		for k in points.size():
			var at := Vector3.ZERO
			for way in 4:
				var bind := bones[k * 4 + way]
				var bone := part.skin.get_bind_bone(bind) if part.skin.get_bind_name(bind) == &"" else frame.find_bone(part.skin.get_bind_name(bind))
				at += frame.get_bone_global_pose(bone) * part.skin.get_bind_pose(bind) * points[k] * shares[k * 4 + way]
				if way == 0:
					var called := frame.get_bone_name(bone)
					arms.append(["Arm", "Fore", "Wrist", "Hand", "Finger"].any(func(one: String) -> bool: return called.begins_with(one)))
			out.append(frame.global_transform * at)
	return out


func _hits_lid(from: Vector3, dir: Vector3, height: float) -> bool:
	var at := from + dir * ((height - from.y) / dir.y)
	for mesh: MeshInstance3D in current_scene.get_node("Glass").find_children("*", "MeshInstance3D", true, false):
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if absf(faces[i].y - height) < 0.01 and Geometry3D.ray_intersects_triangle(at + Vector3.UP, Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2]) != null:
				return true
	return false


func _box_of(path: String) -> AABB:
	return _box(current_scene.get_node(path) as Node3D)


func _box(node: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out

