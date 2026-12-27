extends CanvasLayer

var _label: Label
var _on := false
var _draw: Node3D


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(12, 280)
	_label.visible = false
	add_child(_label)
	_draw = get_parent().get_node_or_null("DebugDraw") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		_on = not _on
		_label.visible = _on
		if _draw:
			_draw.visible = _on


func _process(_delta: float) -> void:
	if not _on:
		return
	var purr := get_node("/root/Purr")
	var player := 0
	if purr:
		player = int(purr.status.get("player", 0))
	var mode := 0
	var spectator := 0.0
	var glow := false
	var owner := 0
	var carry_m := 0
	var carry_o := 0
	for commander: Commander in Simulated.find_all(Commander):
		if not commander.is_owner:
			continue
		mode = commander.mode
		spectator = commander.spectator_left
		carry_m = commander.carry_metal
		carry_o = commander.carry_oil
		if commander.possessed != null:
			glow = commander.possessed.glowing
			owner = commander.possessed.possessed_by
	var weather := 0
	var weather_left := 0.0
	var rain_slow := 1.0
	for rules: Rules in Simulated.find_all(Rules):
		weather = rules.weather
		weather_left = rules.weather_left
		if weather == 1:
			rain_slow = Rules.RAIN_SLOW
	var lines: PackedStringArray = []
	lines.append("tick %d" % Match.tick)
	lines.append("player %d" % player)
	lines.append("camera %s" % _mode_name(mode))
	lines.append("table +/-%.1f x +/-%.1f glass h %.1f" % [Rules.TABLE_HX, Rules.TABLE_HZ, Rules.GLASS_H])
	lines.append("bases +X slot0  -X slot1")
	lines.append("possess owner %d glow %s spectator %.1f" % [owner, str(glow), spectator])
	lines.append("carry metal %d oil %d" % [carry_m, carry_o])
	for deposit: Deposit in Simulated.find_all(Deposit):
		lines.append("deposit %d left %d" % [deposit.deposit_id, deposit.remaining])
	for machine: Machine in Simulated.find_all(Machine):
		lines.append("machine s%d k%d hp %d" % [machine.slot, machine.kind, machine.hp])
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		for slot in director.gen_left.keys():
			lines.append("gen s%d t %.1f solid_only %s" % [slot, director.gen_left[slot], str(director.solid_only.get(slot, false))])
	for heart: Heart in Simulated.find_all(Heart):
		lines.append("heart s%d hp %d" % [heart.slot, heart.hp])
	for dome: Dome in Simulated.find_all(Dome):
		lines.append("dome s%d ammo %d intercepts %d" % [dome.slot, dome.ammo, dome.intercepts])
	for missile: Missile in Simulated.find_all(Missile):
		lines.append("missile s%d lock %d engaged %s" % [missile.slot, missile.lock_state, str(missile.engaged)])
	for head: FocusHead in Simulated.find_all(FocusHead):
		lines.append("head s%d aim %.1f %.1f stowed %s" % [head.slot, head.aim.x, head.aim.z, str(head.stowed)])
	lines.append("weather %d left %.1f move x%.2f" % [weather, weather_left, rain_slow])
	if AuthFlag.on():
		lines.append("auth %s %s" % [AuthMe.email if AuthMe.logged_in() else "none", "in" if AuthMe.logged_in() else "out"])
	else:
		lines.append("auth off")
	_label.text = "\n".join(lines)


func _mode_name(mode: int) -> String:
	if mode == 1:
		return "possessed"
	if mode == 2:
		return "spectator"
	return "macro"
