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
# In liters.
var carry_oil := 0
var want_deliver := false
# A hop leaves the new soldier facing the way it already was.
var keep_facing := false
# The signal to the possessed soldier, 1 for all of it. Without any the player is thrown back to the table.
var link := 1.0
# True while thick cloud or fog drains it.
var fogged := false
# Seconds until the view has cleared after a cut.
var cut_left := 0.0
# Set when a soldier in thick cloud or fog could not be possessed. The HUD reads it.
var refused := 0.0
# E also possesses from the table, so on foot it counts only after it was let go once.
var use_held := true
var squad_held := false
var deploy_held := false


func _ready() -> void:
	Simulated.on(tick, _tick)
	Simulated.on(Simulated.player_left, _left)
	Simulated.command(order_unit).with_sender()
	Simulated.command(cancel_unit).with_sender()
	Simulated.command(order_plan).with_sender()
	Simulated.command(order_trench).with_sender()
	Simulated.command(order_unplan).with_sender()
	Simulated.command(order_rally).with_sender()
	Simulated.command(order_aim).with_sender()
	Simulated.command(take_unit).with_sender()
	Simulated.command(send_move).with_sender()
	Simulated.command(send_hold).with_sender()
	Simulated.command(send_attack).with_sender()
	Simulated.command(send_attack_worker).with_sender()
	Simulated.command(send_deploy).with_sender()
	Simulated.command(send_mine).with_sender()
	Simulated.command(send_take).with_sender()
	Simulated.command(send_build).with_sender()
	Simulated.command(send_dig).with_sender()
	Simulated.command(send_walk).with_sender()
	Simulated.command(send_rest).with_sender()
	Simulated.command(send_board).with_sender()
	Simulated.command(send_drive).with_sender()
	Simulated.command(send_leave_ride).with_sender()
	Simulated.command(show_ping).with_sender()
	Simulated.command(show_emote).with_sender()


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
	sync_head(delta)
	cut_left = maxf(0.0, cut_left - delta)
	refused = maxf(0.0, refused - delta)
	if possessed != null and (not is_instance_valid(possessed) or possessed.hp <= 0):
		lose_body()
		return
	match mode:
		Mode.POSSESSING:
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
			fogged = in_fog(possessed)
			link = clampf(link + (-delta / Rules.LINK_DRAIN if fogged else delta / Rules.LINK_MEND), 0.0, 1.0)
			if link <= 0.0:
				cut_off()
				return
			if input.gather:
				do_mine()
				do_scoop()
			if input.deliver:
				do_deliver()
			if input.use and not use_held:
				do_ride()
			use_held = input.use
			if input.squad and not squad_held:
				do_squad()
			squad_held = input.squad
			if input.deploy and not deploy_held and possessed.ride is Mlrs:
				(possessed.ride as Mlrs).toggle()
			deploy_held = input.deploy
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
			if possessed.ride != null and is_instance_valid(possessed.ride):
				possessed.ride.remove_ownership()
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
			if possessed.ride != null and is_instance_valid(possessed.ride):
				possessed.ride.give_ownership(owner_id)
			use_held = true
			squad_held = true
			deploy_held = true
		Mode.SPECTATING:
			release_body()
			spectator_left = Rules.RESPAWN


# Table orders. Each one names a single unit, so a player with several selected sends one for each.
func at_table(sender: int) -> bool:
	return sender == owner_id and mode == Mode.TABLE


func can_order(sender: int, soldier: Soldier) -> bool:
	return at_table(sender) and soldier != null and soldier.team_slot == slot and soldier.hp > 0 and soldier.possessed_by == 0 and soldier.ride == null


func can_drive(sender: int, humvee: Humvee) -> bool:
	return at_table(sender) and humvee != null and humvee.slot == slot and humvee.driver != null


func on_table(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -Rules.TABLE_HX, Rules.TABLE_HX), 0.0, clampf(at.z, -Rules.TABLE_HZ, Rules.TABLE_HZ))


func take_unit(sender: int, soldier: Soldier) -> void:
	if at_table(sender):
		take_soldier(soldier)


func send_move(sender: int, soldier: Soldier, at: Vector3) -> void:
	if can_order(sender, soldier):
		soldier.order_move(on_table(at))


func send_hold(sender: int, soldier: Soldier) -> void:
	if can_order(sender, soldier):
		soldier.board_for = null
		soldier.change_duty(Soldier.Duty.HOLD)


func send_attack(sender: int, soldier: Soldier, foe: Soldier) -> void:
	if can_order(sender, soldier) and foe != null and foe.team_slot != slot:
		soldier.order_attack_soldier(foe)


func send_attack_worker(sender: int, soldier: Soldier, foe: Worker) -> void:
	if can_order(sender, soldier) and foe != null and foe.team_slot != slot:
		soldier.order_attack_worker(foe)


# Worker tasks.
func can_task(sender: int, worker: Worker) -> bool:
	return at_table(sender) and worker != null and worker.team_slot == slot and worker.hp > 0


func send_mine(sender: int, worker: Worker, deposit: Deposit) -> void:
	if can_task(sender, worker) and deposit != null and deposit.remaining > 0:
		worker.order_mine(deposit)


func send_take(sender: int, worker: Worker, drop: Pickup) -> void:
	if can_task(sender, worker) and drop != null and drop.metal > 0:
		worker.order_take(drop)


func send_build(sender: int, worker: Worker, kind: String) -> void:
	if can_task(sender, worker) and (kind == "B" or kind == "P" or kind == "M" or kind == "T"):
		worker.give_task(kind)


func send_dig(sender: int, worker: Worker, trench: Trench) -> void:
	if can_task(sender, worker) and trench != null and trench.slot == slot and not trench.built():
		worker.order_dig(trench)


func send_walk(sender: int, worker: Worker, at: Vector3) -> void:
	if can_task(sender, worker):
		worker.order_walk(on_table(at))


func send_rest(sender: int, worker: Worker) -> void:
	if can_task(sender, worker):
		worker.give_task("")


# Raises the pod to fire, or lowers it to drive.
func send_deploy(sender: int, mlrs: Mlrs) -> void:
	if can_drive(sender, mlrs):
		mlrs.toggle()


func send_board(sender: int, soldier: Soldier, humvee: Humvee) -> void:
	if can_order(sender, soldier) and humvee != null and humvee.slot == slot and humvee.boardable():
		soldier.order_board(humvee)


func send_drive(sender: int, humvee: Humvee, at: Vector3) -> void:
	if can_drive(sender, humvee):
		humvee.order_drive(on_table(at))
		humvee.serves = null
		# Sent to a launcher, it keeps bringing it arms.
		if not humvee is Mlrs and humvee.flat(at) > 1.0:
			for director: MatchDirector in Simulated.find_all(MatchDirector):
				humvee.serves = director.launcher_at(slot, at)


func send_leave_ride(sender: int, humvee: Humvee) -> void:
	if can_drive(sender, humvee):
		humvee.drop()


func order_plan(sender: int, kind: String, at: Vector3) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.plan(slot, kind, at)


# Trenches end to end along this line.
func order_trench(sender: int, from: Vector3, to: Vector3) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.plan_trenches(slot, on_table(from), on_table(to))


# Takes back the trench plan here, before any metal is in it.
func order_unplan(sender: int, at: Vector3) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		var trench := director.trench_plan(slot, at)
		if trench != null and trench.metal == 0:
			trench.queue_free()


# New soldiers walk here from the forge.
func order_rally(sender: int, at: Vector3) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.set_rally(slot, on_table(at))


func cancel_unit(sender: int, index: int) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.cancel(slot, index)


func order_aim(sender: int, at: Vector3) -> void:
	if not at_table(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		if director.aim_mlrs(slot, at):
			call_crew(director.built_mlrs(slot))


func order_unit(sender: int, kind: String) -> void:
	if sender != owner_id or mode != Mode.TABLE:
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.enqueue(slot, kind)


# An aimed MLRS with nobody in it gets the nearest soldier that has no order, unless one is on its way.
func call_crew(mlrs: Mlrs) -> void:
	if mlrs == null or mlrs.driver != null:
		return
	var best: Soldier = null
	var best_d := 1000.0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.board_for == mlrs:
			return
		if soldier.team_slot != slot or soldier.hp <= 0 or soldier.possessed_by != 0 or soldier.ride != null or soldier.duty != Soldier.Duty.HOLD:
			continue
		var d := soldier.flat(mlrs.position)
		if d < best_d:
			best_d = d
			best = soldier
	if best != null:
		best.order_board(mlrs)


func pile_near(oil: bool) -> Pickup:
	for pile: Pickup in Simulated.find_all(Pickup):
		if (pile.oil if oil else pile.metal) > 0 and possessed.position.distance_to(pile.position) <= Rules.MINE_RANGE:
			return pile
	return null


func deposit_near() -> Deposit:
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining > 0 and possessed.position.distance_to(deposit.position) <= Rules.MINE_RANGE:
			return deposit
	return null


func river_near() -> bool:
	return absf(Rules.bank(possessed.position)) <= Rules.RIVER_HX + Rules.MINE_RANGE


func do_mine() -> void:
	if not can_act() or carry_metal >= Rules.CARRY_CAP:
		return
	var pile := pile_near(false)
	if pile != null:
		pile.metal -= 1
		carry_metal += 1
		return
	var deposit := deposit_near()
	if deposit != null:
		deposit.remaining -= 1
		carry_metal += 1


func do_scoop() -> void:
	if not can_act() or carry_oil >= Rules.CAN:
		return
	var pile := pile_near(true)
	if pile != null:
		var taken := mini(pile.oil, Rules.CAN - carry_oil)
		pile.oil -= taken
		carry_oil += taken
	elif river_near():
		carry_oil = Rules.CAN


# The bridge plan of this side that the possessed soldier stands beside.
func bridge_near() -> Bridge:
	if absf(Rules.bank(possessed.position)) > Rules.BRIDGE_HX + Rules.MINE_RANGE:
		return null
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == slot and not bridge.built() and absf(possessed.position.z - bridge.position.z) <= Rules.BRIDGE_HZ + Rules.MINE_RANGE:
			return bridge
	return null


func do_deliver() -> void:
	if not can_act():
		return
	if possessed.position.distance_to(base_position()) <= Rules.BASE_RANGE:
		want_deliver = true
		return
	var bridge := bridge_near()
	if carry_metal > 0 and bridge != null:
		bridge.add_metal(carry_metal)
		carry_metal = 0


# The empty humvee of this side that the possessed soldier could get into. The prompts on foot read it too.
func ride_near() -> Humvee:
	var best: Humvee = null
	var best_d := Rules.HUMVEE_BOARD + 1.0
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot != slot or not humvee.boardable():
			continue
		var d := possessed.flat(humvee.position)
		if d < best_d:
			best_d = d
			best = humvee
	return best


# Gets into an empty humvee of this side, or out of the one being driven.
func do_ride() -> void:
	if not can_act():
		return
	if possessed.ride != null:
		possessed.ride.drop()
		return
	var best := ride_near()
	if best != null:
		best.take(possessed)


# Calls near soldiers to follow. With a squad already following, it sends them back to holding.
func do_squad() -> void:
	if not can_act():
		return
	var led := false
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.duty == Soldier.Duty.FOLLOW and soldier.leader == possessed:
			soldier.change_duty(Soldier.Duty.HOLD)
			led = true
	if led:
		return
	var count := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != slot or soldier == possessed or soldier.hp <= 0 or soldier.ride != null:
			continue
		if possessed.flat(soldier.position) > Rules.SQUAD_RANGE:
			continue
		var side := 1.0 if count % 2 == 0 else -1.0
		soldier.follow(possessed, side * Rules.SQUAD_GAP * float(count / 2 + 1))
		count += 1


# Marks a spot on the table that both players see. It cannot be repeated until most of the last one is over.
func show_ping(sender: int, at: Vector3) -> void:
	# Written so a coordinate that is not a number fails it too.
	if sender != owner_id or not (absf(at.x) < 1000.0 and absf(at.z) < 1000.0):
		return
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != slot or head.ping_left > Rules.PING_SEC - 1.0:
			continue
		head.ping_at = Vector3(clampf(at.x, -Rules.TABLE_HX, Rules.TABLE_HX), 0.0, clampf(at.z, -Rules.TABLE_HZ, Rules.TABLE_HZ))
		head.ping_left = Rules.PING_SEC


# The giant head nods, shakes, or laughs. One gesture at a time.
func show_emote(sender: int, kind: int) -> void:
	if sender != owner_id or kind < 1 or kind > 3:
		return
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != slot or head.emote_left > 0.0:
			continue
		head.emote = kind
		head.emote_left = Rules.EMOTE_SEC


func can_act() -> bool:
	return mode == Mode.POSSESSED and possessed != null


func take_soldier(soldier: Soldier) -> void:
	if soldier == null or mode == Mode.POSSESSING or mode == Mode.LEAVING or mode == Mode.SPECTATING:
		return
	if soldier.team_slot != slot:
		return
	if soldier.possessed_by != 0 and soldier.possessed_by != owner_id:
		return
	if cut_left > 0.0:
		return
	if in_fog(soldier):
		refused = 2.0
		return
	# A hop lets go of the old body first, and the new soldier keeps its facing.
	keep_facing = mode == Mode.POSSESSED
	# A hop takes the signal along as it is.
	if not keep_facing:
		link = 1.0
	fogged = false
	if keep_facing:
		# The squad goes over to the new body.
		for other: Soldier in Simulated.find_all(Soldier):
			if other != soldier and other.duty == Soldier.Duty.FOLLOW and other.leader == possessed:
				other.leader = soldier
		soldier.change_duty(Soldier.Duty.HOLD)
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


func look_way(yaw: float, pitch: float) -> Vector3:
	return Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, -1.0)


# From inside a body the aim runs almost level, so pick by angle from the crosshair.
func hop_target(look: Vector3) -> Soldier:
	var best: Soldier = null
	var best_a := Rules.HOP_ANGLE
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != slot or soldier == possessed:
			continue
		var a := look.angle_to(soldier.position + Vector3(0.0, 0.6 - Rules.EYE_H, 0.0) - possessed.position)
		if a < best_a:
			best_a = a
			best = soldier
	return best


# True when the look rests on your own head, nearer than on any soldier.
func faces_head(look: Vector3) -> bool:
	var to_head := FocusHead.seat(slot) - possessed.position - Vector3(0.0, Rules.EYE_H, 0.0)
	var angle := look.angle_to(to_head)
	if angle >= maxf(Rules.HOP_ANGLE, atan(Rules.HEAD_HALF / maxf(to_head.length(), 1.0))):
		return false
	var soldier := hop_target(look)
	return soldier == null or angle <= look.angle_to(soldier.position + Vector3(0.0, 0.6 - Rules.EYE_H, 0.0) - possessed.position)


# Thick cloud or fog between a soldier and its player's head. Walls and trees let the signal through.
func in_fog(soldier: Soldier) -> bool:
	for air: Air in Simulated.find_all(Air):
		return air.depth(soldier.position + Vector3(0.0, Rules.EYE_H, 0.0), FocusHead.seat(slot)) >= Air.HIDES
	return false


# The signal is gone. The soldier lives on and holds its ground.
func cut_off() -> void:
	possessed.change_duty(Soldier.Duty.HOLD)
	cut_left = Rules.CUT_SEC
	fogged = false
	change_mode(Mode.TABLE)


# Aiming at your own head, the player watching from the seat, hops you back to the table. That works in any weather.
func try_hop(input: PlayInput) -> void:
	var look := look_way(input.yaw, input.pitch)
	if faces_head(look):
		change_mode(Mode.LEAVING)
		return
	var best := hop_target(look)
	if best != null:
		take_soldier(best)


func sync_head(delta: float) -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot != slot:
			continue
		head.ping_left = maxf(0.0, head.ping_left - delta)
		head.emote_left = maxf(0.0, head.emote_left - delta)
		# The head stays at its seat and locks onto the soldier being possessed. At the table it looks at a ping.
		head.aim = possessed.position if possessed != null else (head.ping_at if head.ping_left > 0.0 else focus)


func base_position() -> Vector3:
	var x := Rules.BASE_X if slot == 0 else -Rules.BASE_X
	return Vector3(x, 0.0, 0.0)
