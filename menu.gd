extends CanvasLayer

const PROMPT := "Host a match, or paste a room code and Join."
const INK := Color(0.93, 0.94, 0.95)
const MUTED := Color(0.72, 0.74, 0.78)
const PANEL := Color(0.07, 0.08, 0.1, 0.92)
const LINE := Color(1, 1, 1, 0.12)
const ACCENT := Color(0.78, 0.62, 0.38)

# SOLO plays alone and may host or join. CONNECTING waits for a room, with Host and Join still up in case it never answers.
# ROOM shares a match. OVER waits for New match.
enum Lobby { SOLO, CONNECTING, ROOM, OVER }

var settings_open := false

var _line: Label
var _help: Label
var _status: Label
var _email: LineEdit
var _password: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button
var _copy: Button
var _leave: Button
var _again: Button
var _settings: Button
var _cross: Label
var _forge: PanelContainer
var _forge_line: Label
var _lobby: PanelContainer
var _sheet: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _look: HSlider
var _ui: HSlider
var _invert: CheckButton
var _full: CheckButton
var _labels: CheckButton
var _hints: CheckButton
var _lobby_state := Lobby.SOLO
var _note := ""
var _me := 0
var _scale := 1.0


func _ready() -> void:
	layer = 10
	_scale = Prefs.text_scale()
	_build()
	Session.disconnected.connect(_disconnected)
	_refresh()
	get_viewport().size_changed.connect(_place)


func covers(at: Vector2) -> bool:
	if settings_open:
		return true
	for node in [_lobby, _settings, _again, _forge]:
		var control := node as Control
		if control != null and control.visible and control.get_global_rect().has_point(at):
			return true
	return false


func _build() -> void:
	_lobby = _panel()
	add_child(_lobby)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(6 * _scale))
	_lobby.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(8 * _scale))
	box.add_child(row)
	var title := Label.new()
	title.text = "OIL AND IRON"
	title.add_theme_color_override("font_color", ACCENT)
	row.add_child(title)
	_line = Label.new()
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# On a narrow screen this gives way first, so Settings is never pushed off the edge.
	_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line.add_theme_color_override("font_color", MUTED)
	row.add_child(_line)
	_status = Label.new()
	_status.add_theme_color_override("font_color", INK)
	row.add_child(_status)
	_settings = _button(row, "Settings", _toggle_settings)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", int(8 * _scale))
	box.add_child(actions)
	if AuthFlag.on():
		_email = _field("Email")
		_email.custom_minimum_size.x = 160 * _scale
		actions.add_child(_email)
		_password = _field("Password")
		_password.secret = true
		_password.custom_minimum_size.x = 140 * _scale
		actions.add_child(_password)
		_button(actions, "Log in", _login)
	_code = _field("Room code")
	_code.custom_minimum_size.x = 140 * _scale
	actions.add_child(_code)
	_host = _button(actions, "Host", _host_match)
	_join = _button(actions, "Join", _join_match)
	_copy = _button(actions, "Copy room code", _copy_room)
	_leave = _button(actions, "Leave match", _leave_match)

	_again = Button.new()
	_again.text = "New match"
	_again.visible = false
	_again.focus_mode = Control.FOCUS_NONE
	_again.pressed.connect(_new_match)
	add_child(_again)

	_help = Label.new()
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_color_override("font_color", MUTED)
	add_child(_help)

	_forge = _panel()
	_forge.visible = false
	add_child(_forge)
	var forge_box := VBoxContainer.new()
	forge_box.add_theme_constant_override("separation", int(6 * _scale))
	_forge.add_child(forge_box)
	var forge_title := Label.new()
	forge_title.text = "FORGE"
	forge_title.add_theme_color_override("font_color", ACCENT)
	forge_box.add_child(forge_title)
	_forge_line = Label.new()
	_forge_line.add_theme_color_override("font_color", MUTED)
	forge_box.add_child(_forge_line)
	var forge_row := HBoxContainer.new()
	forge_row.add_theme_constant_override("separation", int(8 * _scale))
	forge_box.add_child(forge_row)
	_button(forge_row, "Worker", _order_unit.bind("W"))
	_button(forge_row, "Soldier", _order_unit.bind("S"))
	_button(forge_row, "Humvee", _order_unit.bind("H"))
	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override("separation", int(8 * _scale))
	forge_box.add_child(rank_row)
	_button(rank_row, "Bridge", _order_haul.bind("B"))
	_button(rank_row, "Pipe", _order_haul.bind("P"))
	_button(rank_row, "Mortar", _order_haul.bind("M"))
	_button(rank_row, "Trench", _order_haul.bind("T"))

	_cross = Label.new()
	_cross.text = "+"
	_cross.add_theme_color_override("font_color", INK)
	_cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_cross)

	_sheet = _panel()
	# On a short screen it covers the top bar, so nothing may show through.
	(_sheet.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 1.0
	_sheet.visible = false
	add_child(_sheet)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", int(8 * _scale))
	_sheet.add_child(form)
	var head := Label.new()
	head.text = "SETTINGS"
	head.add_theme_color_override("font_color", ACCENT)
	form.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(8 * _scale))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_look = _slider(_list, "Look speed", 0.4, 2.5, Prefs.look)
	_ui = _slider(_list, "Interface size", 0.8, 1.6, Prefs.ui)
	_invert = _check(_list, "Invert look", Prefs.invert)
	_full = _check(_list, "Fullscreen", Prefs.fullscreen)
	_full.visible = not OS.has_feature("web")
	_labels = _check(_list, "Board labels", Prefs.labels)
	_hints = _check(_list, "Control hints", Prefs.hints)
	_look.value_changed.connect(func(v: float) -> void: _set_look(v))
	_ui.value_changed.connect(func(v: float) -> void: _set_ui(v))
	_invert.toggled.connect(func(on: bool) -> void: _set_flag("invert", on))
	_full.toggled.connect(func(on: bool) -> void: _set_full(on))
	_labels.toggled.connect(func(on: bool) -> void: _set_flag("labels", on))
	_hints.toggled.connect(func(on: bool) -> void: _set_flag("hints", on))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(8 * _scale))
	form.add_child(foot)
	for button: Button in [_button(foot, "Reset", _reset), _button(foot, "Close", _toggle_settings)]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paint(self)
	_place()


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(8 * _scale))
	style.content_margin_left = 14 * _scale
	style.content_margin_right = 14 * _scale
	style.content_margin_top = 12 * _scale
	style.content_margin_bottom = 12 * _scale
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _field(placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	return field


func _button(box: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button


func _slider(box: Control, text: String, low: float, high: float, value: float) -> HSlider:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", MUTED)
	box.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(240 * _scale, 24 * _scale)
	box.add_child(slider)
	return slider


func _check(box: Control, text: String, on: bool) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = on
	check.focus_mode = Control.FOCUS_NONE
	box.add_child(check)
	return check


func _paint(node: Node) -> void:
	if node is Control:
		var control := node as Control
		control.add_theme_font_size_override("font_size", int(16 * _scale))
		control.add_theme_color_override("font_color", INK)
		if control is Button or control is LineEdit:
			control.custom_minimum_size.y = 32 * _scale
		if control is Button:
			_paint_button(control as Button)
		if control is LineEdit:
			_paint_field(control as LineEdit)
	for child in node.get_children():
		_paint(child)
	_cross.add_theme_font_size_override("font_size", int(22 * _scale))


func _paint_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.16, 0.17, 0.2) if state == "normal" else Color(0.22, 0.23, 0.27)
		if state == "pressed":
			style.bg_color = Color(0.28, 0.24, 0.18)
		if state == "disabled":
			style.bg_color = Color(0.12, 0.12, 0.14)
		style.set_corner_radius_all(int(6 * _scale))
		style.content_margin_left = 10 * _scale
		style.content_margin_right = 10 * _scale
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", MUTED)


func _paint_field(field: LineEdit) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.045, 0.055)
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(6 * _scale))
	style.content_margin_left = 8 * _scale
	style.content_margin_right = 8 * _scale
	field.add_theme_stylebox_override("normal", style)
	field.add_theme_stylebox_override("focus", style)
	field.add_theme_color_override("font_color", INK)
	field.add_theme_color_override("font_placeholder_color", MUTED)


func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	_lobby.position = Vector2(12, 12) * _scale
	_lobby.size.x = view.x - 24 * _scale
	_again.position = Vector2(view.x * 0.5 - 70 * _scale, view.y * 0.5)
	_again.size = Vector2(140 * _scale, 36 * _scale)
	_cross.position = view * 0.5 - Vector2(12, 14) * _scale
	_cross.size = Vector2(24, 28) * _scale
	_sheet.position = Vector2(view.x - 300 * _scale, _lobby.position.y + _lobby.size.y + 8 * _scale)
	_help.position = Vector2(12 * _scale, view.y - 56 * _scale)
	_help.size = Vector2(view.x - 24 * _scale, 48 * _scale)


func _toggle_settings() -> void:
	settings_open = not settings_open
	_sheet.visible = settings_open
	if settings_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_sync_settings()


func _sync_settings() -> void:
	_look.set_value_no_signal(Prefs.look)
	_ui.set_value_no_signal(Prefs.ui)
	_invert.set_pressed_no_signal(Prefs.invert)
	_full.set_pressed_no_signal(Prefs.fullscreen)
	_labels.set_pressed_no_signal(Prefs.labels)
	_hints.set_pressed_no_signal(Prefs.hints)


func _set_look(value: float) -> void:
	Prefs.look = value
	Prefs.save_prefs()


func _set_ui(value: float) -> void:
	Prefs.ui = value
	Prefs.save_prefs()
	_scale = Prefs.text_scale()
	_paint(self)
	_place()


func _set_flag(key: String, on: bool) -> void:
	Prefs.set(key, on)
	Prefs.save_prefs()


func _set_full(on: bool) -> void:
	Prefs.fullscreen = on
	Prefs.save_prefs()
	Prefs.apply_window()


func _reset() -> void:
	Prefs.reset()
	_scale = Prefs.text_scale()
	_sync_settings()
	_paint(self)
	_place()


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


func _leave_match() -> void:
	# The room closes a moment later, and _process() then goes back to SOLO with this note.
	_note = "Left the match. Host or join again."
	Session.leave()


func _new_match() -> void:
	_change_lobby(Lobby.SOLO)
	Session.start()


func _disconnected(reason: Session.Reason, message: String) -> void:
	if reason == Session.Reason.LEFT:
		return
	if reason == Session.Reason.ENDED and MatchDirector.winner != 0:
		_change_lobby(Lobby.OVER, "You win. The enemy heart is destroyed." if MatchDirector.winner == _me else "You lose. Your heart is destroyed.")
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
	_host.disabled = not ready
	_join.disabled = not ready
	var in_room := _lobby_state == Lobby.ROOM
	var idle := _lobby_state == Lobby.SOLO or _lobby_state == Lobby.CONNECTING
	_again.visible = _lobby_state == Lobby.OVER
	_copy.visible = in_room
	_leave.visible = in_room
	_host.visible = idle
	_join.visible = idle
	_code.visible = idle
	if _email:
		_email.visible = idle
		_password.visible = idle


func _process(_delta: float) -> void:
	var in_room := Session.room != ""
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
	if _lobby_state == Lobby.ROOM:
		var text := "Room %s\n" % Session.room
		if Simulated.find_all(Commander).size() < 2:
			text += "Give this code to the other player."
		else:
			text += "Opponent joined."
		_line.text = text if _note == "" else text + "\n" + _note
	else:
		_line.text = PROMPT if _note == "" else _note
	_status.text = _match_status()
	_help.text = _play_help()
	_help.visible = Prefs.hints and not settings_open
	_refresh_forge()
	var touch := _touching()
	var view := get_viewport().get_visible_rect().size
	_help.position.x = (150 if touch else 12) * _scale
	_help.size.x = view.x - _help.position.x - (270 if touch else 12) * _scale
	_place_sheet()


func _place_sheet() -> void:
	var view := get_viewport().get_visible_rect().size
	var edge := 12 * _scale
	var top := _lobby.position.y + _lobby.size.y + 8 * _scale
	# The title and buttons around the scrolling list always stay on screen. A short screen gives the sheet the full height.
	var around := _sheet.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var list := _list.get_combined_minimum_size().y
	if top + around + list + edge > view.y:
		top = edge
	_scroll.custom_minimum_size = Vector2(250 * _scale, clampf(view.y - top - around - edge, 0.0, list))
	_sheet.size = Vector2.ZERO
	_sheet.position = Vector2(maxf(edge, view.x - _sheet.size.x - edge), top)


func _refresh_forge() -> void:
	var commander: Commander = null
	for c: Commander in Simulated.find_all(Commander):
		if c.is_owner:
			commander = c
	var show := commander != null and commander.mode == Commander.Mode.TABLE and not settings_open
	_forge.visible = show
	if not show:
		return
	var metal := 0
	var oil := 0
	var fuel := 0
	var queued := ""
	var rank := "BPMT"
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		metal = int(director.metal_bank.get(commander.slot, 0))
		oil = int(director.oil_bank.get(commander.slot, 0))
		fuel = int(director.fuel_bank.get(commander.slot, 0))
		queued = str(director.forge_queue.get(commander.slot, ""))
		rank = director.haul_order(commander.slot)
	var names := ""
	for i in queued.length():
		var kind := queued.substr(i, 1)
		names += "Worker" if kind == "W" else ("Humvee" if kind == "H" else "Soldier")
		if i + 1 < queued.length():
			names += ", "
	if names == "":
		names = "empty"
	_forge_line.text = "Bank metal %d  oil %d  fuel %d\nQueue %s\nHaul %s" % [metal, oil, fuel, names, rank]
	var view := get_viewport().get_visible_rect().size
	_forge.position = Vector2(12 * _scale, _lobby.position.y + _lobby.size.y + 8 * _scale)
	_forge.size = Vector2.ZERO
	if _forge.position.y + _forge.size.y > view.y - 48 * _scale:
		_forge.position.y = maxf(8 * _scale, view.y - _forge.size.y - 48 * _scale)


func _order_unit(kind: String) -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			Simulated.send_command(commander.order_unit, [kind])


func _order_haul(kind: String) -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			Simulated.send_command(commander.order_haul, [kind])


func _match_status() -> String:
	var slot := 0
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			slot = commander.slot
	var yours := -1
	var theirs := -1
	var your_glass := 0
	var their_glass := 0
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot:
			yours = heart.hp
			your_glass = heart.glass_hp
		else:
			theirs = heart.hp
			their_glass = heart.glass_hp
	if yours < 0:
		return ""
	var weather := "Clear"
	for rules: Rules in Simulated.find_all(Rules):
		weather = str(Rules.Weather.find_key(rules.weather)).capitalize()
	var carry := ""
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner and commander.mode == Commander.Mode.POSSESSED:
			carry = "   Metal %d  Oil %d" % [commander.carry_metal, commander.carry_oil]
	if your_glass > 0 or their_glass > 0:
		return "Heart %d/%d    Enemy %d/%d    %s%s" % [yours, your_glass, theirs, their_glass, weather, carry]
	return "Heart %d    Enemy %d    %s%s" % [yours, theirs, weather, carry]


func _play_help() -> String:
	_cross.visible = false
	if settings_open:
		return ""
	if _lobby_state == Lobby.OVER:
		return "The match is over."
	var commander: Commander = null
	for c: Commander in Simulated.find_all(Commander):
		if c.is_owner:
			commander = c
	if commander == null:
		return "Waiting for the match to start."
	match commander.mode:
		Commander.Mode.SPECTATING:
			return "Your soldier died. You can act again in %.1fs." % commander.spectator_left
		Commander.Mode.POSSESSING:
			return "Possessing. %s goes back." % ("Back" if _touching() else "Esc")
		Commander.Mode.LEAVING:
			return "Returning to the table."
		Commander.Mode.POSSESSED:
			_cross.visible = true
			if commander.leave_blocked > 0.0:
				return "No clear view of your head."
			if _touching():
				return "Left stick moves. Drag the right side to aim. Fire, Gather, Deliver, Hop. Look up at your head and Hop to leave."
			return "WASD move. Mouse looks. F gather. R deliver. Hold click to fire. Q hop. Look up at your head and press Q to leave."
	if _touching():
		if get_parent().get_node("TouchPad").held["bridge"]:
			return "Tap the oil river to place the bridge."
		if get_parent().get_node("TouchPad").held["pipe"]:
			return "Tap your river bank to place the pipe."
		if commander.aiming:
			return "Move the reticle onto enemy ground and tap to lock the mortar aim."
		if get_parent().get_node("TouchPad").held["mortar"]:
			return "Tap your bank to place the mortar. A built mortar aims on the Mortar button."
		if get_parent().get_node("TouchPad").held["trench"]:
			return "Tap your bank to place the trench."
		if get_parent().get_node("TouchPad").held["order"]:
			return "Tap a soldier to select it, then tap ground to move or an enemy to attack."
		return "Tap a %s soldier. Order, then tap. Mortar, Pipe, Bridge, or Trench plans. Drag to look." % ("blue" if commander.slot == 0 else "red")
	if commander.aiming:
		return "Move the reticle onto enemy ground and click to lock the mortar aim."
	return "Point at a %s soldier and press E. Click a soldier, then ground, an enemy, a mortar, or a humvee. Click a driven humvee, then ground. Click it again to leave. B bridge. P pipe. M mortar. T trench. Forge queues a unit. Drag or WASD to look." % ("blue" if commander.slot == 0 else "red")


func _touching() -> bool:
	var pad := get_parent().get_node_or_null("TouchPad")
	return pad != null and pad.visible
