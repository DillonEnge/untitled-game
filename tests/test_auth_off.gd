extends "res://tests/harness.gd"


func _run() -> void:
	_check(not AuthFlag.on(), "auth stays off without --auth")
	_check(str(ProjectSettings.get_setting("cheetah/authenticator", "")) == "", "default run names no authenticator")
	if not await _boot():
		return
	var menu := current_scene.get_node_or_null("Menu")
	_check(menu != null, "menu exists")
	_check(menu != null and menu.get("_email") == null, "login fields stay hidden")
	_check(menu != null and menu.get("_host") != null and not menu.get("_host").disabled, "Host is open without login")
	_check(menu != null and menu.get("_join") != null and not menu.get("_join").disabled, "Join is open without login")
	_finish("AUTH OFF")
