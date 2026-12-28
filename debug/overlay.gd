extends CanvasLayer

var _label: Label
var _on := false
var _draw: Node3D


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(12, 360)
	_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.8))
	_label.visible = false
	add_child(_label)
	_draw = get_parent().get_node_or_null("DebugDraw") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	# It lists what fog and walls hide, so a release build never opens it.
	if not OS.is_debug_build():
		return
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
	var mode := Commander.Mode.TABLE
	var possess_time := 0.0
	var spectator := 0.0
	var glow := false
	var owner := 0
	var carry_m := 0
	var carry_o := 0
	var reload := 0.0
	for commander: Commander in Simulated.find_all(Commander):
		if not commander.is_owner:
			continue
		mode = commander.mode
		spectator = commander.spectator_left
		possess_time = commander.possess_time
		carry_m = commander.carry_metal
		carry_o = commander.carry_oil
		if commander.possessed != null:
			glow = commander.possessed.possessed_by != 0
			owner = commander.possessed.possessed_by
			reload = commander.possessed.gun_wait
	var weather := Rules.Weather.CLEAR
	var weather_left := 0.0
	var rain_slow := 1.0
	for rules: Rules in Simulated.find_all(Rules):
		weather = rules.weather
		weather_left = rules.weather_left
		if weather == Rules.Weather.RAIN:
			rain_slow = Rules.RAIN_SLOW
	var lines: PackedStringArray = []
	lines.append("tick %d" % Match.tick)
	lines.append("player %d" % player)
	lines.append("mode %s possess %.2f/%.2f" % [Commander.Mode.find_key(mode), possess_time, Rules.POSSESS_SEC])
	lines.append("table +/-%.1f x +/-%.1f glass h %.1f" % [Rules.TABLE_HX, Rules.TABLE_HZ, Rules.GLASS_H])
	lines.append("bases +X slot0  -X slot1")
	lines.append("possess owner %d glow %s spectator %.1f" % [owner, str(glow), spectator])
	lines.append("carry metal %d oil %d" % [carry_m, carry_o])
	lines.append("gun reload %.2f range %.0f" % [maxf(0.0, reload), Rules.GUN_RANGE])
	for deposit: Deposit in Simulated.find_all(Deposit):
		lines.append("deposit %d left %d" % [deposit.deposit_id, deposit.remaining])
	for machine: Machine in Simulated.find_all(Machine):
		lines.append("machine s%d k%d hp %d" % [machine.slot, machine.kind, machine.hp])
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		for slot in director.gen_left.keys():
			lines.append("gen s%d t %.1f solid_only %s" % [slot, director.gen_left[slot], str(director.solid_only.get(slot, false))])
			lines.append("bank s%d metal %d oil %d fuel %d queue %s haul %s" % [slot, int(director.metal_bank.get(slot, 0)), int(director.oil_bank.get(slot, 0)), int(director.fuel_bank.get(slot, 0)), str(director.forge_queue.get(slot, "")), director.haul_order(slot)])
	for pile: Pickup in Simulated.find_all(Pickup):
		lines.append("drop metal %d oil %d at %.1f %.1f" % [pile.metal, pile.oil, pile.position.x, pile.position.z])
	for bridge: Bridge in Simulated.find_all(Bridge):
		lines.append("bridge s%d z %.1f metal %d/%d hp %d" % [bridge.slot, bridge.position.z, bridge.metal, Rules.BRIDGE_COST, bridge.hp])
	for pipe: Pipe in Simulated.find_all(Pipe):
		lines.append("pipe s%d z %.1f metal %d/%d hp %d flow %.1f" % [pipe.slot, pipe.position.z, pipe.metal, Rules.PIPE_COST, pipe.hp, pipe.flow_left])
	for heart: Heart in Simulated.find_all(Heart):
		lines.append("heart s%d hp %d glass %d" % [heart.slot, heart.hp, heart.glass_hp])
	for dome: Dome in Simulated.find_all(Dome):
		lines.append("dome s%d ammo %d intercepts %d" % [dome.slot, dome.ammo, dome.intercepts])
	for mortar: Mortar in Simulated.find_all(Mortar):
		var aiming := "no"
		for commander: Commander in Simulated.find_all(Commander):
			if commander.slot == mortar.slot and commander.aiming:
				aiming = "yes"
		lines.append("mortar s%d metal %d/%d hp %d wait %.1f crew %s aim %s %.1f %.1f aiming %s" % [mortar.slot, mortar.metal, Rules.MORTAR_COST, mortar.hp, mortar.wait, "yes" if mortar.crewed() else "no", "yes" if mortar.aimed else "no", mortar.aim.x, mortar.aim.z, aiming])
	lines.append("buildings %d trees %d trenches %d shells %d" % [Simulated.find_all(Building).size(), Simulated.find_all(BoardTree).size(), Simulated.find_all(Trench).size(), Simulated.find_all(Shell).size()])
	for soldier: Soldier in Simulated.find_all(Soldier):
		lines.append("soldier s%d %s hp %d" % [soldier.team_slot, Soldier.Duty.find_key(soldier.duty), soldier.hp])
	for worker: Worker in Simulated.find_all(Worker):
		lines.append("worker s%d %s carry %d" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal])
	for humvee: Humvee in Simulated.find_all(Humvee):
		lines.append("humvee s%d hp %d %s driver %s at %.1f %.1f" % [humvee.slot, humvee.hp, Humvee.Duty.find_key(humvee.duty), "yes" if humvee.driver != null else "no", humvee.position.x, humvee.position.z])
	for head: FocusHead in Simulated.find_all(FocusHead):
		lines.append("head s%d aim %.1f %.1f" % [head.slot, head.aim.x, head.aim.z])
	lines.append("weather %s left %.1f move x%.2f" % [Rules.Weather.find_key(weather), weather_left, rain_slow])
	if AuthFlag.on():
		lines.append("auth %s %s" % [AuthMe.email if AuthMe.logged_in() else "none", "in" if AuthMe.logged_in() else "out"])
	else:
		lines.append("auth off")
	_label.text = "\n".join(lines)
