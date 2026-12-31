extends "res://tests/harness.gd"

# A match opens with both players walking in and shaking hands, and closes with the loser dying over the table. No order counts meanwhile.


func _run() -> void:
	if not await _boot():
		return
	var ceremony: Ceremony = current_scene.get_node("MacroRig").get("ceremony")
	ceremony.brisk = false
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	await _until(func() -> bool: return Simulated.find_all(MatchDirector).size() == 1 and Simulated.find_all(Commander).size() == 2 and Ui.me() != null, 15.0)
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	await _until(func() -> bool: return Ceremony.opening() > 0.4, 5.0)
	var mine := _body(me.slot)
	var other := _body(1 - me.slot)
	_check(me.away and not me.at_table(me.owner_id), "no order counts while they walk in")
	_check(mine.carry.origin.length() > 300.0 and other.carry.origin.length() > 300.0, "both start away from the table")
	await _until(func() -> bool: return Ceremony.opening() > Ceremony.MEET + 0.3, 8.0)
	await process_frame
	var gap := (mine.get_node("Model/ArmR/Hand") as Node3D).global_position.distance_to((other.get_node("Model/ArmR/Hand") as Node3D).global_position)
	_check(gap < 45.0, "their right hands meet over the table: %.0f" % gap)
	_check(director.time_left == Rules.MATCH_SEC, "the clock waits")
	await _until(func() -> bool: return director.stage == MatchDirector.Stage.PLAY, 8.0)
	await _ticks(3)
	await process_frame
	_check(not me.away and me.at_table(me.owner_id), "then the match is on")
	_check(mine.carry.is_equal_approx(Transform3D.IDENTITY) and (mine.get_node("Arm") as Node3D).visible, "they stand at the table with a hand by the microphone")

	var heart: Heart = Simulated.find_all(Heart).filter(func(one: Heart) -> bool: return one.slot != me.slot)[0]
	# The player is out in a soldier when it ends.
	await _possess(_own_soldier())
	await _until(func() -> bool: return me.mode == Commander.Mode.POSSESSED, 5.0)
	Simulated.send_command(director.debug_hurt_heart, [heart, Rules.GLASS_HP])
	await _ticks(3)
	Simulated.send_command(director.debug_hurt_heart, [heart, Rules.HEART_HP])
	await _until(func() -> bool: return Ceremony.closing() >= 0.0, 3.0)
	_check(me.mode == Commander.Mode.LEAVING and Ceremony.closing() == 0.0, "they come back to their own head first")
	await _until(func() -> bool: return Ceremony.closing() > Ceremony.SEES + 0.1, 6.0)
	await process_frame
	_check(BoardView.beat(heart) > 0.0 and (-root.get_camera_3d().global_basis.z).dot(root.get_camera_3d().global_position.direction_to(heart.global_position + HeartBody.MIDDLE)) > 0.99, "then the eyes are on the heart while it still beats")
	await _until(func() -> bool: return Ceremony.closing() > Ceremony.SAYS + 0.8, 10.0)
	await process_frame
	var head := (other.get_parent().get_node("View") as Node3D).global_position
	_check(head.y < 100.0 and absf(head.z) < Rules.TABLE_HZ, "the loser lies on the glass: %s" % head)
	_check(mine.carry.is_equal_approx(Transform3D.IDENTITY), "the winner stands")
	_check((ceremony.get("_words") as Label).text == "You win", "the winner is told")
	_check(BoardView.beat(heart) == 0.0, "the heart is still")
	_mouse(true, MOUSE_BUTTON_LEFT)
	_mouse(false, MOUSE_BUTTON_LEFT)
	await _until(func() -> bool: return bool(current_scene.get_node("Menu").call("over")), 1.0)
	_check(bool(current_scene.get_node("Menu").call("over")), "a click skips the rest")
	(current_scene.get_node("Menu").get("_again") as Button).pressed.emit()
	await _until(func() -> bool: return Simulated.find_all(Heart).size() == 2 and Simulated.find_all(Heart).all(func(one: Heart) -> bool: return one.glass_hp == Rules.GLASS_HP), 10.0)
	await process_frame
	await process_frame
	for one: Heart in Simulated.find_all(Heart):
		var pane := (one.get_node("GlassBox").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as ShaderMaterial
		_check(float(pane.get_shader_parameter("lost")) == 0.0 and int(pane.get_shader_parameter("count")) == 0, "the next match starts with whole glass")
	_finish("CEREMONY")


func _body(slot: int) -> BodyView:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			return head.get_node("Body")
	return null
