extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	var hearts := Simulated.find_all(load("res://combat/heart.gd"))
	var domes := Simulated.find_all(load("res://combat/dome.gd"))
	_check(hearts.size() == 2, "both cyber hearts spawned")
	_check(domes.size() == 2, "both iron domes spawned")
	for piece: Node in hearts:
		_check(int(piece.get("glass_hp")) == Rules.GLASS_HP and int(piece.get("hp")) == Rules.HEART_HP, "a heart starts behind glass")
	if me == null or hearts.size() < 2:
		quit(1)
		return
	var enemy: Node = hearts[1] if int(hearts[0].get("slot")) == int(me.get("slot")) else hearts[0]
	# The glass shows how much it has taken.
	Simulated.send_command(director.debug_hurt_heart, [enemy, Rules.GLASS_HP / 4])
	await _ticks(4)
	var pane := (enemy.get_node("GlassBox").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as ShaderMaterial
	_check(int(pane.get_shader_parameter("count")) == 1 and is_equal_approx(float(pane.get_shader_parameter("lost")), 0.25), "a quarter of the glass gone shows as cracks")
	Simulated.send_command(director.debug_hurt_heart, [enemy, Rules.GLASS_HP])
	await _ticks(4)
	_check(int(enemy.get("glass_hp")) == 0 and int(enemy.get("hp")) == Rules.HEART_HP, "breaking the glass leaves the heart whole")
	_check(int(director.get("winner")) == 0, "a broken glass does not end the match")
	var bleed_deadline := Time.get_ticks_msec() + 4000
	while int(enemy.get("hp")) >= Rules.HEART_HP and Time.get_ticks_msec() < bleed_deadline:
		await process_frame
	_check(int(enemy.get("hp")) < Rules.HEART_HP and int(enemy.get("glass_hp")) == 0, "a shattered heart loses health on its own")
	_check(int(director.get("winner")) == 0, "the slow loss does not end the match at once")
	for piece: Node in hearts:
		if piece != enemy:
			_check(int(piece.get("hp")) == Rules.HEART_HP and int(piece.get("glass_hp")) == Rules.GLASS_HP, "a heart behind glass keeps its health")
	Simulated.send_command(director.debug_hurt_heart, [enemy, Rules.HEART_HP])
	var deadline := Time.get_ticks_msec() + 5000
	while int(director.get("winner")) == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(int(director.get("winner")) != 0, "heart death sets a winner")
	_finish("STAGE5")
