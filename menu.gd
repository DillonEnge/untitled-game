extends CanvasLayer

# Finding a match, the settings sheet, and the end of a match.

const HELLO := "You are playing alone. Play the bot, host a room, or join one with its code."
const CONTROLS := [
	["Table", ""],
	["Click, drag a box", "select"],
	["Double-click", "select all of that kind"],
	["Right-click", "move, attack, get in, mine, build, haul, boil a pond"],
	["Shift + right-click", "do it after the last order"],
	["Q-T, A-G, Z-B", "the buttons on screen, where they lie"],
	["A", "the forge, with nothing selected"],
	["I or .", "select the next idle worker"],
	["W", "make a squad, or set the MLRS to airburst"],
	["U", "deploy the MLRS or pack it up"],
	["G", "get out"],
	["Q", "select all fighters"],
	["Shift or Ctrl + 1-9", "save a group, 1-9 recalls it"],
	["H", "hold"],
	["E", "step into a soldier"],
	["B  C  G  T", "bridge, pipe, MLRS, trench"],
	["Delete", "take back the trench plan at the pointer"],
	["Z  X  C  V", "worker, soldier, humvee, arms at the forge"],
	["R", "rally point"],
	["Wheel", "zoom"],
	["Hold F", "look closer at the pointer"],
	["Arrows, middle drag", "look around"],
	["Space, then E", "look at the last alert, step into the nearest soldier there"],
	["Shift + click a plan", "send the nearest idle worker to build it"],
	["On foot", ""],
	["WASD, mouse", "walk, aim, fire"],
	["Hold Shift, right mouse", "zoom the aim"],
	["F  R", "gather, deliver"],
	["E", "get in or out of a humvee or MLRS"],
	["U", "deploy the MLRS or pack it up"],
	["G", "call or free a squad"],
	["X", "squad: go, attack or blow up what you look at"],
	["1-9", "pick a saved group for X"],
	["C", "plant a charge, or change places in a humvee"],
	["Q", "hop to the soldier you look at"],
	["Hold Q", "return to the table"],
	["Hold Tab", "talk to your units, on Windows, see Sound"],
	["Both", ""],
	["V", "ping"],
	["N  K  L", "nod, shake, laugh"],
	["Esc", "cancel, clear, menu"],
]

# SOLO plays alone and may host or join. CONNECTING waits for a room, with Host and Join still up in case it never answers.
# ROOM shares a match. OVER waits for New match.
enum Lobby { SOLO, CONNECTING, ROOM, OVER }

var settings_open := false

var _root: Control
var _lobby: PanelContainer
var _line: Label
var _email: LineEdit
var _password: LineEdit
var _login_row: HBoxContainer
var _code: LineEdit
var _host: Button
var _join: Button
var _copy: Button
var _bot: Button
var _levels: HBoxContainer
var _end: PanelContainer
var _result: Label
var _again: Button
var _dim: ColorRect
var _sheet: PanelContainer
var _scroll: ScrollContainer
# The lists of the sheet by name, the one being filled or shown, and the buttons that show them.
var _pages := {}
var _list: VBoxContainer
var _tabs := {}
var _leave: Button
var _resign: Button
# The first click on Resign only asks.
var _sure := false
var _picks := {}
var _sliders := {}
var _checks := {}
# The voice node, and its part of the sheet. Null where there is none.
var _voice: Node
var _voice_line: Label
var _voice_get: Button
var _voice_drop: Button
var _voice_got := 0
var _lobby_state := Lobby.SOLO
var _note := ""
var _me := 0
# What the clock last showed. The match is gone by the time its end is told.
var _time_left := Rules.MATCH_SEC


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.theme = Ui.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_lobby()
	_build_end()
	_build_sheet()
	_build_voice()
	_show_page("Game")
	Session.disconnected.connect(_disconnected)
	_refresh()


# The web build has no voice folder, and nothing else in the game knows of it.
func _build_voice() -> void:
	if not ResourceLoader.exists("res://voice/voice.gd"):
		return
	var script: GDScript = load("res://voice/voice.gd")
	if not script.offered():
		return
	_voice = script.new()
	_voice.name = "Voice"
	get_parent().add_child.call_deferred(_voice)
	_voice.store.progress.connect(func(done: int, _total: int) -> void: _voice_got = done)
	_list = _pages["Sound"]
	_check("voice", "Spoken orders: hold Tab and talk")
	_voice_line = Ui.label(_list, "", Ui.MUTED, 13)
	_voice_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_voice_line.custom_minimum_size.x = 250
	var row := Ui.row(_list)
	_voice_get = Ui.button(row, "", _fetch_voice)
	_voice_drop = Ui.button(row, "Delete from disk", _drop_voice)


func _fetch_voice() -> void:
	var store: Node = _voice.store
	if store.busy:
		store.stop()
		return
	if await store.fetch():
		_set_pref("voice", true)


func _drop_voice() -> void:
	_set_pref("voice", false)
	_voice.engine.stop()
	_voice.store.remove()


func _tell_voice() -> void:
	var store: Node = _voice.store
	var ready: bool = store.whole()
	_checks["voice"].disabled = not ready
	_voice_get.visible = not ready
	_voice_drop.visible = ready
	_voice_get.text = "Stop" if store.busy else "Download %.1f GB" % (store.total() / 1e9)
	if store.busy:
		_voice_line.text = "Downloading: %.2f of %.1f GB" % [_voice_got / 1e9, store.total() / 1e9]
	elif store.error != "" or _voice.engine.error != "":
		_voice_line.text = store.error if store.error != "" else _voice.engine.error
	elif not ready:
		_voice_line.text = "Speak your orders. It runs on this computer and nothing you say leaves it. It needs a download first, and a graphics card with 6 GB or more."
	else:
		_voice_line.text = "The microphone is open while you sit at the table, and only what you say with the key held is read." if Prefs.voice else ""


func over() -> bool:
	return _lobby_state == Lobby.OVER


func _build_lobby() -> void:
	_lobby = Ui.panel()
	_root.add_child(_lobby)
	var box := VBoxContainer.new()
	_lobby.add_child(box)
	Ui.label(box, "PLAY", Ui.ACCENT, Ui.SMALL)
	_line = Ui.label(box, "", Ui.MUTED, 13)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = 250
	if AuthFlag.on():
		_login_row = Ui.row(box)
		_email = _field(_login_row, "Email")
		_password = _field(_login_row, "Password")
		_password.secret = true
		Ui.button(_login_row, "Log in", _login)
	_bot = Ui.button(box, "Play the bot", _play_bot)
	_levels = Ui.row(box)
	var group := ButtonGroup.new()
	for i in Bot.LEVELS.size():
		var level := Ui.button(_levels, Bot.LEVELS[i].name, func() -> void: Bot.level = i)
		level.toggle_mode = true
		level.button_group = group
		level.set_pressed_no_signal(i == Bot.level)
		level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := Ui.row(box)
	_code = _field(row, "Room code")
	_code.text_submitted.connect(func(_text: String) -> void: _join_match())
	_join = Ui.button(row, "Join", _join_match)
	_host = Ui.button(row, "Host", _host_match)
	_copy = Ui.button(row, "Copy room code", _copy_room)


func _field(parent: Node, placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.custom_minimum_size = Vector2(90, 32)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func _build_end() -> void:
	_end = Ui.panel()
	_root.add_child(_end)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_end.add_child(box)
	_result = Ui.label(box, "", Ui.INK, 24)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_again = Ui.button(box, "New match", _new_match)


func _build_sheet() -> void:
	# Dims the match and keeps clicks off it. The match itself goes on.
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.5)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.add_to_group("ui")
	_dim.visible = false
	_root.add_child(_dim)
	_sheet = Ui.panel()
	_sheet.add_theme_stylebox_override("panel", Ui.box(Color(Ui.PANEL, 1.0), 8, 16, 12, Ui.LINE))
	_dim.add_child(_sheet)
	var form := VBoxContainer.new()
	_sheet.add_child(form)
	var tabs := Ui.row(form)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form.add_child(_scroll)
	# Every page is there at once and only one shows, so the sheet keeps the width of the widest.
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pages)
	for page: String in ["Game", "Graphics", "Sound", "Controls"]:
		var button := Ui.button(tabs, page, _show_page.bind(page))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs[page] = button
		_pages[page] = VBoxContainer.new()
		pages.add_child(_pages[page])
	_list = _pages["Game"]
	_resign = Ui.button(_list, "Resign", _give_up)
	_leave = Ui.button(_list, "Leave match", _leave_match)
	_slider("ui", "Interface size")
	_check("labels", "Names on the board")
	_check("hints", "Control hints")
	_pick("colors", "Player colors", {0: "Blue and red", 1: "Blue and orange"})
	_slider("shake", "Screen shake")
	_check("flashes", "Bright lightning")
	_list = _pages["Graphics"]
	_pick("quality", "Quality", {Prefs.Quality.AUTO: "Auto", Prefs.Quality.LOW: "Low", Prefs.Quality.MEDIUM: "Medium", Prefs.Quality.HIGH: "High", Prefs.Quality.ULTRA: "Ultra", Prefs.Quality.CUSTOM: "Custom"})
	_check("fullscreen", "Fullscreen")
	_pick("limit", "Frame limit", {0: "None", 30: "30", 60: "60", 120: "120"})
	_check("fps", "Show frame rate")
	_slider("bright", "Brightness")
	_slider("res", "3D resolution")
	_pick("msaa", "Edge smoothing", {0: "Off", 1: "2x", 2: "4x"})
	_pick("shadows", "Shadows", {0: "Off", 1: "Hard", 2: "Soft"})
	_check("ao", "Shade in corners")
	_check("bloom", "Bloom")
	_check("mirror", "Reflections")
	_pick("clouds", "Cloud detail", {2: "Light", 1: "Medium", 0: "Fine"})
	_pick("grass", "Grass", {0: "Near", 1: "Normal", 2: "Far"})
	_check("effects", "All smoke and sparks")
	_list = _pages["Sound"]
	_slider("sound", "Battle and signals")
	_slider("music", "Room sounds")
	_list = _pages["Controls"]
	_slider("look", "Look speed")
	_check("invert", "Invert look")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	_list.add_child(grid)
	for row: Array in CONTROLS:
		Ui.label(grid, row[0], Ui.ACCENT if row[1] == "" else Ui.INK, 13)
		Ui.label(grid, row[1], Ui.MUTED, 13)
	var foot := Ui.row(form)
	for button: Button in [Ui.button(foot, "Reset settings", _reset), Ui.button(foot, "Back to the match", toggle)]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show_page("Game")


func _show_page(page: String) -> void:
	for other: String in _pages:
		_pages[other].visible = other == page
		_tabs[other].set_pressed_no_signal(other == page)
	_list = _pages[page]
	_scroll.scroll_vertical = 0


func _slider(key: String, text: String) -> void:
	var row := Ui.row(_list)
	Ui.label(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slider := HSlider.new()
	slider.min_value = Prefs.LIMITS[key][0]
	slider.max_value = Prefs.LIMITS[key][1]
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(170, 32)
	row.add_child(slider)
	_sliders[key] = slider
	# The size changes when the drag ends: the slider would move away from under the pointer.
	if key == "ui":
		slider.drag_ended.connect(func(_changed: bool) -> void: _set_pref(key, slider.value))
	else:
		slider.value_changed.connect(func(value: float) -> void: _set_pref(key, value))


func _check(key: String, text: String) -> void:
	var check := CheckButton.new()
	check.text = text
	check.custom_minimum_size.y = 32
	check.focus_mode = Control.FOCUS_NONE
	_list.add_child(check)
	_checks[key] = check
	check.toggled.connect(func(on: bool) -> void: _set_pref(key, on))


# One of a few choices, in the order of the list. Each value is the option's id.
func _pick(key: String, text: String, choices: Dictionary) -> void:
	var row := Ui.row(_list)
	Ui.label(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(170, 32)
	pick.focus_mode = Control.FOCUS_NONE
	for value: int in choices:
		pick.add_item(choices[value], value)
	row.add_child(pick)
	_picks[key] = pick
	pick.item_selected.connect(func(i: int) -> void: _set_pref(key, pick.get_item_id(i)))


func _set_pref(key: String, value: Variant) -> void:
	Prefs.choose(key, value)
	_sync_settings()


func _sync_settings() -> void:
	for key: String in _sliders:
		_sliders[key].set_value_no_signal(Prefs.now(key))
	for key: String in _checks:
		_checks[key].set_pressed_no_signal(Prefs.now(key))
	for key: String in _picks:
		_picks[key].select(_picks[key].get_item_index(Prefs.now(key)))


func _reset() -> void:
	Prefs.reset()
	_sync_settings()


func toggle() -> void:
	_sure = false
	settings_open = not settings_open
	_dim.visible = settings_open
	if settings_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# A browser leaves full screen on its own Esc.
		if OS.has_feature("web"):
			Prefs.fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		_sync_settings()
	else:
		get_node("../MacroRig").call("grab_mouse")


# Esc goes back one step: the sheet, then a plan being placed, then the selection. With nothing left it opens the sheet.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo or key.physical_keycode != KEY_ESCAPE:
		return
	if settings_open:
		toggle()
		return
	var me := Ui.me()
	# During the flight Esc calls it off, and the match reads that key itself.
	if me != null and me.mode == Commander.Mode.POSSESSING:
		return
	if not (get_node("../Orders") as Orders).back():
		toggle()


func _login() -> void:
	_note = "Logging in..."
	var ok := await AuthMe.log_in(_email.text, _password.text)
	_password.text = ""
	_note = "Logged in as " + AuthMe.email if ok else AuthMe.last_error
	_refresh()


func _host_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_note = "Log in first."
		return
	_change_lobby(Lobby.CONNECTING, "Opening room...")
	Session.open()


func _join_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_note = "Log in first."
		return
	var code := _code.text.strip_edges()
	if code == "":
		_note = "Enter a room code."
		return
	_change_lobby(Lobby.CONNECTING, "Joining...")
	Session.join(code)


func _copy_room() -> void:
	DisplayServer.clipboard_set(Session.room)
	_note = "Room code copied."


# A new match, so the bot starts even. Bot takes the other seat once the match runs.
func _play_bot() -> void:
	Bot.on = true
	_change_lobby(Lobby.SOLO)
	Session.start()


# The match ends here for both, and the other side wins.
func _give_up() -> void:
	if not _sure:
		_sure = true
		return
	Simulated.send_command(Ui.me().resign)
	toggle()


func _leave_match() -> void:
	if Bot.on:
		Bot.on = false
		_new_match()
		toggle()
		return
	# The room closes a moment later, and _process() then goes back to SOLO with this note.
	_note = "Left the match. Host or join again."
	Session.leave()
	toggle()


func _new_match() -> void:
	_change_lobby(Lobby.SOLO)
	Session.start()


func _disconnected(reason: Session.Reason, message: String) -> void:
	if reason == Session.Reason.LEFT:
		return
	if reason == Session.Reason.ENDED and MatchDirector.winner != 0:
		var won := MatchDirector.winner == _me
		var draw := MatchDirector.winner == MatchDirector.DRAW
		if draw:
			_result.text = "Draw. Time is up, and both hearts are as strong."
		elif MatchDirector.resigned:
			_result.text = "You win. The other player resigned." if won else "You lose. You resigned."
		elif _time_left < 1.0:
			_result.text = "You win. Time is up, and your heart is stronger." if won else "You lose. Time is up, and the enemy heart is stronger."
		else:
			_result.text = "You win. The enemy heart is destroyed." if won else "You lose. Your heart is destroyed."
		_result.add_theme_color_override("font_color", Ui.INK if draw else Ui.GOOD if won else Ui.BAD)
		_change_lobby(Lobby.OVER)
		if settings_open:
			toggle()
		return
	_change_lobby(Lobby.SOLO, message if message != "" else "Disconnected: %s." % str(Session.Reason.find_key(reason)).to_lower().replace("_", " "))
	Session.start()


# The only place the lobby state changes.
func _change_lobby(next: Lobby, note := "") -> void:
	_lobby_state = next
	_note = note
	_refresh()


func _refresh() -> void:
	var ready := not AuthFlag.on() or AuthMe.logged_in()
	var in_room := _lobby_state == Lobby.ROOM
	var idle := _lobby_state == Lobby.SOLO or _lobby_state == Lobby.CONNECTING
	var alone := Simulated.find_all(Commander).size() < 2
	_host.disabled = not ready
	_join.disabled = not ready
	# With both players in, only the match is left on screen. The room code and Leave are in the menu.
	_lobby.visible = alone and (idle or in_room) and not Bot.on
	_end.visible = _lobby_state == Lobby.OVER
	_again.visible = _lobby_state == Lobby.OVER
	_leave.visible = in_room or Bot.on
	_resign.visible = not alone and Ui.me() != null
	_resign.text = "Resign? Click again to give up" if _sure else "Resign"
	_copy.visible = in_room
	_host.visible = idle
	_bot.visible = idle
	_levels.visible = idle
	_join.visible = idle
	_code.visible = idle
	if _login_row:
		_login_row.visible = idle and not AuthMe.logged_in()
	if in_room:
		_line.text = "Room %s. Give this code to the other player." % Session.room
		_leave.text = "Leave match (room %s)" % Session.room
	else:
		_line.text = HELLO
		_leave.text = "Leave the match against the bot"
	if _note != "":
		_line.text = _note if idle else _line.text + "\n" + _note
	# A phone needs the room, and the two buttons say the same.
	_line.visible = in_room or _note != "" or _root.size.y > 500.0


func _process(_delta: float) -> void:
	var in_room := Session.room != ""
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		_time_left = director.time_left
	match _lobby_state:
		Lobby.SOLO, Lobby.CONNECTING:
			if in_room:
				_change_lobby(Lobby.ROOM)
		Lobby.ROOM:
			if not in_room:
				_change_lobby(Lobby.SOLO, _note)
	_refresh()
	var player := int(get_node("/root/Purr").status.get("player", 0))
	if player != 0:
		_me = player
	if _voice != null and settings_open:
		_tell_voice()
	_place()


func _place() -> void:
	var view := _root.size
	# Not while a soldier is played: the panel is for the table.
	var me := Ui.me()
	_lobby.visible = _lobby.visible and (me == null or me.mode == Commander.Mode.TABLE)
	_lobby.size = Vector2.ZERO
	_lobby.position = Vector2(view.x - _lobby.size.x - Ui.EDGE, 58.0)
	_end.size = Vector2.ZERO
	_end.position = (view - _end.size) * 0.5
	# The title and buttons around the scrolling list always stay on screen.
	var around := _sheet.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var list := Vector2.ZERO
	for page: Control in _pages.values():
		list.x = maxf(list.x, page.get_combined_minimum_size().x)
	list.y = _list.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(minf(list.x + 14.0, view.x - 60.0), clampf(view.y - around - Ui.EDGE * 2.0, 0.0, list.y))
	_sheet.size = Vector2.ZERO
	_sheet.position = (view - _sheet.size) * 0.5
