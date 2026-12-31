extends "res://tests/harness.gd"

# Every event makes its sound and picture. A rocket marks where it lands. Heads ping and gesture, with limits.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var fx := current_scene.get_node("Fx") as Fx
	for name: String in Fx.SOUNDS:
		for sound: AudioStream in (Fx.SOUNDS[name] if Fx.SOUNDS[name] is Array else [Fx.SOUNDS[name]]):
			_check(sound.get_length() > 0.05, "the %s sound is there" % name)
	var debris := (current_scene.get_node("WarView") as WarView).debris
	_check(Debris.parts("soldier").size() >= 8 and Debris.parts("humvee").size() >= 9, "a soldier comes apart in %d parts and a humvee in %d" % [Debris.parts("soldier").size(), Debris.parts("humvee").size()])
	await _until(func() -> bool: return debris.heaps.size() == Rules.START_WORKERS and debris.flying.is_empty(), 12.0)
	_check(debris.heaps.size() == Rules.START_WORKERS, "the parts of the killed workers come to rest on the field")
	# The next match has other hills. What lies about goes up and down with them.
	var hills := WarView.hills.duplicate()
	for i in hills.size():
		WarView.hills[i] = 3.0 + 2.0 * sin(i * 0.7)
	debris.lay_again()
	var off := 0.0
	for heap in debris.heaps:
		for part: Dictionary in heap.get_meta("parts"):
			off = maxf(off, absf((part.at as Vector3).y - float(part.high) - Debris._floor(part.at)))
	_check(off < 0.01 and debris.heaps[0].position.y > 0.5, "old parts lie on the ground of the next match")
	WarView.hills = hills
	debris.lay_again()
	var mine: Soldier = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == 0)[0]
	_check(mine.get_node_or_null("Sparks") == null, "a sound soldier does not spark")
	Simulated.send_command(director.debug_hurt_units, [0, 1, 0])
	await _until(func() -> bool: return mine.get_node_or_null("Sparks") != null, 3.0)
	_check(mine.get_node_or_null("Sparks") != null and not (mine.get_node("Smoke") as CPUParticles3D).emitting, "a hurt soldier sparks")
	Simulated.send_command(director.debug_hurt_units, [0, 1, 0])
	await _until(func() -> bool: return (mine.get_node("Smoke") as CPUParticles3D).emitting, 3.0)
	_check((mine.get_node("Smoke") as CPUParticles3D).emitting, "one that is nearly gone smokes too")
	_check(int(fx.played.get("death", 0)) == Rules.START_WORKERS, "each death is heard")

	Simulated.send_command(director.debug_plant_mlrs, [1 - me.slot])
	Simulated.send_command(director.debug_arm, [1 - me.slot, Rules.ARMS_CAP])
	await _ticks(6)
	var side := 1.0 if me.slot == 0 else -1.0
	var spot := Vector3(60.0 * side, 0.0, 6.0)
	Simulated.send_command(director.debug_fire_mlrs, [1 - me.slot, spot])
	await _ticks(30)
	_check(int(fx.played.get("launch", 0)) == 1, "a launch is heard")
	_check(fx._rings.size() == 1, "an enemy rocket in flight marks its landing")
	if fx._rings.size() == 1:
		var ring := fx._rings.values()[0] as Node3D
		_check(Vector2(ring.position.x - spot.x, ring.position.z - spot.z).length() < 0.5, "the mark is where it lands")
	var deadline := Time.get_ticks_msec() + 8000
	while not Simulated.find_all(Rocket).is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _ticks(6)
	_check(int(fx.played.get("whistle", 0)) == 1 and int(fx.played.get("boom", 0)) == 1, "the rocket whistles down and explodes")
	_check(fx._rings.is_empty(), "the landing mark goes with the rocket")

	var head: FocusHead = null
	for other: FocusHead in Simulated.find_all(FocusHead):
		if other.slot == me.slot:
			head = other
	_point_at(Vector3(20.0 * side, 0.0, 10.0))
	await _press(KEY_V)
	_check(head.ping_left > 0.0 and head.ping_at.distance_to(Vector3(20.0 * side, 0.0, 10.0)) < 1.0, "V pings the spot under the pointer")
	await process_frame
	_check((current_scene.get_node("Ping%d" % me.slot) as Node3D).visible, "the ping stands on the table")
	var pings := int(fx.played.get("ping", 0))
	await _press(KEY_V)
	_check(int(fx.played.get("ping", 0)) == pings, "a ping cannot be spammed")
	Simulated.send_command(me.show_ping, [Vector3(NAN, 0.0, 0.0)])
	Simulated.send_command(me.show_emote, [9])
	await _ticks(180 + int(Rules.PING_SEC * 60.0))
	_check(head.ping_left <= 0.0 and head.emote == 0, "a bad ping or gesture is ignored")
	await _press(KEY_L)
	_check(head.emote == FocusHead.Emote.LAUGH and head.emote_left > 0.0, "L makes the head laugh")
	_check(int(fx.played.get("laugh", 0)) == 1 and fx._notice.visible, "the laugh is heard and told")

	# Your own hit shows a mark, and a hurt body flashes red.
	var soldier := _own_soldier()
	await _teleport(soldier, Vector3(70.0 * side, 0.05, 0.0))
	await _possess(soldier)
	await _land()
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = null
	for other: Soldier in Simulated.find_all(Soldier):
		if other.team_slot != me.slot:
			foe = other
	await _teleport(foe, soldier.position + Vector3(-12.0 * side, 0.0, 0.0))
	_look_at(foe.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	_mouse(true)
	await _ticks(4)
	_mouse(false)
	await _ticks(4)
	_check(int(fx.played.get("shot", 0)) >= 1 and int(fx.played.get("mark", 0)) >= 1, "a hit of your own shows a hit mark")
	_check(int(fx.played.get("beat", 0)) >= 2, "the hearts are heard beating")
	var pulses := Simulated.find_all(Heart).map(func(one: Heart) -> Dictionary: return one.get_meta("pulse"))
	_check(absf(float(pulses[0].rest) - float(pulses[1].rest)) > 0.001 and absf(float(pulses[0].phase) - float(pulses[1].phase)) > 0.001, "each at its own pace")
	for running: Node3D in Simulated.find_all(Dome) + Simulated.find_all(Machine).filter(func(one: Machine) -> bool: return one.kind == 0):
		_check(running.get_node_or_null("Running") != null, "the %s is heard running" % ("dome" if running is Dome else "forge"))
	_check(int(fx.played.get("tracer", 0)) >= 1, "a round flies from the gun")
	deadline = Time.get_ticks_msec() + 20000
	while int(fx.played.get("hurt", 0)) == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(int(fx.played.get("hurt", 0)) >= 1, "being hit is heard")
	# Whatever a round meets, the gun is what is heard.
	for on in Fx.STRUCK.size():
		fx.strike(on, root.get_camera_3d().global_position)
		var last := fx.get_child(fx.get_child_count() - 1) as AudioStreamPlayer3D
		_check(last.max_db <= (-6.0 if on == Soldier.On.METAL else -18.0), "a round into %s is quieter than the gun: %.0f dB" % [Fx.STRUCK[on], last.max_db])
	# Out of the case, all of it is behind the glass.
	var seat := Camera3D.new()
	root.add_child(seat)
	seat.global_position = Vector3(0.0, Rules.CAM_H, -Rules.CAM_OUT)
	seat.make_current()
	for name: String in Fx.SOUNDS:
		if name in ["hurt", "ping", "nod", "shake", "laugh", "order"]:
			continue
		fx.play(name, Vector3.ZERO)
		var heard := fx.get_child(fx.get_child_count() - 1) as AudioStreamPlayer3D
		_check("/glass/" in heard.stream.resource_path and heard.max_db <= Fx.GLASS_DB, "%s is muffled by the glass" % name)
		heard.free()
	_finish("FEEDBACK")
