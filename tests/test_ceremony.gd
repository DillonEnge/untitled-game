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
	# Feet that are down stay where they are, and no hand goes through the glass, here or after the handshake.
	var slid := 0.0
	var was: Array[Vector3] = []
	var inside := ""
	while Ceremony.opening() >= 0.0 and Ceremony.opening() < Ceremony.MEET + 0.3:
		await process_frame
		var feet: Array = BodyView._walk(Ceremony.opening())["feet"]
		for i in was.size():
			if feet[i].y < BodyView.FOOT.y + 0.01 and was[i].y < BodyView.FOOT.y + 0.01:
				slid = maxf(slid, Vector2(feet[i].x - was[i].x, feet[i].z - was[i].z).length())
		was.assign(feet)
		inside = _through_glass(mine) if inside == "" else inside
	_check(slid < 0.5, "no foot slides: %.2f" % slid)
	await process_frame
	var gap := mine.wrist("R").distance_to(other.wrist("R"))
	_check(gap < 55.0, "their right hands meet over the table: %.0f" % gap)
	_check(director.time_left == Rules.MATCH_SEC, "the clock waits")
	while director.stage != MatchDirector.Stage.PLAY:
		await process_frame
		inside = _through_glass(mine) if inside == "" else inside
	await _ticks(3)
	await process_frame
	_check(not me.away and me.at_table(me.owner_id), "then the match is on")
	_check(mine.carry.is_equal_approx(Transform3D.IDENTITY) and mine.tips("R")[1].distance_to(mine.global_transform * BodyView.KEY) < 12.0, "they stand at the table with a hand by the microphone")
	inside = _through_glass(mine) if inside == "" else inside
	_check(inside == "", "no hand goes through the glass: %s" % inside)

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
	_check((ceremony.get("_words") as Label).text == "You win" and (ceremony.get("_dark") as ColorRect).modulate.a == 0.0, "the winner is told, and sees it")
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


# The first fingertip, wrist or elbow that is in the glass over the table.
func _through_glass(body: BodyView) -> String:
	for side: String in ["L", "R"]:
		for at: Vector3 in body.tips(side) + [body.wrist(side), body.global_transform * (body._now["Fore" + side] as Transform3D).origin]:
			if at.y < 62.5 and absf(at.z) < 147.0:
				return "%s at %s, %.2f s in" % [side, at, Ceremony.opening()]
	return ""
