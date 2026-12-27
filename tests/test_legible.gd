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
