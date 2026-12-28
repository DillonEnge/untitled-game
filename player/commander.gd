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
var want_trench := false
var mortar_held := false
# True after M on a built mortar, until a click locks the reticle.
var aiming := false
var selected: Soldier
var selected_ride: Humvee
var order_held := false


func _ready() -> void:
	Simulated.on(tick, _tick)
	Simulated.on(Simulated.player_left, _left)
	Simulated.command(order_unit).with_sender()
	Simulated.command(order_haul).with_sender()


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
			if input.trench:
				want_trench = true
			if input.possess and not aiming:
				try_possess_near_focus()
			# A plan key or a mortar aim owns the click. A selected soldier must not walk there.
			var placing := input.plan or input.pipe or input.trench or (input.mortar and not aiming)
			if aiming:
				if input.order and not order_held:
					lock_aim()
			elif input.order and not order_held and not placing:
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
		if (carry_metal > 0 or carry_oil > 0) and possessed != null and is_instance_valid(possessed):
			for director: MatchDirector in Simulated.find_all(MatchDirector):
				director.leave_goods(possessed.position, carry_metal, carry_oil)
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


func send_board(soldier: Soldier, humvee: Humvee) -> void:
	if soldier == null or humvee == null:
		return
	if soldier.team_slot != slot or soldier.possessed_by != 0 or soldier.ride != null:
		return
	if humvee.slot != slot or humvee.driver != null:
		return
	selected = soldier
	selected_ride = null
	soldier.order_board(humvee)


func send_drive(humvee: Humvee, at: Vector3) -> void:
	if humvee == null or humvee.slot != slot or humvee.driver == null:
		return
	selected_ride = humvee
	selected = null
	humvee.order_drive(at)


func send_leave_ride(humvee: Humvee) -> void:
	if humvee == null or humvee.slot != slot or humvee.driver == null:
		return
	humvee.drop()
	selected_ride = null
	selected = null


func order_haul(sender: int, kind: String) -> void:
	if sender != owner_id or mode != Mode.TABLE:
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.raise_haul(slot, kind)


func order_unit(sender: int, kind: String) -> void:
	if sender != owner_id or mode != Mode.TABLE:
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.enqueue(slot, kind)


func assign_crew(soldier: Soldier, mortar: Mortar) -> void:
	if soldier == null or mortar == null:
		return
	if soldier.team_slot != slot or soldier.possessed_by != 0 or soldier.ride != null:
		return
	if mortar.slot != slot or not mortar.built():
		return
	selected = soldier
	mortar.crew = soldier
	soldier.order_move(mortar.position)


func lock_aim() -> void:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if director.aim_mortar(slot, focus):
			aiming = false


# How far something on the table is from the pointer.
func off_focus(at: Vector3) -> float:
	return Vector2(at.x - focus.x, at.z - focus.z).length()


func try_order() -> void:
	if selected != null and (not is_instance_valid(selected) or selected.hp <= 0 or selected.ride != null):
		selected = null
	if selected_ride != null and not is_instance_valid(selected_ride):
		selected_ride = null
	var mine: Soldier = null
	var mine_d := Rules.PICK_RANGE
	for soldier: Soldier in Simulated.find_all(Soldier):
		# A rider sits inside its humvee. A click there is for the humvee.
		if soldier.team_slot != slot or soldier.hp <= 0 or soldier.ride != null:
			continue
		var d := off_focus(soldier.position)
		if d < mine_d:
			mine_d = d
			mine = soldier
	var ride: Humvee = null
	var ride_d := Rules.PICK_RANGE
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot != slot:
			continue
		var d := off_focus(humvee.position)
		if d < ride_d:
			ride_d = d
			ride = humvee
	var post_d := Rules.PICK_RANGE
	if selected != null:
		for mortar: Mortar in Simulated.find_all(Mortar):
			if mortar.slot == slot and mortar.built():
				post_d = minf(post_d, off_focus(mortar.position))
	# The nearest one takes the click, so a selected soldier beside a humvee or a mortar can still be sent to it.
	if mine != null and mine_d <= ride_d and mine_d <= post_d:
		selected = mine
		selected_ride = null
		return
	if ride != null:
		if selected != null and ride.driver == null:
			send_board(selected, ride)
			return
		if ride.driver != null and selected_ride == ride:
			send_leave_ride(ride)
			return
		if ride.driver != null:
			selected_ride = ride
			selected = null
		return
	if selected_ride != null and selected_ride.driver != null:
		send_drive(selected_ride, focus)
		return
	if selected == null:
		return
	var foe: Soldier = null
	var foe_d := Rules.PICK_RANGE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot or soldier.hp <= 0:
			continue
		var d := off_focus(soldier.position)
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
		var d := off_focus(other.position)
		if d < worker_d:
			worker_d = d
			worker = other
	if worker != null:
		selected.order_attack_worker(worker)
		return
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot != slot or not mortar.built():
			continue
		var d := off_focus(mortar.position)
		if d <= Rules.PICK_RANGE:
			assign_crew(selected, mortar)
			return
	selected.order_move(focus)


func do_mine() -> void:
	if not can_act():
		return
	if carry_metal >= Rules.CARRY_CAP:
		return
	for pile: Pickup in Simulated.find_all(Pickup):
		if pile.metal <= 0:
			continue
		if possessed.position.distance_to(pile.position) > Rules.MINE_RANGE:
			continue
		pile.metal -= 1
		carry_metal += 1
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
	for pile: Pickup in Simulated.find_all(Pickup):
		if pile.oil <= 0:
			continue
		if possessed.position.distance_to(pile.position) > Rules.MINE_RANGE:
			continue
		pile.oil -= 1
		carry_oil += 1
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
	# A rider has nothing to steer or shoot with, so it cannot be possessed until it steps out.
	if soldier.team_slot != slot or soldier.ride != null:
		return
	if soldier.possessed_by != 0 and soldier.possessed_by != owner_id:
		return
	# A hop lets go of the old body first, and the new soldier keeps its facing.
	keep_facing = mode == Mode.POSSESSED
	if keep_facing:
		change_mode(Mode.TABLE)
	possessed = soldier
	soldier.possessed_by = owner_id
	soldier.board_for = null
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
		if soldier.team_slot != slot or soldier == possessed or soldier.ride != null:
			continue
		var d := off_focus(soldier.position)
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
		if soldier.team_slot != slot or soldier == possessed or soldier.ride != null:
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
