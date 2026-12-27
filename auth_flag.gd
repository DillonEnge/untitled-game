class_name AuthFlag
extends Node


static func on() -> bool:
	return OS.get_cmdline_args().has("--auth") or OS.get_cmdline_user_args().has("--auth")


func _enter_tree() -> void:
	if not on():
		ProjectSettings.set_setting("cheetah/authenticator", "")
