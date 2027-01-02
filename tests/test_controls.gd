extends "res://tests/harness.gd"

# Plays with real key and mouse events, as a person would.


func _run() -> void:
	if not await _boot():
		return
	var soldier: Soldier = Simulated.find_all(Soldier)[0]
	var code: LineEdit = current_scene.get_node("Menu").get("_code")
	_point_at(soldier.global_position)
	code.grab_focus()
	await _press(KEY_E)
	_check(me.mode == Commander.Mode.TABLE, "typing E in the room code does not possess")
	code.release_focus()
	await _press(KEY_E)
	await _land()
	_check(me.mode == Commander.Mode.POSSESSED, "pointing at a soldier and pressing E possesses it")
	if me.mode != Commander.Mode.POSSESSED:
		quit(1)
		return
	soldier = me.possessed
	_check(not (soldier.get_node("Glow") as Node3D).visible, "the glow does not fill the view of the player inside")
	await _check_player_overhead(me)
	var start := soldier.position
	_key(KEY_W, true)
	await _ticks(20)
	_key(KEY_W, false)
	await _ticks(4)
	_check(soldier.position.x < start.x - 0.3, "W walks toward the enemy base")
	await process_frame
	var locked: Node3D = null
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == me.slot:
			locked = head.get_node("View")
	_check(locked.visible and locked.global_position.distance_to(FocusHead.seat(me.slot)) < 40.0, "the head stays visible at its seat after the soldier moves")
	_check((-locked.global_basis.z).dot(locked.global_position.direction_to(soldier.global_position)) > 0.99, "the head stays locked on the possessed soldier")
	var cam := root.get_camera_3d()
	_key(KEY_SHIFT, true)
	await _ticks(60)
	_check(cam.fov < 26.0, "holding Shift on foot zooms the aim")
	var rig := current_scene.get_node("MacroRig")
	var yaw: float = rig.get("_yaw")
	rig.call("look", Vector2(40, 0))
	_check(absf(float(rig.get("_yaw")) - yaw) < 0.1, "a zoomed aim turns slower")
	_key(KEY_SHIFT, false)
	await _ticks(60)
	_check(absf(cam.fov - Rules.SOLDIER_FOV) < 0.5, "letting go of Shift returns the view")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(0.0, 0.05, 5.0)])
	await _ticks(6)
	await _press(KEY_F)
	_check(me.carry_oil == Rules.CAN, "F scoops oil anywhere along the river")
	var other: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot and s != soldier:
			other = s
	# Face the other soldier away from the aim, so a hop that copied the old look would show.
	other.quaternion = Quaternion(Vector3.UP, -PI * 0.5)
	var kept := other.quaternion
	_look_at(other.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	await _press(KEY_Q)
	await _land()
	_check(me.possessed == other, "aiming at a soldier across the field and pressing Q hops to it")
	_check(other.quaternion.is_equal_approx(kept), "a hop leaves the new soldier facing the way it was")
	soldier = me.possessed
	await _check_gun(me, director)
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.TABLE_HX + 0.5, 0.05, 12.0)])
	await _ticks(6)
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	_check(soldier.position.x >= -Rules.TABLE_HX and soldier.position.y > -0.1, "a soldier cannot walk off the table")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(0.0, 0.05, 5.0)])
	await _ticks(6)
	await _press(KEY_F)
	_check(me.carry_oil == Rules.CAN, "F scoops oil before leaving")
	await _press(KEY_ESCAPE)
	_check(me.mode == Commander.Mode.POSSESSED and current_scene.get_node("Menu").settings_open, "Esc opens the menu and does not leave a soldier")
	await _press(KEY_ESCAPE)
	_look_at(other.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	await _press(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED, "hopping while facing away from your head stays in the soldier")
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()
	_check(me.mode == Commander.Mode.TABLE, "hopping while facing your head returns to the table")
	_check(me.carry_oil == 0, "leaving the soldier drops carried oil")
	var left := false
	for pile: Pickup in Simulated.find_all(Pickup):
		if pile.oil >= 1:
			left = true
	_check(left, "leaving leaves the dropped oil on the table")
	Simulated.send_command(director.debug_hurt_heart, [_enemy_heart(), Rules.GLASS_HP])
	await _ticks(4)
	Simulated.send_command(director.debug_hurt_heart, [_enemy_heart(), Rules.HEART_HP])
	var menu := current_scene.get_node("Menu")
	var deadline := Time.get_ticks_msec() + 5000
	while not (menu.get("_again") as Button).visible and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	_check(str((menu.get("_result") as Label).text).begins_with("You win"), "the winner is told")
	(menu.get("_again") as Button).pressed.emit()
	deadline = Time.get_ticks_msec() + 10000
	while Simulated.find_all(Commander).is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(Simulated.find_all(Commander).size() == 1, "New match starts another match")
	_finish("CONTROLS")


# The possessing player's own head stays over the table and faces the soldier.
func _check_player_overhead(me: Commander) -> void:
	var rig := current_scene.get_node("MacroRig")
	var yaw: float = rig.get("_yaw")
	var view: Node3D = null
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == me.slot:
			view = head.get_node("View")
	_look_at(view.global_position)
	await process_frame
	await process_frame
	var cam := root.get_camera_3d()
	_check(view.visible, "your own head is over the table while you possess a soldier")
	_check((-cam.global_basis.z).dot(cam.global_position.direction_to(view.global_position)) > 0.99, "you can look up at it")
	_check((-view.global_basis.z).dot(view.global_position.direction_to(cam.global_position)) > 0.99, "it looks at your soldier")
	var eyes := view.get_node("Eyes").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var face := eyes.global_transform * eyes.get_aabb().get_center()
	var eye := view.get_node("Eyes/Left") as Node3D
	var gaze := -eye.global_basis.z
	_check(gaze.dot(view.global_basis.y) > 0.9, "its eyes are rolled back while you are away")
	_check(face.distance_to(cam.global_position) < view.global_position.distance_to(cam.global_position), "its face is on the side you see")
	_check(view.global_position.distance_to(FocusHead.seat(me.slot)) < 40.0, "the head stays at its seat")
	rig.set("_yaw", yaw)
	rig.set("_pitch", -0.1)


func _check_gun(me: Commander, director: MatchDirector) -> void:
	var soldier := me.possessed
	var heart := _enemy_heart()
	var chest := Vector3(0.0, 1.6, 0.0)
	# Beside the enemy base, clear of its dome.
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X + 28.0, 0.05, 16.0)])
	await _ticks(6)
	_look_at(heart.position + chest)
	var heart_hp := heart.hp
	var before := heart.glass_hp
	await _shoot(4)
	_check(before - heart.glass_hp == Rules.GUN_DAMAGE, "a click shoots the enemy glass once")
	_check(heart.hp == heart_hp, "the heart stays whole while the glass holds")
	before = heart.glass_hp
	var started := Match.tick
	await _shoot(60)
	var most := ceili((Match.tick - started) / float(Engine.physics_ticks_per_second) / Rules.GUN_RELOAD) + 1
	_check(before - heart.glass_hp >= 2 and before - heart.glass_hp <= most * Rules.CRACK_MOST, "holding fires again after each reload")
	_check(heart.hp == heart_hp, "holding fire still leaves the heart whole")
	Simulated.send_command(director.debug_spawn_soldier, [1])
	await _ticks(6)
	var enemy: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == 1:
			enemy = s
	_check(enemy != null, "an enemy soldier can be spawned for debugging")
	if enemy == null:
		return
	# Close by on the way of the shot, the enemy takes the bullet meant for the heart.
	var between := soldier.position.move_toward(heart.position, 6.0)
	Simulated.send_command(director.debug_teleport, [enemy, Vector3(between.x, 0.05, between.z)])
	await _ticks(30)
	_look_at(enemy.position + Vector3(0.0, 0.6, 0.0))
	before = heart.glass_hp
	var hp := enemy.hp
	await _shoot(4)
	_check(hp - enemy.hp == Rules.GUN_DAMAGE, "a shot hurts the enemy soldier it meets")
	_check(heart.glass_hp == before and heart.hp == heart_hp, "the soldier it meets stops the shot")
	# The enemy can shoot back once the friend stands in sight. Move it off before the block check.
	Simulated.send_command(director.debug_teleport, [enemy, Vector3(Rules.BASE_X - 28.0, 0.05, 20.0)])
	await _ticks(6)
	var friend: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot and s != soldier:
			friend = s
	between = soldier.position.move_toward(heart.position, 6.0)
	Simulated.send_command(director.debug_teleport, [friend, Vector3(between.x, 0.05, between.z)])
	await _ticks(30)
	_look_at(friend.position + Vector3(0.0, 0.6, 0.0))
	hp = friend.hp
	before = heart.glass_hp
	await _shoot(4)
	_check(friend.hp == hp and heart.glass_hp == before and heart.hp == heart_hp, "your own soldier blocks the shot unhurt")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(-Rules.BASE_X + 55.0, 0.05, 14.0)])
	await _ticks(30)
	# The middle of the case, because from here rounds drift by some meters.
	_look_at(heart.position + Vector3(0.0, 16.0, 0.0))
	before = heart.glass_hp
	await _shoot(4)
	await _until(func() -> bool: return heart.glass_hp < before, 2.0)
	_check(heart.glass_hp < before, "a shot goes on until something stops it: the heart is hit from 55 m")
	Simulated.send_command(director.debug_teleport, [friend, Vector3(40.0, 0.05, 20.0)])


func _shoot(ticks: int) -> void:
	await _ticks(30)
	_mouse(true)
	await _ticks(ticks)
	_mouse(false)
	await _ticks(6)
