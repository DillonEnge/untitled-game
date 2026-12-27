extends CanvasLayer

const PROMPT := "Host a match, or paste a room code and Join."

var _line: Label
var _help: Label
var _email: LineEdit
var _password: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button
var _copy: Button
var _leave: Button
var _again: Button
var _cross: Label
var _note := ""
var _me := 0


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
	_again = _button(box, "New match", _new_match)
	_again.visible = false
	_help = Label.new()
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 12
	_help.offset_top = -12
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.offset_right = 980
	_help.offset_bottom = -12
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_help)
	_cross = Label.new()
	_cross.text = "+"
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(_cross)
	Session.disconnected.connect(_disconnected)
	_refresh()


func _button(box: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button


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
	_note = "Opening room..."
	Session.open()


func _join_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_note = "Log in first."
		return
	var code := _code.text.strip_edges()
	if code == "":
		_note = "Enter a room code."
		return
	_note = "Joining..."
	Session.join(code)


func _copy_room() -> void:
	DisplayServer.clipboard_set(Session.room)
	_note = "Room code copied."


func _leave_match() -> void:
	Session.leave()
	_note = "Left the match. Host or join again."


func _new_match() -> void:
	_again.visible = false
	_note = ""
	Session.start()


func _disconnected(reason: Session.Reason, message: String) -> void:
	if reason == Session.Reason.LEFT:
		return
	if reason == Session.Reason.ENDED and MatchDirector.winner != 0:
		_note = "You win. The enemy heart is destroyed." if MatchDirector.winner == _me else "You lose. Your heart is destroyed."
		_again.visible = true
		return
	_note = message if message != "" else "Disconnected: %s." % str(Session.Reason.find_key(reason)).to_lower().replace("_", " ")
	# A lost or refused match leaves this machine offline. Go back to the solo table.
	Session.start()


func _refresh() -> void:
	var ready := not AuthFlag.on() or AuthMe.logged_in()
	_host.disabled = not ready
	_join.disabled = not ready
	var in_room := Session.room != ""
	var idle := not in_room and not _again.visible
	_copy.visible = in_room
	_leave.visible = in_room
	_host.visible = idle
	_join.visible = idle
	_code.visible = idle


func _process(_delta: float) -> void:
	_refresh()
	var player := int(get_node("/root/Purr").status.get("player", 0))
	if player != 0:
		_me = player
	if Session.room != "":
		if _note == "Opening room..." or _note == "Joining...":
			_note = ""
		var text := "Room %s\n" % Session.room
		if Simulated.find_all(Commander).size() < 2:
			text += "Give this code to the other player. Waiting for them to join."
		else:
			text += "Opponent joined. Your base is on the left."
		_line.text = text if _note == "" else text + "\n" + _note
	else:
		_line.text = PROMPT if _note == "" else _note
	_help.text = _play_help()


func _play_help() -> String:
	_cross.visible = false
	if _again.visible:
		return "The match is over."
	var commander: Commander = null
	for c: Commander in Simulated.find_all(Commander):
		if c.is_owner:
			commander = c
	if commander == null:
		return "Waiting for the match to start."
	if commander.mode == 2:
		return "Your soldier died. You can act again in %.1fs." % commander.spectator_left
	if commander.mode == 1:
		_cross.visible = true
		return "Carrying metal %d, oil %d. WASD move, mouse look, right click frees the cursor. F gather metal or oil. R deliver at your base. C strike. Hold and release left click to fire the bow. Aim at another soldier and press Q to hop. Look up to see the players over the table. Esc returns to the table." % [commander.carry_metal, commander.carry_oil]
	return "Table view. Point at one of your %s soldiers and press E to possess it. WASD, the arrow keys or a right mouse drag turn your head. Look up to see your opponent." % ("blue" if commander.slot == 0 else "red")
