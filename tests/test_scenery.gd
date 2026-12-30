extends "res://tests/harness.gd"

# The hall and the ruined ground are only a show: they stay out of the way of the match and out of the players' view of it.


func _run() -> void:
	if not await _boot():
		return
	await _ticks(20)
	var hall := current_scene.get_node("HallView")
	var war := current_scene.get_node("WarView")
	_check(hall.find_children("*", "CollisionObject3D", true, false).is_empty() and war.find_children("*", "CollisionObject3D", true, false).is_empty(), "scenery stops nothing")
	# What rises off the ground in the open is lower than a soldier. Taller things stand by the glass or in the river.
	var tall := 0
	var pads := 0
	var crowd := 0
	_check(int(war.get("made")["crater"]) == 0, "the ground starts without craters")
	for many: MultiMeshInstance3D in war.find_children("*", "MultiMeshInstance3D", true, false):
		for spot: Transform3D in many.get_meta("spots", []):
			var box := spot * many.multimesh.mesh.get_aabb()
			var by_glass := absf(spot.origin.x) > Rules.TABLE_HX - 10.0 or absf(spot.origin.z) > Rules.TABLE_HZ - 10.0
			tall += 1 if box.end.y > 1.25 and not by_glass else 0
			pads += 1 if absf(absf(spot.origin.x) - Rules.BASE_X) < Rules.PAD.x and absf(spot.origin.z) < Rules.PAD.z else 0
			_inside = _inside and Rect2(-271.0, -145.0, 542.0, 290.0).encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	_check(tall == 0, "nothing tall stands in the open")
	_check(pads == 0, "the bases are clear")
	_check(_inside, "the war stays under the glass")
	for many: MultiMeshInstance3D in hall.find_children("*", "MultiMeshInstance3D", true, false):
		crowd = many.multimesh.instance_count
	_check(crowd > 50, "the hall has an audience")
	# Nothing of the hall stands between a seat and the board.
	var clear := true
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in hall.find_children("*", "MeshInstance3D", true, false):
		faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	for slot in 2:
		var eye := FocusHead.seat(slot)
		for x: float in [-265.0, -150.0, 0.0, 150.0, 265.0]:
			for z: float in [-139.0, 0.0, 139.0]:
				for i in range(0, faces.size(), 3):
					clear = clear and Geometry3D.segment_intersects_triangle(eye, Vector3(x, 0.2, z), faces[i], faces[i + 1], faces[i + 2]) == null
	# A point on the table is at the same place on the screen from under the ground, only left and right change places.
	var cam := root.get_camera_3d()
	var under := MirrorView.flipped(cam.global_transform)
	var a := cam.global_transform.affine_inverse() * Vector3(60.0, 0.0, 40.0)
	var b := under.affine_inverse() * Vector3(60.0, 0.0, 40.0)
	_check(is_equal_approx(under.basis.determinant(), 1.0) and b.is_equal_approx(a * Vector3(-1.0, 1.0, 1.0)), "the mirror looks up from under the table")
	_check(clear, "the hall hides no part of the board from the seats")
	var air := (current_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(not air.fog_enabled, "the air is clean at the table")
	var moon := current_scene.get_node("DirectionalLight3D") as DirectionalLight3D
	var sun: SpotLight3D = current_scene.get_node("SkyView").get("_spot")
	var weather: Air = Simulated.find_all(Air)[0]
	for hour: float in [18.0, Air.NOON, 216.0]:
		Simulated.send_command(director.debug_set_hour, [hour])
		await _ticks(6)
		await process_frame
		var holds := true
		for x: float in [-Rules.TABLE_HX, Rules.TABLE_HX]:
			for z: float in [-Rules.TABLE_HZ, Rules.TABLE_HZ]:
				holds = holds and rad_to_deg((-sun.global_basis.z).angle_to(Vector3(x, 0.0, z) - sun.global_position)) < sun.spot_angle
		_check(sun.visible and not moon.visible and sun.shadow_enabled and sun.global_position.distance_to(weather.lamp()) < 5.0 and holds, "at hour %d light and shadows come from the lamp and cover the table" % int(hour))
		if hour == 18.0:
			_check(sun.light_color.b < 0.5, "sunrise is warm")
	Simulated.send_command(director.debug_set_hour, [Air.NOON + Air.DAY * 0.5])
	await _ticks(6)
	await process_frame
	_check(moon.visible and not sun.visible and moon.light_energy < 0.8 and air.ambient_light_energy > 0.4, "only moonlight is left at night, and units still show")
	Simulated.send_command(director.debug_set_hour, [Air.NOON])
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == me.slot:
			await _possess(soldier)
			break
	await _land()
	await _ticks(4)
	_check(air.fog_enabled, "there is haze on foot")
	_finish("SCENERY")


var _inside := true
