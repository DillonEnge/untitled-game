extends CanvasLayer

var _line: Label
var _email: LineEdit
var _password: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button


func _ready() -> void:
	_line = Label.new()
	_code = LineEdit.new()
	var box := VBoxContainer.new()
	add_child(box)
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
	_code.placeholder_text = "Room code"
	box.add_child(_code)
	_host = _button(box, "Host", _host_match)
	_join = _button(box, "Join", _join_match)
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
	Session.open()


func _join_match() -> void:
	if AuthFlag.on() and not AuthMe.logged_in():
		_line.text = "Log in first."
		return
	Session.join(_code.text.strip_edges())


func _refresh() -> void:
	var ready := not AuthFlag.on() or AuthMe.logged_in()
	_host.disabled = not ready
	_join.disabled = not ready


func _process(_delta: float) -> void:
	if Session.room != "":
		_line.text = "Room: " + Session.room
	elif AuthFlag.on() and AuthMe.logged_in() and _line.text.begins_with("Room:"):
		_line.text = "Logged in as " + AuthMe.email
