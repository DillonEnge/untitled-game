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
var sound := 0.8
# 0 is the finest, as in AirView.STEPS.
var clouds := 0
var fps := false
var shadows := true
# Off keeps lightning dim everywhere, for eyes that bright flashes hurt.
var flashes := true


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
	clouds = clampi(int(cfg.get_value("play", "clouds", 0)), 0, 2)
	fps = bool(cfg.get_value("play", "fps", false))
	shadows = bool(cfg.get_value("play", "shadows", true))
	flashes = bool(cfg.get_value("play", "flashes", true))
	sound = clampf(float(cfg.get_value("play", "sound", 0.8)), 0.0, 1.0)


func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("play", "look", look)
	cfg.set_value("play", "invert", invert)
	cfg.set_value("play", "fullscreen", fullscreen)
	cfg.set_value("play", "labels", labels)
	cfg.set_value("play", "hints", hints)
	cfg.set_value("play", "ui", ui)
	cfg.set_value("play", "sound", sound)
	cfg.set_value("play", "clouds", clouds)
	cfg.set_value("play", "fps", fps)
	cfg.set_value("play", "shadows", shadows)
	cfg.set_value("play", "flashes", flashes)
	cfg.save(path)


func reset() -> void:
	look = 1.0
	clouds = 0
	fps = false
	shadows = true
	flashes = true
	invert = false
	fullscreen = false
	labels = true
	hints = true
	ui = 1.0
	sound = 0.8
	save_prefs()
	apply_window()


func apply_window() -> void:
	apply_scale()
	if OS.has_feature("web"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


# Every canvas size in the game is in plain pixels. This makes them fit the screen and the player.
func apply_scale() -> void:
	get_window().content_scale_factor = text_scale()


func text_scale() -> float:
	var screen := maxf(1.0, DisplayServer.screen_get_scale())
	if screen > 1.0 or DisplayServer.is_touchscreen_available():
		screen = maxf(screen, 1.5)
	return screen * ui
