extends "res://tests/harness.gd"


func _run() -> void:
	_check(FileAccess.file_exists("res://addons/purr/plugin.cfg"), "Cheetah plugin stays in place")
	_check(FileAccess.file_exists("res://tools/sculta/sculta"), "Sculta binary stays in place")
	if not await _boot():
		return
	var overlay := current_scene.get_node_or_null("DebugOverlay")
	_check(overlay != null, "F3 overlay node exists")
	_check(overlay != null and overlay.get("_on") == false, "overlay starts hidden")
	_key(KEY_F3, true)
	await process_frame
	_key(KEY_F3, false)
	await process_frame
	_check(overlay != null and overlay.get("_on") == true, "F3 toggles the overlay")
	_check(Match.tick >= 1, "match tick is running")
	_finish("STAGE0")
