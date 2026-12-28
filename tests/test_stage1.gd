extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	_check(current_scene.get_node_or_null("Table") != null, "table mesh is in the scene")
	_check(current_scene.get_node_or_null("Glass") != null, "glass casing is in the scene")
	_check(current_scene.get_node_or_null("TableBody") != null, "table collision body exists")
	_check(current_scene.get_node_or_null("BaseSlot0") != null, "slot 0 base pad exists")
	_check(current_scene.get_node_or_null("BaseSlot1") != null, "slot 1 base pad exists")
	_check(FileAccess.file_exists("res://assets/sculta/table.glb"), "table GLB exported from Sculta")
	_check(FileAccess.file_exists("res://assets/sculta/glass.glb"), "glass GLB exported from Sculta")
	_finish("STAGE1")
