class_name AuthMeAuthenticator
extends MatchAuthenticator


func get_client_payload() -> String:
	if not AuthMe.logged_in():
		error = "Log in first."
		return ""
	return JSON.stringify({"email": AuthMe.email, "token": AuthMe.token})


func validate_client_payload(payload: String) -> AuthenticationResult:
	var entry: Variant = JSON.parse_string(payload)
	if not (entry is Dictionary):
		return AuthenticationResult.deny("Log in first.")
	var who := str(entry.get("email", "")).strip_edges()
	var proof := str(entry.get("token", "")).strip_edges()
	if who == "" or proof == "":
		return AuthenticationResult.deny("Log in first.")
	if not await AuthMe.validate(who, proof):
		var why := AuthMe.last_error
		if why == "":
			why = "Auth-me rejected the login."
		return AuthenticationResult.deny(why)
	return AuthenticationResult.accept(who)
