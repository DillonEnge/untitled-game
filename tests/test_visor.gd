extends "res://tests/harness.gd"

# Once the match is on each player puts on glasses, and what is not really on the table shows only through them. Orders count meanwhile.


func _run() -> void:
	if not await _boot():
		return
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	VisorView.brisk = false
	await _until(func() -> bool: return Simulated.find_all(MatchDirector).size() == 1 and Simulated.find_all(Commander).size() == 2 and Ui.me() != null and Simulated.find_all(FocusHead).size() == 2, 15.0)
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	orders = current_scene.get_node("Orders")
	await _until(func() -> bool: return director.stage == MatchDirector.Stage.PLAY, 15.0)
	await _until(func() -> bool: return VisorView.since() > 0.2, 3.0)
	var heads := Simulated.find_all(FocusHead)
	var mine: Node3D = heads.filter(func(head: FocusHead) -> bool: return head.slot == me.slot)[0].get_node("Visor")
	var other: Node3D = heads.filter(func(head: FocusHead) -> bool: return head.slot != me.slot)[0].get_node("Visor")
	await process_frame
	_check(mine.visible and mine.global_position.y < 10.0 and other.global_position.y < 10.0, "both lie on the table")
	_check(me.at_table(me.owner_id), "the player can already give orders")
	var man := _own_soldier()
	var stood := man.position
	Simulated.send_command(me.send_move, [man, man.position + Vector3(0.0, 0.0, 6.0)])
	await _until(func() -> bool: return VisorView.since() > VisorView.UP, 4.0)
	await process_frame
	var small: Rect2 = mine.get("_through")
	var screen := root.get_visible_rect()
	_check(small.size.x > 100.0 and small.size.x < screen.size.x and screen.encloses(small), "held up, they show a part of it: %s of %s" % [small, screen])
	await _until(func() -> bool: return VisorView.since() > VisorView.WORN - 0.1, 3.0)
	await process_frame
	_check((mine.get("_through") as Rect2).encloses(screen), "then all of it: %s" % mine.get("_through"))
	await _until(func() -> bool: return VisorView.since() > VisorView.DONE, 3.0)
	await process_frame
	await process_frame
	_check(not mine.visible and (mine.get("_items") as Array).is_empty(), "nothing is left of them in the own view")
	_check(other.visible and other.global_position.y > 150.0, "the other player wears theirs")
	_check(man.position.distance_to(stood) > 1.0, "the order from before they were on is carried out: %.1f m" % man.position.distance_to(stood))
	_finish("VISOR")
