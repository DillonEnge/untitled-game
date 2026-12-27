class_name AuthMe
extends RefCounted

static var email := ""
static var token := ""
static var last_error := ""
static var _file := {}
static var _loaded := false


static func logged_in() -> bool:
	return email != "" and token != ""


static func clear() -> void:
	email = ""
	token = ""


static func base_url() -> String:
	var url := _value("AUTH_SERVICE_URL")
	if url == "":
		url = "http://127.0.0.1:7899"
	return url.rstrip("/")


static func api_key() -> String:
	return _value("AUTH_API_KEY")


static func log_in(user: String, password: String) -> bool:
	clear()
	last_error = ""
	user = user.strip_edges()
	if user == "" or password == "":
		last_error = "Enter email and password."
		return false
	var answer: Array = await _post("/v1/auth/log-in", {"email": user, "password": password})
	var code: int = answer[0]
	if code == 403:
		last_error = "Wrong email or password."
		return false
	if code == 423:
		last_error = "Email is not verified."
		return false
	if code != 200:
		if last_error == "":
			last_error = "Auth-me login failed."
		return false
	var parsed: Variant = JSON.parse_string(str(answer[1]))
	if not (parsed is Dictionary) or str(parsed.get("token", "")) == "":
		last_error = "Auth-me login returned no token."
		return false
	email = user
	token = str(parsed.token)
	return true


static func validate(who: String, proof: String) -> bool:
	last_error = ""
	who = who.strip_edges()
	proof = proof.strip_edges()
	if who == "" or proof == "":
		last_error = "Log in first."
		return false
	var answer: Array = await _post("/v1/user/%s/token/validate" % who.uri_encode(), {"token": proof})
	if int(answer[0]) != 200:
		if last_error == "":
			last_error = "Auth-me rejected the login."
		return false
	var parsed: Variant = JSON.parse_string(str(answer[1]))
	if parsed is Dictionary and str(parsed.get("email", "")) != "" and str(parsed.email) != who:
		last_error = "Auth-me rejected the login."
		return false
	return true


static func _post(path: String, body: Dictionary) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		last_error = "Auth-me client has no scene tree."
		return [0, ""]
	var key := api_key()
	if key == "":
		last_error = "Set AUTH_API_KEY for local auth-me."
		return [0, ""]
	var http := HTTPRequest.new()
	tree.root.add_child(http)
	var err := http.request(base_url() + path, PackedStringArray([
		"Content-Type: application/json",
		"X-API-KEY: " + key,
	]), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		last_error = "Auth-me request failed."
		return [0, ""]
	var answer: Array = await http.request_completed
	http.queue_free()
	if int(answer[0]) != HTTPRequest.RESULT_SUCCESS:
		last_error = "Auth-me is unreachable."
		return [0, ""]
	return [int(answer[1]), (answer[3] as PackedByteArray).get_string_from_utf8()]


static func _value(name: String) -> String:
	var env := OS.get_environment(name).strip_edges()
	if env != "":
		return env
	_load_dotenv()
	return str(_file.get(name, "")).strip_edges()


static func _load_dotenv() -> void:
	if _loaded:
		return
	_loaded = true
	var path := ProjectSettings.globalize_path("res://.env")
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line == "" or line.begins_with("#") or not line.contains("="):
			continue
		var parts := line.split("=", true, 1)
		var value := parts[1].strip_edges()
		if value.begins_with("\"") and value.ends_with("\""):
			value = value.substr(1, value.length() - 2)
		_file[parts[0].strip_edges()] = value
