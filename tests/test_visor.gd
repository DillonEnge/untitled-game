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
	_check(mine.visible and mine.global_position.y < 12.0 and other.global_position.y < 12.0, "both lie on the table")
	_check(me.at_table(me.owner_id), "the player can already give orders")
	var man := _own_soldier()
	var stood := man.position
	Simulated.send_command(me.send_move, [man, man.position + Vector3(0.0, 0.0, 6.0)])
	# From the table to the face, their left arm stays between the thumb and the first finger.
	var body: BodyView = mine.get_parent().get_node("Body")
	var off := 0.0
	var inside := false
	while VisorView.since() < VisorView.UP + 0.01:
		await process_frame
		for tip: Vector3 in body.tips("L"):
			inside = inside or tip.y < 62.5 and absf(tip.z) < 147.0
		if VisorView.since() > VisorView.TAKEN + 0.02:
			off = maxf(off, ((body.tips("L")[0] + body.tips("L")[1]) * 0.5).distance_to(mine.global_transform * BodyView.HOLD))
	_check(off < 3.0, "the fingers hold the glasses by their arm: %.1f off" % off)
	_check(not inside, "no finger goes through the glass")
	var glass: PackedVector2Array = mine.get("_through")
	var screen := root.get_visible_rect()
	var small := _around(glass)
	_check(small.size.x > 100.0 and small.size.x < screen.size.x and screen.encloses(small), "held up, they show a part of it: %s of %s" % [small, screen])
	# The frame is not glass: nothing shows through the vertices of its brow, its lower edge or the pads on the nose.
	var cam := root.get_camera_3d()
	var loop := glass.slice(0, glass.size() / 2)
	var under := glass.slice(glass.size() / 2)
	under.reverse()
	loop.append_array(under)
	for part: String in ["iron", "iron_under", "foam"]:
		var node := mine.get_node("Model").find_child(part, true, false) as MeshInstance3D
		var points := node.mesh.get_faces()
		var over := 0
		for at in points:
			over += int(Geometry2D.is_point_in_polygon(cam.unproject_position(node.global_transform * at), loop))
		_check(over < points.size() / 20, "nothing shows over the %s of the frame: %d of %d points" % [part, over, points.size()])
	await _until(func() -> bool: return VisorView.since() > VisorView.WORN - 0.1, 3.0)
	await process_frame
	var all: PackedVector2Array = mine.get("_through")
	var half := all.size() / 2
	var whole := true
	for i in half:
		whole = whole and (all[i].x < 0.0 or all[i].x > screen.size.x or all[i].y <= 0.0 and all[half + i].y >= screen.size.y)
	_check(whole and _around(all).encloses(screen), "then all of it, with no gap over the nose: %s" % _around(all))
	_check(mine.get("_shows") == 0.0, "the frame and the nose are out of sight by then")
	await _until(func() -> bool: return VisorView.since() > VisorView.DONE, 3.0)
	await process_frame
	await process_frame
	_check(not mine.visible and (mine.get("_items") as Array).is_empty(), "nothing is left of them in the own view")
	_check(other.get("_shows") == 1.0, "but not for the other player")
	_check(other.visible and other.global_position.y > 150.0, "the other player wears theirs")
	_check(man.position.distance_to(stood) > 1.0, "the order from before they were on is carried out: %.1f m" % man.position.distance_to(stood))
	_finish("VISOR")


func _around(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for at in points:
		box = box.expand(at)
	return box
