extends CanvasLayer

var _line: Label
var _help: Label
var _email: LineEdit
var _password: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button
var _copy: Button
var _leave: Button


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "OIL AND IRON"
	box.add_child(title)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(360, 0)
	box.add_child(_line)
	if AuthFlag.on():
		_email = LineEdit.new()
		_password = LineEdit.new()
		_email.placeholder_text = "Email"
		box.add_child(_email)
		_password.placeholder_text = "Password"
		_password.secret = true
		box.add_child(_password)
		_button(box, "Log in", _login)
	_code = LineEdit.new()
	_code.placeholder_text = "Room code"
	box.add_child(_code)
	_host = _button(box, "Host", _host_match)
	_join = _button(box, "Join", _join_match)
	_copy = _button(box, "Copy room code", _copy_room)
	_leave = _button(box, "Leave match", _leave_match)
	_help = Label.new()
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 12
	_help.offset_top = -72
	_help.offset_right = 980
	_help.offset_bottom = -12
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_help)
	Session.disconnected.connect(func(_reason: Session.Reason, message: String) -> void: _line.text = message)
	_refresh()


func _button(box: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button


func _login() -> void:
	_line.text = "Logging in..."
	var ok := await AuthMe.log_in(_email.text, _password.text)
	_password.text = ""
	_line.text = "Logged in as " + AuthMe.email if ok else AuthMe.last_error
	_refresh()


func _host_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_line.text = "Log in first."
		return
	_line.text = "Opening room..."
	Session.open()


func _join_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_line.text = "Log in first."
		return
	var code := _code.text.strip_edges()
	if code == "":
		_line.text = "Enter a room code."
		return
	_line.text = "Joining..."
	Session.join(code)


func _copy_room() -> void:
	if Session.room == "":
		return
	DisplayServer.clipboard_set(Session.room)
	_line.text = "Copied room code " + Session.room


func _leave_match() -> void:
	Session.leave()
	_line.text = "Left the match. Host or join again."
	_refresh()


func _refresh() -> void:
	var ready := not AuthFlag.on() or AuthMe.logged_in()
	_host.disabled = not ready
	_join.disabled = not ready
	var in_room := Session.room != ""
	_copy.visible = in_room
	_leave.visible = in_room
	_host.visible = not in_room
	_join.visible = not in_room
	_code.visible = not in_room


func _process(_delta: float) -> void:
	_refresh()
	if Session.room != "":
		var players := Simulated.find_all(Commander).size()
		if players < 2:
			_line.text = "Room %s\nGive this code to the other player. Waiting for them to join." % Session.room
		else:
			_line.text = "Room %s\nOpponent joined. Your base is on the left." % Session.room
	elif _line.text.begins_with("Room ") or _line.text == "Opening room..." or _line.text == "Joining...":
		_line.text = "Host a match, or paste a room code and Join."
	elif _line.text == "":
		_line.text = "Host a match, or paste a room code and Join."
	_help.text = _play_help()


func _play_help() -> String:
	var commander: Commander = null
	for c: Commander in Simulated.find_all(Commander):
		if c.is_owner:
			commander = c
	if commander == null:
		return "Waiting for the match to start."
	if commander.mode == 2:
		return "Spectator lock %.1fs. You cannot act until it ends." % commander.spectator_left
	if commander.mode == 1:
		return "Possessed. WASD move. F mine metal or scoop oil. R deliver at your base. C strike. Hold left click to fire the bow. Q hop to another soldier. Esc return to table view."
	return "Table view. Your base is on the left. Aim at your blue or red soldier and press E to possess. Right click looks around. Arrow keys pan."
