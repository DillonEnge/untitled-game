extends Control

# The window: one page per game, one button, and what is going on. Updates.gd does the work.

const EVERY := 30 * 60.0
const INK := Color(0.93, 0.94, 0.95)
const MUTED := Color(0.72, 0.74, 0.78)
const DARK := Color(0.027, 0.027, 0.035)
const PANEL := Color(0.07, 0.08, 0.1)
const ACCENT := Color(0.88, 0.7, 0.42)
const BAD := Color(1.0, 0.42, 0.36)

var _up := Updates.new()
var _game: Dictionary = Updates.GAMES[0]
var _mine := Updates.LAUNCHER.tag + str(ProjectSettings.get_setting("application/config/version")) as String
# The newest release of each program by id, once GitHub has answered.
var _new := {}
var _busy := false
var _asked := false
var _pid := -1
var _button := Button.new()
var _bar := ProgressBar.new()
var _state := Label.new()
var _notes := Label.new()
var _notes_head := Label.new()
var _restart := Button.new()


func _ready() -> void:
	add_child(_up)
	_build()
	if not OS.has_feature("editor") and _moved_in():
		return
	_up.progress.connect(_on_progress)
	_up.tidy(_game)
	if OS.get_cmdline_user_args().has("--once"):
		# For the build check: one look for updates, without anybody there.
		await _check()
		get_tree().quit(0 if _state.text != _up.error else 1)
		return
	_show()
	var clock := Timer.new()
	clock.wait_time = EVERY
	clock.timeout.connect(_check)
	add_child(clock)
	clock.start()
	# A game that was closed may have an update waiting.
	var watch := Timer.new()
	watch.wait_time = 2.0
	watch.timeout.connect(func() -> void:
		if _pid > 0 and not OS.is_process_running(_pid):
			_pid = -1
			_check())
	add_child(watch)
	watch.start()
	_check()


# Started from somewhere else, like the downloads folder, it copies itself to its own folder and goes on from there.
func _moved_in() -> bool:
	var me := OS.get_executable_path().replace("\\", "/")
	if me.to_lower() != _up.launcher().to_lower():
		if _up.settle(me, _mine) and OS.create_process(_up.launcher(), _again()) > 0:
			get_tree().quit()
			return true
		# It works from here too.
		return false
	DirAccess.remove_absolute(me + ".old")
	_up.note_launcher(_mine)
	_up.shortcut()
	return false


func _again() -> PackedStringArray:
	var own := OS.get_cmdline_user_args()
	return PackedStringArray(["--headless"] if DisplayServer.get_name() == "headless" else []) + PackedStringArray([] if own.is_empty() else ["--"]) + own


func _check() -> void:
	if _busy:
		return
	_busy = true
	_show()
	var found: Variant = await _up.releases()
	_busy = false
	_asked = true
	if found == null:
		_show(_up.error)
		return
	for program: Dictionary in Updates.GAMES + [Updates.LAUNCHER]:
		_new[program.id] = Updates.newest(found, program)
	var have := _up.installed(_game)
	# Both players of a match need the same version, so an installed game updates without a question.
	if have != "" and _behind(have):
		await _install()
	else:
		_show()
	await _update_launcher()


func _behind(have: String) -> bool:
	return Updates.newer(_new.get(_game.id, {}).get("tag", ""), have, _game.tag) and _pid < 0


func _install() -> void:
	_busy = true
	_show()
	var worked := await _up.install(_game, _new[_game.id])
	_busy = false
	_show("" if worked else _up.error)


func _update_launcher() -> void:
	var release: Dictionary = _new.get(Updates.LAUNCHER.id, {})
	if OS.has_feature("editor") or _restart.visible or not Updates.newer(release.get("tag", ""), _mine, Updates.LAUNCHER.tag):
		return
	_up.progress.disconnect(_on_progress)
	_restart.visible = await _up.update_launcher(release)
	_up.progress.connect(_on_progress)


func _press() -> void:
	var have := _up.installed(_game)
	if have != "" and not _behind(have):
		_pid = OS.create_process(_up.program(_game, have), [])
		_show("" if _pid > 0 else "The game did not start. Is an antivirus program blocking it?")
	elif _new.get(_game.id, {}).is_empty():
		_check()
	else:
		_install()


func _on_progress(done: int, total: int) -> void:
	_bar.visible = _busy
	_bar.value = 100.0 * done / maxi(total, 1)
	_state.text = "Downloading %s: %d of %d MB" % [_new.get(_game.id, {}).get("tag", ""), done / 1000000, total / 1000000] if done < total else "Checking and unpacking"


# Everything on the page follows from what is installed, what is newest, and what is going on.
func _show(trouble := "") -> void:
	var have := _up.installed(_game)
	var release: Dictionary = _new.get(_game.id, {})
	_bar.visible = false
	_button.disabled = _busy and (_asked or have == "") or _pid > 0
	if _pid > 0:
		_button.text = "Running"
	elif have == "":
		_button.text = "Install" if not release.is_empty() or _busy else "Try again"
	elif _behind(have):
		_button.text = "Update"
	else:
		_button.text = "Play"
	_state.add_theme_color_override("font_color", BAD if trouble != "" else MUTED)
	if trouble != "":
		_state.text = trouble + (" You can play %s." % have if have != "" else "")
	elif _busy:
		_state.text = "Looking for updates" if not _asked else "Getting %s" % release.get("tag", "ready")
	elif have == "":
		_state.text = "Not installed. %d MB to download." % (release.size / 1000000) if not release.is_empty() else "No release yet."
	else:
		_state.text = "%s, up to date" % have if not release.is_empty() else have
	_notes_head.text = "What is new in %s" % release.tag if not release.is_empty() else ""
	_notes.text = release.get("notes", "")


func _build() -> void:
	theme = _look()
	var back := ColorRect.new()
	back.color = DARK
	_fill(back, self)
	var picture := TextureRect.new()
	picture.texture = load(_game.picture)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fill(picture, self)
	picture.anchor_bottom = 0.62
	# The picture runs out into the dark, so that the words below can be read.
	var fade := TextureRect.new()
	var ramp := Gradient.new()
	ramp.set_color(0, Color(DARK, 0.0))
	ramp.set_color(1, DARK)
	var paint := GradientTexture2D.new()
	paint.gradient = ramp
	paint.fill_to = Vector2(0, 1)
	fade.texture = paint
	_fill(fade, self)
	fade.anchor_top = 0.2
	fade.anchor_bottom = 0.62

	var page := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 32 if side in ["left", "right"] else 24)
	_fill(page, self)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	page.add_child(column)

	var top := HBoxContainer.new()
	column.add_child(top)
	var brand := Label.new()
	brand.text = "Engehost Games"
	brand.add_theme_font_override("font", load("res://fonts/BarlowCondensed-SemiBold.woff2"))
	brand.add_theme_font_size_override("font_size", 26)
	brand.add_theme_color_override("font_shadow_color", DARK)
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(brand)
	_restart.text = "Restart to update the launcher"
	_restart.visible = false
	_restart.pressed.connect(func() -> void:
		if OS.create_process(_up.launcher(), _again()) > 0:
			get_tree().quit())
	top.add_child(_restart)

	var room := Control.new()
	room.size_flags_vertical = SIZE_EXPAND_FILL
	room.size_flags_stretch_ratio = 1.5
	column.add_child(room)
	var title := Label.new()
	title.text = _game.name
	title.add_theme_font_override("font", load("res://fonts/BarlowCondensed-SemiBold.woff2"))
	title.add_theme_font_size_override("font_size", 64)
	column.add_child(title)
	var about := Label.new()
	about.text = _game.about
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(about)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	_button.custom_minimum_size = Vector2(200, 56)
	_button.add_theme_font_size_override("font_size", 24)
	_button.pressed.connect(_press)
	row.add_child(_button)
	var going := VBoxContainer.new()
	going.alignment = BoxContainer.ALIGNMENT_CENTER
	going.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(going)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	going.add_child(_state)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	going.add_child(_bar)

	_notes_head.add_theme_font_override("font", load("res://fonts/Barlow-SemiBold.woff2"))
	column.add_child(_notes_head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.size_flags_horizontal = SIZE_EXPAND_FILL
	_notes.add_theme_color_override("font_color", MUTED)
	scroll.add_child(_notes)
	_button.grab_focus()


func _fill(what: Control, on: Control) -> void:
	on.add_child(what)
	what.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	what.mouse_filter = MOUSE_FILTER_PASS


func _look() -> Theme:
	var look := Theme.new()
	look.default_font = load("res://fonts/Barlow-Regular.woff2")
	look.default_font_size = 18
	look.set_color("font_color", "Label", INK)
	look.set_font("font", "Button", load("res://fonts/Barlow-SemiBold.woff2"))
	var fills := {"normal": ACCENT, "hover": ACCENT.lightened(0.2), "pressed": ACCENT.darkened(0.15), "disabled": Color(0.2, 0.21, 0.25)}
	for state: String in fills:
		look.set_stylebox(state, "Button", _box(fills[state]))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		look.set_color(state, "Button", DARK)
	look.set_color("font_disabled_color", "Button", MUTED)
	var ring := _box(Color.TRANSPARENT)
	ring.set_border_width_all(2)
	ring.border_color = INK
	ring.set_expand_margin_all(3)
	look.set_stylebox("focus", "Button", ring)
	look.set_stylebox("background", "ProgressBar", _box(PANEL, 0))
	look.set_stylebox("fill", "ProgressBar", _box(ACCENT, 0))
	return look


func _box(fill: Color, inside := 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(6)
	box.content_margin_left = inside
	box.content_margin_right = inside
	box.content_margin_top = inside * 0.5
	box.content_margin_bottom = inside * 0.5
	return box
