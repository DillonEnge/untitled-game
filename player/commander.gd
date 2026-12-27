class_name Commander
extends SimulatedIdentity

# TABLE to POSSESSING to POSSESSED. Leaving flies out through LEAVING, then TABLE.
# A death under control goes to SPECTATING. A hop goes from POSSESSED through POSSESSING again.
enum Mode { TABLE, POSSESSING, POSSESSED, SPECTATING, LEAVING }

var slot := 0
var mode: Mode = Mode.TABLE
var focus := Vector3.ZERO
var spectator_left := 0.0
# Counts up while POSSESSING. The camera flies in over this time.
var possess_time := 0.0
var possessed: Soldier
var carry_metal := 0
var carry_oil := 0
var want_deliver := false
var want_plan := false
var want_pipe := false
# A hop leaves the new soldier facing the way it already was.
var keep_facing := false
# Set when a hop at your head fails for lack of a clear line. The menu reads it.
var leave_blocked := 0.0
var want_mortar := false
var mortar_held := false
var selected: Soldier
var order_held := false


func _ready() -> void:
	Simulated.on(tick, _tick)
	Simulated.on(Simulated.player_left, _left)
	Simulated.command(possess).with_sender()
	Simulated.command(hop).with_sender()
	Simulated.command(leave_body).with_sender()
	Simulated.command(mine).with_sender()
	Simulated.command(scoop_oil).with_sender()
	Simulated.command(deliver).with_sender()
	Simulated.command(order_worker).with_sender()
	Simulated.command(order_soldier).with_sender()
	Simulated.command(order_move).with_sender()
	Simulated.command(order_attack).with_sender()
	Simulated.command(order_crew).with_sender()


func _left(player: int) -> void:
	if owner_id != player:
		return
	change_mode(Mode.TABLE)
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			head.queue_free()
	queue_free()


func _tick(delta: float, input: PlayInput) -> void:
	focus = input.focus
	focus.x = clampf(focus.x, -Rules.TABLE_HX, Rules.TABLE_HX)
	focus.z = clampf(focus.z, -Rules.TABLE_HZ, Rules.TABLE_HZ)
	focus.y = 0.0
	sync_head()
	leave_blocked = maxf(0.0, leave_blocked - delta)
	if possessed != null and (not is_instance_valid(possessed) or possessed.hp <= 0):
		lose_body()
		return
	match mode:
		Mode.TABLE:
			if input.plan:
				want_plan = true
			if input.pipe:
				want_pipe = true
			if input.mortar and not mortar_held:
				want_mortar = true
			mortar_held = input.mortar
			if input.possess:
				try_possess_near_focus()
			if input.order and not order_held:
				try_order()
			order_held = input.order
		Mode.POSSESSING:
			order_held = false
			# A first possession turns the soldier to where the camera will land. A hop leaves its facing alone.
			if not keep_facing:
				possessed.quaternion = Quaternion(Vector3.UP, input.yaw)
			possess_time += delta
			if input.leave:
				change_mode(Mode.TABLE)
			elif possess_time >= Rules.POSSESS_SEC:
				change_mode(Mode.POSSESSED)
		Mode.LEAVING:
			possess_time += delta
			if possess_time >= Rules.POSSESS_SEC:
				change_mode(Mode.TABLE)
		Mode.POSSESSED:
			if input.gather:
				do_mine()
				do_scoop()
			if input.deliver:
				do_deliver()
			if input.hop:
				try_hop(input)
		Mode.SPECTATING:
			spectator_left = maxf(0.0, spectator_left - delta)
			if spectator_left <= 0.0:
				change_mode(Mode.TABLE)


# The only place the mode changes. Leaving a mode undoes it, entering one sets it up.
func change_mode(next: Mode) -> void:
	if mode == Mode.POSSESSED:
		if possessed != null and is_instance_valid(possessed):
			possessed.remove_ownership()
		carry_metal = 0
		carry_oil = 0
	mode = next
	possess_time = 0.0
	match mode:
		Mode.TABLE:
			release_body()
		Mode.POSSESSED:
			# Only now does the soldier obey the player.
			possessed.give_ownership(owner_id)
		Mode.SPECTATING:
			release_body()
			spectator_left = Rules.RESPAWN


func possess(sender: int, soldier: Soldier) -> void:
	if sender != owner_id:
		return
	take_soldier(soldier)


func hop(sender: int, soldier: Soldier) -> void:
	if sender != owner_id or mode != Mode.POSSESSED:
		return
	take_soldier(soldier)


func leave_body(sender: int) -> void:
	# Leaving a soldier you already control is a hop aimed at your own head.
	if sender != owner_id or mode != Mode.POSSESSING:
		return
	change_mode(Mode.TABLE)


func mine(sender: int) -> void:
	if sender != owner_id:
		return
	do_mine()


func scoop_oil(sender: int) -> void:
	if sender != owner_id:
		return
	do_scoop()


func order_worker(sender: int) -> void:
	order_unit(sender, "W")


func order_soldier(sender: int) -> void:
	order_unit(sender, "S")


func order_unit(sender: int, kind: String) -> void:
	if sender != owner_id or mode != Mode.TABLE:
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.enqueue(slot, kind)


func order_move(sender: int, soldier: Soldier, at: Vector3) -> void:
	if sender != owner_id or mode != Mode.TABLE or soldier == null:
		return
	if soldier.team_slot != slot or soldier.possessed_by != 0:
		return
	selected = soldier
	soldier.order_move(at)


func order_attack(sender: int, soldier: Soldier, foe: Soldier) -> void:
	if sender != owner_id or mode != Mode.TABLE or soldier == null or foe == null:
		return
	if soldier.team_slot != slot or soldier.possessed_by != 0 or foe.team_slot == slot:
		return
	selected = soldier
	soldier.order_attack_soldier(foe)


func order_crew(sender: int, soldier: Soldier, mortar: Mortar) -> void:
	if sender != owner_id or mode != Mode.TABLE:
		return
	assign_crew(soldier, mortar)


func assign_crew(soldier: Soldier, mortar: Mortar) -> void:
	if soldier == null or mortar == null:
		return
	if soldier.team_slot != slot or soldier.possessed_by != 0:
		return
	if mortar.slot != slot or not mortar.built():
		return
	selected = soldier
	mortar.crew = soldier
	soldier.order_move(mortar.position)


func try_order() -> void:
	if selected != null and (not is_instance_valid(selected) or selected.hp <= 0):
		selected = null
	var mine: Soldier = null
	var mine_d := Rules.PICK_RANGE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != slot or soldier.hp <= 0:
			continue
		var d := Vector2(soldier.position.x, soldier.position.z).distance_to(Vector2(focus.x, focus.z))
		if d < mine_d:
			mine_d = d
			mine = soldier
	if mine != null:
		selected = mine
		return
	if selected == null:
		return
	var foe: Soldier = null
	var foe_d := Rules.PICK_RANGE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot or soldier.hp <= 0:
			continue
		var d := Vector2(soldier.position.x, soldier.position.z).distance_to(Vector2(focus.x, focus.z))
		if d < foe_d:
			foe_d = d
			foe = soldier
	if foe != null:
		selected.order_attack_soldier(foe)
		return
	var worker: Worker = null
	var worker_d := Rules.PICK_RANGE
	for other: Worker in Simulated.find_all(Worker):
		if other.team_slot == slot or other.hp <= 0:
			continue
		var d := Vector2(other.position.x, other.position.z).distance_to(Vector2(focus.x, focus.z))
		if d < worker_d:
			worker_d = d
			worker = other
	if worker != null:
		selected.order_attack_worker(worker)
		return
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot != slot or not mortar.built():
			continue
		var d := Vector2(mortar.position.x, mortar.position.z).distance_to(Vector2(focus.x, focus.z))
		if d <= Rules.PICK_RANGE:
			assign_crew(selected, mortar)
			return
	selected.order_move(focus)


func deliver(sender: int) -> void:
	if sender != owner_id:
		return
	do_deliver()


func do_mine() -> void:
	if not can_act():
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
	if not can_act():
		return
	if carry_oil >= Rules.CARRY_CAP:
		return
	for river: OilRiver in Simulated.find_all(OilRiver):
		if absf(possessed.position.x - river.position.x) > Rules.RIVER_HX + Rules.MINE_RANGE:
			continue
		carry_oil += 1
		return


func do_deliver() -> void:
	if not can_act():
		return
	if possessed.position.distance_to(base_position()) <= Rules.BASE_RANGE:
		want_deliver = true
		return
	if carry_metal <= 0 or absf(possessed.position.x) > Rules.RIVER_HX + Rules.MINE_RANGE:
		return
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot != slot or bridge.built():
			continue
		if absf(possessed.position.z - bridge.position.z) > Rules.BRIDGE_HZ + Rules.MINE_RANGE:
			continue
		bridge.add_metal(carry_metal)
		carry_metal = 0
		return


func can_act() -> bool:
	return mode == Mode.POSSESSED and possessed != null


func take_soldier(soldier: Soldier) -> void:
	if soldier == null or mode == Mode.POSSESSING or mode == Mode.LEAVING or mode == Mode.SPECTATING:
		return
	if soldier.team_slot != slot:
		return
	if soldier.possessed_by != 0 and soldier.possessed_by != owner_id:
		return
	# A hop lets go of the old body first, and the new soldier keeps its facing.
	keep_facing = mode == Mode.POSSESSED
	if keep_facing:
		change_mode(Mode.TABLE)
	possessed = soldier
	soldier.possessed_by = owner_id
	change_mode(Mode.POSSESSING)


func release_body() -> void:
	if possessed != null and is_instance_valid(possessed):
		possessed.possessed_by = 0
	possessed = null


# The lockout is for losing a soldier under control. One that dies before the camera lands only sends the player back.
func lose_body() -> void:
	change_mode(Mode.SPECTATING if mode == Mode.POSSESSED else Mode.TABLE)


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
# Aiming at your own head, the player watching from the seat, hops you back to the table.
func try_hop(input: PlayInput) -> void:
	var look := Quaternion(Vector3.UP, input.yaw) * Quaternion(Vector3.RIGHT, input.pitch) * Vector3(0.0, 0.0, -1.0)
	var eye := possessed.position + Vector3(0.0, Rules.EYE_H, 0.0)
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
	var to_head := FocusHead.seat(slot) - eye
	var head_a := look.angle_to(to_head)
	var head_limit := maxf(Rules.HOP_ANGLE, atan(Rules.HEAD_HALF / maxf(to_head.length(), 1.0)))
	if head_a < head_limit and (best == null or head_a <= best_a):
		# Fog sits on the ground, so the way out stays shut until it lifts.
		var open := false
		for rules: Rules in Simulated.find_all(Rules):
			open = rules.weather != Rules.Weather.FOG and rules.clear_line(eye, FocusHead.seat(slot))
		if open:
			change_mode(Mode.LEAVING)
		else:
			leave_blocked = 2.0
		return
	if best != null:
		take_soldier(best)


func sync_head() -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != slot:
			continue
		# The head stays at its seat and locks onto the soldier being possessed.
		head.aim = possessed.position if possessed != null else focus


func base_position() -> Vector3:
	var x := Rules.BASE_X if slot == 0 else -Rules.BASE_X
	return Vector3(x, 0.0, 0.0)
