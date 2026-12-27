extends Node

# Local play settings. They stay on this machine and never enter the match.
# A test points this at its own file, so it never touches the player's.
var path := "user://prefs.cfg"

var look := 1.0
var invert := false
var fullscreen := false
var labels := true
var hints := true
var ui := 1.0


func _ready() -> void:
	load_prefs()
	apply_window()


func load_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	look = clampf(float(cfg.get_value("play", "look", 1.0)), 0.4, 2.5)
	invert = bool(cfg.get_value("play", "invert", false))
	fullscreen = bool(cfg.get_value("play", "fullscreen", false))
	labels = bool(cfg.get_value("play", "labels", true))
	hints = bool(cfg.get_value("play", "hints", true))
	ui = clampf(float(cfg.get_value("play", "ui", 1.0)), 0.8, 1.6)


func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("play", "look", look)
	cfg.set_value("play", "invert", invert)
	cfg.set_value("play", "fullscreen", fullscreen)
	cfg.set_value("play", "labels", labels)
	cfg.set_value("play", "hints", hints)
	cfg.set_value("play", "ui", ui)
	cfg.save(path)


func reset() -> void:
	look = 1.0
	invert = false
	fullscreen = false
	labels = true
	hints = true
	ui = 1.0
	save_prefs()
	apply_window()


func apply_window() -> void:
	if OS.has_feature("web"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func text_scale() -> float:
	var screen := maxf(1.0, DisplayServer.screen_get_scale())
	if screen > 1.0 or DisplayServer.is_touchscreen_available():
		screen = maxf(screen, 1.5)
	return screen * ui
