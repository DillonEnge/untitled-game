class_name Commander
extends SimulatedIdentity

var slot := 0
var mode := 0
var focus := Vector3.ZERO
var spectator_left := 0.0
var possessed: Soldier
var carry_metal := 0
var carry_oil := 0
var bow_charge := 0.0
var want_deliver := false
var want_fire := false
var fire_from := Vector3.ZERO
var strike_held := false


func _ready() -> void:
	Simulated.on(tick, _tick)
	Simulated.on(Simulated.player_left, _left)
	Simulated.command(possess).with_sender()
	Simulated.command(hop).with_sender()
	Simulated.command(leave_body).with_sender()
	Simulated.command(mine).with_sender()
	Simulated.command(scoop_oil).with_sender()
	Simulated.command(deliver).with_sender()
	Simulated.command(fire_bow).with_sender()
	Simulated.command(strike).with_sender()


func _left(player: int) -> void:
	if owner_id != player:
		return
	drop_body()
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			head.queue_free()
	queue_free()


func _tick(delta: float, input: PlayInput) -> void:
	# One strike per press: holding the key would land one every tick.
	var strike_now := input.strike and not strike_held
	strike_held = input.strike
	focus = input.focus
	focus.x = clampf(focus.x, -Rules.TABLE_HX, Rules.TABLE_HX)
	focus.z = clampf(focus.z, -Rules.TABLE_HZ, Rules.TABLE_HZ)
	focus.y = 0.0
	sync_head()
	if mode == 2:
		spectator_left = maxf(0.0, spectator_left - delta)
		if spectator_left <= 0.0:
			mode = 0
		return
	if possessed != null and not is_instance_valid(possessed):
		begin_spectator()
		return
	if possessed != null and possessed.hp <= 0:
		begin_spectator()
		return
	if input.leave and mode == 1:
		drop_body()
	if input.possess and mode == 0:
		try_possess_near_focus()
	if input.hop and mode == 1:
		try_hop(input)
	if mode == 1:
		if input.gather:
			do_mine()
			do_scoop()
		if input.deliver:
			do_deliver()
		if strike_now:
			do_strike()
	if mode == 1 and input.fire:
		bow_charge += delta
	elif bow_charge > 0.0 and mode == 1:
		if bow_charge >= Rules.BOW_CHARGE:
			launch_bow()
		bow_charge = 0.0


func possess(sender: int, soldier: Soldier) -> void:
	if sender != owner_id:
		return
	take_soldier(soldier)


func hop(sender: int, soldier: Soldier) -> void:
	if sender != owner_id or mode != 1:
		return
	take_soldier(soldier)


func leave_body(sender: int) -> void:
	if sender != owner_id:
		return
	drop_body()


func mine(sender: int) -> void:
	if sender != owner_id:
		return
	do_mine()


func scoop_oil(sender: int) -> void:
	if sender != owner_id:
		return
	do_scoop()


func deliver(sender: int) -> void:
	if sender != owner_id:
		return
	do_deliver()


func do_mine() -> void:
	if not can_act() or possessed == null:
		return
	if carry_metal >= Rules.CARRY_CAP:
		return
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining <= 0:
			continue
		if possessed.position.distance_to(deposit.position) > Rules.MINE_RANGE:
			continue
		deposit.remaining -= 1
		carry_metal += 1
		return


func do_scoop() -> void:
	if not can_act() or possessed == null:
		return
	if carry_oil >= Rules.CARRY_CAP:
		return
	for river: OilRiver in Simulated.find_all(OilRiver):
		var bank := Vector3(river.position.x, 0.0, clampf(possessed.position.z, -Rules.RIVER_HZ, Rules.RIVER_HZ))
		if possessed.position.distance_to(bank) > Rules.MINE_RANGE + 1.0:
			continue
		carry_oil += 1
		return


func do_deliver() -> void:
	if not can_act() or possessed == null:
		return
	if possessed.position.distance_to(base_position()) > Rules.BASE_RANGE:
		return
	want_deliver = true


func fire_bow(sender: int) -> void:
	if sender != owner_id:
		return
	launch_bow()


func strike(sender: int) -> void:
	if sender != owner_id:
		return
	do_strike()


func do_strike() -> void:
	if not can_act() or possessed == null:
		return
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			continue
		if possessed.position.distance_to(soldier.position) > Rules.REACH:
			continue
		soldier.apply_hurt(Rules.SHOT_DAMAGE)
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot == slot:
			continue
		if possessed.position.distance_to(machine.position) > Rules.REACH:
			continue
		machine.hurt(Rules.SHOT_DAMAGE)
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot:
			continue
		if possessed.position.distance_to(heart.position) > Rules.REACH:
			continue
		heart.hurt(Rules.SHOT_DAMAGE)


func can_act() -> bool:
	return mode != 2 and spectator_left <= 0.0


func take_soldier(soldier: Soldier) -> void:
	if not can_act() or soldier == null:
		return
	if soldier.team_slot != slot:
		return
	if soldier.possessed_by != 0 and soldier.possessed_by != owner_id:
		return
	drop_body()
	possessed = soldier
	soldier.glowing = true
	soldier.possessed_by = owner_id
	soldier.give_ownership(owner_id)
	mode = 1


func drop_body() -> void:
	if possessed != null and is_instance_valid(possessed):
		possessed.glowing = false
		possessed.possessed_by = 0
		possessed.remove_ownership()
	possessed = null
	if mode == 1:
		mode = 0
	carry_metal = 0
	carry_oil = 0
	bow_charge = 0.0


func begin_spectator() -> void:
	drop_body()
	mode = 2
	spectator_left = Rules.RESPAWN


func try_possess_near_focus() -> void:
	var best: Soldier = null
	var best_d := Rules.PICK_RANGE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != slot or soldier == possessed:
			continue
		var d := Vector2(soldier.position.x, soldier.position.z).distance_to(Vector2(focus.x, focus.z))
		if d < best_d:
			best_d = d
			best = soldier
	if best != null:
		take_soldier(best)


# From inside a body the aim runs almost level, so pick by angle from the crosshair.
func try_hop(input: PlayInput) -> void:
	var look := Quaternion(Vector3.UP, input.yaw) * Quaternion(Vector3.RIGHT, input.pitch) * Vector3(0.0, 0.0, -1.0)
	var best: Soldier = null
	var best_a := Rules.HOP_ANGLE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != slot or soldier == possessed:
			continue
		var to := soldier.position + Vector3(0.0, 0.6 - Rules.EYE_H, 0.0) - possessed.position
		var a := look.angle_to(to)
		if a < best_a:
			best_a = a
			best = soldier
	if best != null:
		take_soldier(best)


func launch_bow() -> void:
	if not can_act() or possessed == null:
		return
	want_fire = true
	fire_from = possessed.position + Vector3(0.0, 1.4, 0.0)
	bow_charge = 0.0


func sync_head() -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != slot:
			continue
		head.stowed = mode == 1 and possessed != null
		# The head stays at its seat and locks onto the soldier being possessed.
		head.aim = possessed.position if head.stowed else focus


func base_position() -> Vector3:
	var x := Rules.BASE_X if slot == 0 else -Rules.BASE_X
	return Vector3(x, 0.0, 0.0)
