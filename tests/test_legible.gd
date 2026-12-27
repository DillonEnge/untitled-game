extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	await process_frame
	await process_frame
	var rig := current_scene.get_node_or_null("MacroRig") as Node3D
	_check(rig != null and rig.position.y >= 12.0, "camera is high enough to read the board")
	await _ticks(20)
	root.size = Vector2i(1280, 720)
	await process_frame
	await _check_view()
	_check(_has_tag("YOUR BASE") or _has_tag("ENEMY BASE"), "bases are labeled")
	_check(_has_tag_prefix("HEART"), "hearts are labeled")
	_check(_has_tag_prefix("SOLDIER"), "soldiers are labeled")
	_check(_has_tag_prefix("METAL"), "deposits are labeled")
	_check(_has_tag("OIL"), "oil river is labeled")
	_check(_has_tag_prefix("FORGE") and _has_tag_prefix("STILL"), "machines are labeled")
	_check(_has_tag_prefix("DOME"), "domes are labeled")
	var menu := current_scene.get_node_or_null("Menu")
	_check(menu != null and str(menu.get("_help").text) != "", "play help is on screen")
	if not failed:
		print("LEGIBLE PASS")
	quit(1 if failed else 0)


func _check_view() -> void:
	var table := _box_of("Table")
	var glass := _box_of("Glass")
	_check(table.size.y < 2.0 and table.size.x > 20.0 and table.size.z > 10.0, "table lies flat")
	_check(absf(table.end.y) < 0.01, "table top is at y 0")
	_check(absf(glass.position.y) < 0.01 and glass.end.y > 4.0, "glass stands on the table")
	for piece: Script in [Soldier, Machine, Heart, Dome, Deposit, OilRiver, Building, BoardTree, Trench, Mortar]:
		for node: Node3D in Simulated.find_all(piece):
			var box := _box(node)
			_check(box.position.y > -0.1 and box.end.y > 0.05, "%s stands on the table" % node.name)
	var cam := root.get_camera_3d()
	var down := -cam.global_basis.z
	_check(cam.global_position.y > glass.end.y and down.y < -0.6, "camera looks down from above the glass")
	var lid := _hits_lid(cam.global_position, down, glass.end.y)
	_check(lid, "the view passes through the glass lid")
	var screen := root.get_visible_rect()
	var mine := Vector3(Rules.BASE_X, 0, 0)
	_check(screen.has_point(cam.unproject_position(mine)), "own base is on screen at rest")
	_check(cam.unproject_position(mine).x < cam.unproject_position(-mine).x, "own base is on the left")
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


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _has_tag(text: String) -> bool:
	return _find_tag(current_scene, text, false)


func _has_tag_prefix(prefix: String) -> bool:
	return _find_tag(current_scene, prefix, true)


func _find_tag(node: Node, text: String, prefix: bool) -> bool:
	if node is Label3D:
		var label := (node as Label3D).text
		if prefix and label.begins_with(text):
			return true
		if not prefix and label == text:
			return true
	for child in node.get_children():
		if _find_tag(child, text, prefix):
			return true
	return false


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
