extends Node

# Local play settings. They stay on this machine and never enter the match.
# A test points this at its own file, so it never touches the player's.
var path := "user://prefs.cfg"

enum Quality { AUTO, LOW, MEDIUM, HIGH, ULTRA, CUSTOM }

# Every setting that is saved, with its first value. Each has a variable of the same name below.
const FIRST := {
	"look": 1.0, "invert": false, "fullscreen": false, "labels": true, "hints": true, "ui": 1.0, "sound": 0.8, "music": 0.6, "fps": false,
	"flashes": true, "shake": 1.0, "colors": 0, "bright": 1.0, "limit": 0, "quality": Quality.AUTO,
	"res": 1.0, "msaa": 1, "shadows": 2, "bloom": true, "ao": true, "mirror": true, "clouds": 0, "grass": 1, "effects": true, "voice": false,
}
const LIMITS := {
	"look": [0.4, 2.5], "ui": [0.8, 1.6], "sound": [0.0, 1.0], "music": [0.0, 1.0], "shake": [0.0, 1.0], "colors": [0, 1], "bright": [0.85, 1.2],
	"limit": [0, 120], "quality": [0, 5], "res": [0.5, 1.0], "msaa": [0, 2], "shadows": [0, 2], "clouds": [0, 2], "grass": [0, 2],
}
# What each preset sets. Nothing here can take the clouds away, because they hide units.
const PRESETS := {
	Quality.LOW: {"res": 0.7, "msaa": 0, "shadows": 1, "bloom": false, "ao": false, "mirror": false, "clouds": 2, "grass": 0, "effects": false},
	Quality.MEDIUM: {"res": 0.85, "msaa": 1, "shadows": 1, "bloom": true, "ao": false, "mirror": false, "clouds": 1, "grass": 1, "effects": true},
	Quality.HIGH: {"res": 1.0, "msaa": 1, "shadows": 2, "bloom": true, "ao": true, "mirror": true, "clouds": 0, "grass": 1, "effects": true},
	Quality.ULTRA: {"res": 1.0, "msaa": 2, "shadows": 2, "bloom": true, "ao": true, "mirror": true, "clouds": 0, "grass": 2, "effects": true},
}
# Auto starts as High and takes one more of these each time the picture stays slow.
# No step changes the kind of shadow: every material would compile again and freeze a match on the slowest computers.
const DROPS: Array[Dictionary] = [
	{"clouds": 1, "mirror": false}, {"clouds": 2, "ao": false}, {"res": 0.8}, {"msaa": 0}, {"res": 0.6, "bloom": false, "effects": false, "grass": 0},
]
# Auto draws no more 3D pixels than this. Text and marks always keep the full screen.
const MOST_PIXELS := 2560.0 * 1440.0
# Below this many frames a second for SLOW_SEC, Auto drops a step until the game closes.
const SLOW := 45.0
const SLOW_SEC := 4

var look := 1.0
var invert := false
var fullscreen := false
var labels := true
var hints := true
var ui := 1.0
var sound := 0.8
var music := 0.6
var fps := false
# Off keeps lightning dim everywhere, for eyes that bright flashes hurt.
var flashes := true
var shake := 1.0
# 1 paints the second player orange, which is easier to tell from blue than red is for some eyes.
var colors := 0
var bright := 1.0
# The most frames a second. 0 is no limit.
var limit := 0
var quality := Quality.AUTO
# The part of the screen's width and height that the 3D picture is drawn at.
var res := 1.0
# 0 is none, 1 is 2x, 2 is 4x.
var msaa := 1
# 0 is none, 1 is hard, 2 is soft.
var shadows := 2
var bloom := true
var ao := true
var mirror := true
# 0 is the finest, as in AirView.STEPS.
var clouds := 0
# How far the grass reaches: 0 is near.
var grass := 1
var effects := true
# Spoken orders. Only a desktop has them, see voice/store.gd.
var voice := false

# How many of DROPS Auto has taken.
var dropped := 0
# The last second: frames, and the slowest one in milliseconds.
var rate := 0
var worst := 0
var _time := 0.0
var _frames := 0
var _worst := 0.0
var _slow := 0


func _ready() -> void:
	load_prefs()
	# A phone starts lower. Its screen is small and its chip gets hot.
	if DisplayServer.is_touchscreen_available():
		dropped = 3
	# A browser goes full screen only on a click.
	if OS.has_feature("web"):
		fullscreen = false
	apply_window()
	get_window().size_changed.connect(apply_graphics)


func load_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for key: String in FIRST:
		var value: Variant = cfg.get_value("play", key, FIRST[key])
		# Shadows were once only on or off.
		if key == "shadows" and value is bool:
			value = 2 if value else 0
		value = type_convert(value, typeof(FIRST[key]))
		if LIMITS.has(key):
			value = clamp(value, LIMITS[key][0], LIMITS[key][1])
		set(key, value)
	# A file from before the presets. What it changed is kept.
	if not cfg.has_section_key("play", "quality") and (clouds > 0 or shadows == 0):
		quality = Quality.CUSTOM


func save_prefs() -> void:
	var cfg := ConfigFile.new()
	for key: String in FIRST:
		cfg.set_value("play", key, get(key))
	cfg.save(path)


func reset() -> void:
	for key: String in FIRST:
		set(key, FIRST[key])
	dropped = 0
	save_prefs()
	apply_window()


# Changes one setting, from the menu. A preset sets all of its own, and changing one of those makes the preset Custom.
func choose(key: String, value: Variant) -> void:
	if key == "quality":
		dropped = 0
		if PRESETS.has(value):
			for part: String in PRESETS[value]:
				set(part, PRESETS[value][part])
	elif PRESETS[Quality.HIGH].has(key) and quality != Quality.CUSTOM:
		for part: String in PRESETS[Quality.HIGH]:
			set(part, now(part))
		quality = Quality.CUSTOM
	set(key, value)
	save_prefs()
	if key == "fullscreen":
		apply_window()
	elif key == "ui":
		apply_scale()
	else:
		apply_graphics()


# The value in use. Under Auto that is High, less what a slow machine dropped.
func now(key: String) -> Variant:
	if quality != Quality.AUTO or not PRESETS[Quality.HIGH].has(key):
		return get(key)
	var value: Variant = PRESETS[Quality.HIGH][key]
	for i in dropped:
		value = DROPS[i].get(key, value)
	return value


func apply_window() -> void:
	apply_scale()
	apply_graphics()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


# SkyView sets the bloom, the shade in corners, the brightness and the shadows, beside the light they belong to.
func apply_graphics() -> void:
	Ui.orange = colors == 1
	Engine.max_fps = limit
	var win := get_window()
	var part := float(now("res"))
	if quality == Quality.AUTO:
		part = minf(part, sqrt(MOST_PIXELS / maxf(1.0, float(win.size.x) * win.size.y)))
	win.scaling_3d_scale = part
	win.msaa_3d = int(now("msaa")) as Viewport.MSAA
	var soft := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if int(now("shadows")) == 2 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)


# Every canvas size in the game is in plain pixels. This makes them fit the screen and the player.
func apply_scale() -> void:
	get_window().content_scale_factor = text_scale()


func text_scale() -> float:
	var screen := maxf(1.0, DisplayServer.screen_get_scale())
	if screen > 1.0 or DisplayServer.is_touchscreen_available():
		screen = maxf(screen, 1.5)
	return screen * ui


func _process(delta: float) -> void:
	# A tab in the background stops drawing. That is not a slow machine.
	if delta > 0.5:
		return
	_time += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _time >= 1.0:
		measure(_frames / _time)


# Once a second.
func measure(frames: float) -> void:
	rate = roundi(frames)
	worst = roundi(_worst * 1000.0)
	_time = 0.0
	_frames = 0
	_worst = 0.0
	var goal := SLOW if limit == 0 else minf(SLOW, limit * 0.75)
	_slow = _slow + 1 if frames < goal else 0
	if _slow >= SLOW_SEC and quality == Quality.AUTO and dropped < DROPS.size():
		dropped += 1
		_slow = 0
		apply_graphics()
