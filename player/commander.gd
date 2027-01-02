class_name Commander
extends SimulatedIdentity

# TABLE to POSSESSING to POSSESSED. Leaving flies out through LEAVING, then TABLE.
# A death under control goes to SPECTATING. A hop goes from POSSESSED through POSSESSING again.
enum Mode { TABLE, POSSESSING, POSSESSED, SPECTATING, LEAVING }

# An order on its way to a unit.
class Spoken:
	var what := ""
	var left := 0.0
	var soldier: Soldier
	var worker: Worker
	var humvee: Humvee
	var foe: Soldier
	var hand: Worker
	var deposit: Deposit
	var drop: Pickup
	var trench: Trench
	var kind := ""
	# Waits until the unit is done with what it does now.
	var after := false
	var at := Vector3.ZERO
	var aim := Vector3.ZERO

	func _init(order: String) -> void:
		what = order


var slot := 0
# Orders spoken and not yet heard, oldest first, and how long one takes. Tests set it to 0.
var spoken: Array[Spoken] = []
var hear_sec: float = Rules.HEAR_SEC
# Orders the units have heard and do one after the other. While chains is true, a new one goes to the end of these.
var waiting: Array[Spoken] = []
var chains := false
# Whether the player holds the key of the microphone down.
var talks := false
# The player whose machine plays this side as a bot, or 0. See bot/bot.gd.
var bot_of := 0
# How far the shots of a bot stray at most, in radians.
var bot_stray := 0.0
var mode: Mode = Mode.TABLE
var focus := Vector3.ZERO
# What a bot looks at from its seat. Its head turns there.
var watched := Vector3.ZERO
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
var plant_held := false
var fire_held := false
var all_held := false
# The match ends on the next tick, see MatchDirector.tick_resign().
var gave_up := false
# Walking in, shaking hands or dying. Set by MatchDirector.tick_stage().
var away := false
# Their machine shows the table, and they would rather skip what they see now.
var here := false
var hurry := false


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
	Simulated.command(send_fire).with_sender()
	Simulated.command(send_mine).with_sender()
	Simulated.command(send_take).with_sender()
	Simulated.command(send_build).with_sender()
	Simulated.command(send_dig).with_sender()
	Simulated.command(send_walk).with_sender()
	Simulated.command(send_operate).with_sender()
	Simulated.command(send_boil).with_sender()
	Simulated.command(order_burst).with_sender()
	Simulated.command(send_chain).with_sender()
	Simulated.command(talk).with_sender()
	Simulated.command(send_squad).with_sender()
	Simulated.command(send_board_worker).with_sender()
	Simulated.command(send_rest).with_sender()
	Simulated.command(send_board).with_sender()
	Simulated.command(send_drive).with_sender()
	Simulated.command(send_build_ride).with_sender()
	Simulated.command(send_leave_ride).with_sender()
	Simulated.command(steer).with_sender()
	Simulated.command(plant).with_sender()
	Simulated.command(send_plant).with_sender()
	Simulated.command(gaze).with_sender()
	Simulated.command(step_out).with_sender()
	Simulated.command(show_ping).with_sender()
	Simulated.command(show_emote).with_sender()
	Simulated.command(resign).with_sender()
	Simulated.command(show_up).with_sender()


func _left(player: int) -> void:
	if owner_id != player:
		return
	change_mode(Mode.TABLE)
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			head.queue_free()
	queue_free()


func _tick(delta: float, input: PlayInput) -> void:
	# The match hands a bot's side the pointer and keys of the player it plays against. They are not its own.
	focus = input.focus if bot_of == 0 else focus.lerp(watched, minf(1.0, delta * 4.0))
	focus.x = clampf(focus.x, -Rules.TABLE_HX, Rules.TABLE_HX)
	focus.z = clampf(focus.z, -Rules.TABLE_HZ, Rules.TABLE_HZ)
	focus.y = 0.0
	sync_head(delta)
	cut_left = maxf(0.0, cut_left - delta)
	refused = maxf(0.0, refused - delta)
	for order in spoken:
		order.left -= delta
	while not spoken.is_empty() and spoken[0].left <= 0.0:
		carry_out(spoken.pop_front())
	tick_waiting()
	if possessed != null and (not is_instance_valid(possessed) or possessed.hp <= 0):
		lose_body()
		return
	match mode:
		Mode.POSSESSING:
			# A first possession turns the soldier to where the camera will land. A hop leaves its facing alone.
			if not keep_facing and bot_of == 0:
				possessed.quaternion = Quaternion(Vector3.UP, input.yaw)
			possess_time += delta
			if input.leave and bot_of == 0:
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
			if bot_of != 0:
				return
			if input.gather:
				do_mine()
				do_scoop()
			if input.deliver:
				do_deliver()
			if input.use and not use_held:
				do_ride()
			use_held = input.use
			if input.plant and not plant_held:
				if possessed.ride != null:
					do_swap()
				else:
					do_plant()
			plant_held = input.plant
			if input.squad and not squad_held:
				do_squad()
			squad_held = input.squad
			if input.deploy and not deploy_held and possessed.ride is Mlrs:
				(possessed.ride as Mlrs).toggle()
			deploy_held = input.deploy
			var launcher := possessed.ride as Mlrs
			if launcher != null and launcher.state == Mlrs.State.DEPLOYED:
				if input.fire and not fire_held:
					launcher.fire(false)
				if input.deliver and not all_held:
					launcher.fire(true)
			fire_held = input.fire
			all_held = input.deliver
			if input.hop:
				try_hop(input)
		Mode.SPECTATING:
			spectator_left = maxf(0.0, spectator_left - delta)
			if spectator_left <= 0.0:
				# The last of the signal is gone, as after a cut.
				cut_left = Rules.CUT_SEC
				change_mode(Mode.TABLE)


# The only place the mode changes. Leaving a mode undoes it, entering one sets it up.
func change_mode(next: Mode) -> void:
	if mode == Mode.POSSESSED:
		if possessed != null and is_instance_valid(possessed):
			possessed.remove_ownership()
			if possessed.ride != null and is_instance_valid(possessed.ride) and possessed.ride.driver == possessed:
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
			if bot_of != 0:
				do_squad()
			else:
				possessed.give_ownership(owner_id)
				if possessed.ride != null and is_instance_valid(possessed.ride) and possessed.ride.driver == possessed:
					possessed.ride.give_ownership(owner_id)
				lead_squad()
			use_held = true
			squad_held = true
			deploy_held = true
			plant_held = true
			fire_held = true
			all_held = true
		Mode.SPECTATING:
			release_body()
			spectator_left = Rules.RESPAWN


# Table orders. Each one names a single unit, so a player with several selected sends one for each.
func at_table(sender: int) -> bool:
	return (sender == owner_id or bot_of != 0 and sender == bot_of) and mode == Mode.TABLE and not away


# Orders reach the field from the table, and by radio from inside a soldier.
func on_radio(sender: int) -> bool:
	return at_table(sender) or (sender == owner_id or bot_of != 0 and sender == bot_of) and mode == Mode.POSSESSED and not away


# Who a soldier it steps into belongs to. 0 would mean nobody.
func player() -> int:
	return MatchDirector.BOT if bot_of != 0 else owner_id


# A bot has no keys. It says where the soldier it is in walks to, and what spot that one shoots at.
func steer(sender: int, to: Vector3, at: Vector3, fire: bool) -> void:
	if bot_of == 0 or sender != bot_of or not can_act() or possessed.ride != null:
		return
	if possessed.duty != Soldier.Duty.STEERED:
		possessed.change_duty(Soldier.Duty.STEERED)
	possessed.goal = on_table(to)
	possessed.mark = at
	possessed.firing = fire
	possessed.stray = bot_stray


# The key for it, for a bot.
func plant(sender: int) -> void:
	if bot_of != 0 and sender == bot_of:
		do_plant()


func gaze(sender: int, at: Vector3) -> void:
	if bot_of != 0 and sender == bot_of:
		watched = at


# A bot goes back to the table, as a player does by a hop at their own head.
func step_out(sender: int) -> void:
	if bot_of != 0 and sender == bot_of and mode == Mode.POSSESSED:
		change_mode(Mode.LEAVING)


# Orders are spoken into the microphone. Its wire carries them to the field, so clouds and fog never stop one.
# From anywhere, a soldier included.
func resign(sender: int) -> void:
	if sender == owner_id and bot_of == 0:
		gave_up = true


func show_up(sender: int, skip: bool) -> void:
	if sender == owner_id:
		here = true
		hurry = hurry or skip


func hears(sender: int) -> bool:
	if not on_radio(sender):
		return false
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot and head.speak_left <= 0.0:
			head.speak_left = Rules.SPEAK_SEC
	return true


# The player holds the key of the microphone and talks this loud, or with -1 lets go of it.
func talk(sender: int, loud: int) -> void:
	if sender != owner_id or bot_of != 0:
		return
	talks = loud >= 0 and on_radio(sender)
	for head: FocusHead in Simulated.find_all(FocusHead):
		if head.slot == slot:
			head.loud = clampi(loud, 0, FocusHead.LOUDEST)


func can_order(sender: int, soldier: Soldier) -> bool:
	return soldier != null and soldier.team_slot == slot and soldier.hp > 0 and soldier.possessed_by == 0 and soldier.ride == null and hears(sender)


func can_drive(sender: int, humvee: Humvee) -> bool:
	return humvee != null and humvee.slot == slot and humvee.driver != null and hears(sender)


func on_table(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -Rules.TABLE_HX, Rules.TABLE_HX), 0.0, clampf(at.z, -Rules.TABLE_HZ, Rules.TABLE_HZ))


func take_unit(sender: int, soldier: Soldier) -> void:
	if at_table(sender):
		take_soldier(soldier)


func send_move(sender: int, soldier: Soldier, at: Vector3) -> void:
	if can_order(sender, soldier):
		var order := Spoken.new("move")
		order.soldier = soldier
		order.at = on_table(at)
		speak(order)


func send_hold(sender: int, soldier: Soldier) -> void:
	if can_order(sender, soldier):
		var order := Spoken.new("hold")
		order.soldier = soldier
		speak(order)


func send_attack(sender: int, soldier: Soldier, foe: Soldier) -> void:
	if can_order(sender, soldier) and foe != null and foe.team_slot != slot:
		var order := Spoken.new("attack")
		order.soldier = soldier
		order.foe = foe
		speak(order)


func send_attack_worker(sender: int, soldier: Soldier, foe: Worker) -> void:
	if can_order(sender, soldier) and foe != null and foe.team_slot != slot:
		var order := Spoken.new("attack")
		order.soldier = soldier
		order.hand = foe
		speak(order)


# The soldier walks to this spot and plants its charge toward the other one.
func send_plant(sender: int, soldier: Soldier, at: Vector3, foe: Vector3) -> void:
	if can_order(sender, soldier) and soldier.charge:
		var order := Spoken.new("plant")
		order.soldier = soldier
		order.at = on_table(at)
		order.aim = on_table(foe)
		speak(order)


# The orders after this one are added to what the units have to do, until it is sent again with false.
func send_chain(sender: int, on: bool) -> void:
	if sender == owner_id or bot_of != 0 and sender == bot_of:
		chains = on


# Puts a soldier into a squad, or with 0 out of it.
func send_squad(sender: int, soldier: Soldier, number: int) -> void:
	if can_order(sender, soldier) and number >= 0 and number < 1000:
		soldier.squad = number


# The rest of the squad goes with the one the player steps into.
func lead_squad() -> void:
	if possessed.squad == 0 or possessed.ride != null:
		return
	var count := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier != possessed and soldier.team_slot == slot and soldier.squad == possessed.squad and soldier.hp > 0 and soldier.ride == null and soldier.belt <= 0.0:
			soldier.follow(possessed, (1.0 if count % 2 == 0 else -1.0) * Rules.SQUAD_GAP * float(count / 2 + 1))
			count += 1


func speak(order: Spoken) -> void:
	order.after = chains
	order.left = hear_sec
	if hear_sec <= 0.0:
		carry_out(order)
	else:
		spoken.append(order)


# The unit hears it. An order that does not wait takes the place of all that did.
func carry_out(order: Spoken) -> void:
	var unit := who(order)
	if unit != null:
		if order.after:
			if waiting.size() < 400:
				waiting.append(order)
			return
		forget(unit)
	act(order)


func who(order: Spoken) -> Node3D:
	if is_instance_valid(order.worker):
		return order.worker
	if is_instance_valid(order.soldier):
		return order.soldier
	if is_instance_valid(order.humvee):
		return order.humvee
	return null


func forget(unit: Node3D) -> void:
	for i in range(waiting.size() - 1, -1, -1):
		if who(waiting[i]) == unit:
			waiting.remove_at(i)


# Gives each unit that is done its next order.
func tick_waiting() -> void:
	if waiting.is_empty():
		return
	var asked: Array[Node3D] = []
	var next: Array[int] = []
	for i in range(waiting.size() - 1, -1, -1):
		if who(waiting[i]) == null:
			waiting.remove_at(i)
	for i in waiting.size():
		var unit := who(waiting[i])
		if asked.has(unit):
			continue
		asked.append(unit)
		# All are asked before one of them goes, or a squad would break up.
		if done(unit):
			next.append(i)
	for i in range(next.size() - 1, -1, -1):
		act(waiting.pop_at(next[i]))


func done(unit: Node3D) -> bool:
	if unit is Worker:
		var worker := unit as Worker
		# Mining never ends, so it counts as done once a load is home.
		return worker.belt <= 0.0 and worker.ride == null and (worker.idle() or (worker.task == "O" or worker.task == "S") and worker.loads > 0 and worker.carry_metal == 0)
	if unit is Humvee:
		return parked(unit as Humvee)
	var soldier := unit as Soldier
	if soldier.squad == 0:
		return at_ease(soldier)
	for mate: Soldier in Simulated.find_all(Soldier):
		if mate.team_slot == slot and mate.squad == soldier.squad and mate.hp > 0 and mate.possessed_by == 0 and mate.ride == null and mate.belt <= 0.0 and not at_ease(mate):
			return false
	return at_ease(soldier)


func at_ease(soldier: Soldier) -> bool:
	return soldier.belt <= 0.0 and soldier.ride == null and soldier.possessed_by == 0 and soldier.board_for == null and soldier.duty == Soldier.Duty.HOLD


# It waits for those who are on their way to get in, and ends a run of supplies with a load brought.
func parked(humvee: Humvee) -> bool:
	if humvee.driver == null or humvee.belt > 0.0 or humvee.duty != Humvee.Duty.HOLD or humvee.coming() > 0 or humvee.driver.possessed_by != 0:
		return false
	if humvee is Mlrs:
		var mlrs := humvee as Mlrs
		return mlrs.due == 0 and mlrs.state != Mlrs.State.DEPLOYING and mlrs.state != Mlrs.State.PACKING
	return humvee.serves == null and humvee.haul == Vector3.ZERO and humvee.builds == "" or humvee.loads > 0


# Meanwhile the unit or its target may have died, or the player may have stepped into it.
func act(order: Spoken) -> void:
	if order.what == "aim":
		for director: MatchDirector in Simulated.find_all(MatchDirector):
			if director.aim_mlrs(slot, order.at, order.kind == "high"):
				call_crew(director.built_mlrs(slot))
	elif order.what == "make":
		# For the operator of the forge, see MatchDirector.forge_works().
		for director: MatchDirector in Simulated.find_all(MatchDirector):
			director.enqueue(slot, order.kind)
	elif is_instance_valid(order.worker):
		tell_worker(order, order.worker)
	elif is_instance_valid(order.soldier):
		tell_soldier(order, order.soldier)
	elif is_instance_valid(order.humvee):
		tell_driver(order, order.humvee)


func tell_soldier(order: Spoken, soldier: Soldier) -> void:
	if soldier.hp <= 0 or soldier.possessed_by != 0 or soldier.ride != null:
		return
	match order.what:
		"move":
			soldier.order_move(order.at)
		"plant":
			soldier.order_plant(order.at, order.aim)
		"hold":
			soldier.board_for = null
			soldier.change_duty(Soldier.Duty.HOLD)
		"attack":
			if is_instance_valid(order.foe):
				soldier.order_attack_soldier(order.foe)
			elif is_instance_valid(order.hand):
				soldier.order_attack_worker(order.hand)
		"board":
			if is_instance_valid(order.humvee) and order.humvee.boardable():
				soldier.order_board(order.humvee)


func tell_worker(order: Spoken, worker: Worker) -> void:
	if worker.hp <= 0 or worker.ride != null:
		return
	match order.what:
		"board":
			if is_instance_valid(order.humvee) and order.humvee.boardable():
				worker.order_board(order.humvee)
		"mine":
			if is_instance_valid(order.deposit) and order.deposit.remaining > 0:
				worker.order_mine(order.deposit)
		"take":
			if is_instance_valid(order.drop) and order.drop.metal > 0:
				worker.order_take(order.drop)
		"task":
			worker.give_task(order.kind)
		"operate":
			# One is enough. Whoever had the post makes room.
			for other: Worker in Simulated.find_all(Worker):
				if other != worker and other.team_slot == slot and other.task == "F":
					other.order_walk(Rules.post(slot) + Vector3(-4.0 if slot == 0 else 4.0, 0.0, 0.0))
			if worker.task != "F":
				worker.give_task("F")
		"dig":
			if is_instance_valid(order.trench) and not order.trench.built():
				worker.order_dig(order.trench)
		"walk":
			worker.order_walk(order.at)
		"boil":
			worker.order_boil(order.at)


func tell_driver(order: Spoken, humvee: Humvee) -> void:
	if order.what == "leave":
		humvee.drop()
	if humvee.driver == null:
		return
	match order.what:
		"deploy":
			if humvee is Mlrs:
				(humvee as Mlrs).toggle()
		"fire":
			if humvee is Mlrs:
				(humvee as Mlrs).fire(order.kind == "all")
		"task":
			humvee.order_build(order.kind)
		"drive":
			humvee.end_run()
			humvee.order_drive(order.at)
			# Sent to a launcher, it keeps bringing it arms.
			if not humvee is Mlrs and humvee.flat(order.at) > 1.0:
				for director: MatchDirector in Simulated.find_all(MatchDirector):
					humvee.serves = director.launcher_at(slot, order.at)
				if humvee.serves != null:
					# Beside it. It would push against the launcher for ever.
					humvee.order_drive(humvee.serves_from())
			# Sent to metal, it hauls that home for the workers who mine it.
			if not humvee is Mlrs and humvee.serves == null and humvee.metal_near(order.at):
				humvee.haul = order.at


# Worker tasks.
func can_task(sender: int, worker: Worker) -> bool:
	return worker != null and worker.team_slot == slot and worker.hp > 0 and hears(sender)


func send_mine(sender: int, worker: Worker, deposit: Deposit) -> void:
	if can_task(sender, worker) and deposit != null and deposit.remaining > 0:
		var order := Spoken.new("mine")
		order.worker = worker
		order.deposit = deposit
		speak(order)


func send_take(sender: int, worker: Worker, drop: Pickup) -> void:
	if can_task(sender, worker) and drop != null and drop.metal > 0:
		var order := Spoken.new("take")
		order.worker = worker
		order.drop = drop
		speak(order)


func send_build(sender: int, worker: Worker, kind: String) -> void:
	if can_task(sender, worker) and (kind == "B" or kind == "P" or kind == "M" or kind == "T"):
		var order := Spoken.new("task")
		order.worker = worker
		order.kind = kind
		speak(order)


func send_dig(sender: int, worker: Worker, trench: Trench) -> void:
	if can_task(sender, worker) and trench != null and trench.slot == slot and not trench.built():
		var order := Spoken.new("dig")
		order.worker = worker
		order.trench = trench
		speak(order)


func send_walk(sender: int, worker: Worker, at: Vector3) -> void:
	if can_task(sender, worker):
		var order := Spoken.new("walk")
		order.worker = worker
		order.at = on_table(at)
		speak(order)


func send_operate(sender: int, worker: Worker) -> void:
	if can_task(sender, worker):
		var order := Spoken.new("operate")
		order.worker = worker
		speak(order)


# At is the middle of a pond.
func send_boil(sender: int, worker: Worker, at: Vector3) -> void:
	if can_task(sender, worker) and Air.pond_at(at) < 0.1:
		var order := Spoken.new("boil")
		order.worker = worker
		order.at = at
		speak(order)


func send_rest(sender: int, worker: Worker) -> void:
	if can_task(sender, worker):
		var order := Spoken.new("task")
		order.worker = worker
		speak(order)


# Raises the pod to fire, or lowers it to drive.
func send_deploy(sender: int, mlrs: Mlrs) -> void:
	if can_drive(sender, mlrs):
		var order := Spoken.new("deploy")
		order.humvee = mlrs
		speak(order)


# One rocket, or all it has loaded, at the spot it is aimed at.
func send_fire(sender: int, mlrs: Mlrs, all: bool) -> void:
	if can_drive(sender, mlrs):
		var order := Spoken.new("fire")
		order.humvee = mlrs
		order.kind = "all" if all else "one"
		speak(order)


func send_board(sender: int, soldier: Soldier, humvee: Humvee) -> void:
	if can_order(sender, soldier) and humvee != null and humvee.slot == slot and humvee.boardable():
		var order := Spoken.new("board")
		order.soldier = soldier
		order.humvee = humvee
		speak(order)


func send_board_worker(sender: int, worker: Worker, humvee: Humvee) -> void:
	if can_task(sender, worker) and humvee != null and humvee.slot == slot and humvee.boardable():
		var order := Spoken.new("board")
		order.worker = worker
		order.humvee = humvee
		speak(order)


func send_drive(sender: int, humvee: Humvee, at: Vector3) -> void:
	if can_drive(sender, humvee):
		var order := Spoken.new("drive")
		order.humvee = humvee
		order.at = on_table(at)
		speak(order)


# The workers aboard build the plan of this kind.
func send_build_ride(sender: int, humvee: Humvee, kind: String) -> void:
	if can_drive(sender, humvee) and not humvee is Mlrs and (kind == "B" or kind == "P" or kind == "M" or kind == "T"):
		var order := Spoken.new("task")
		order.humvee = humvee
		order.kind = kind
		speak(order)


func send_leave_ride(sender: int, humvee: Humvee) -> void:
	if humvee != null and humvee.slot == slot and humvee.people() > 0 and hears(sender):
		var order := Spoken.new("leave")
		order.humvee = humvee
		speak(order)


func order_plan(sender: int, kind: String, at: Vector3) -> void:
	if not hears(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.plan(slot, kind, at)


# Trenches end to end along this line.
func order_trench(sender: int, from: Vector3, to: Vector3) -> void:
	if not hears(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.plan_trenches(slot, on_table(from), on_table(to))


# Takes back the trench plan here, before any metal is in it.
func order_unplan(sender: int, at: Vector3) -> void:
	if not hears(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		var trench := director.trench_plan(slot, at)
		if trench != null and trench.metal == 0:
			trench.queue_free()


# New soldiers walk here from the forge.
func order_rally(sender: int, at: Vector3) -> void:
	if not hears(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.set_rally(slot, on_table(at))


func cancel_unit(sender: int, index: int) -> void:
	if not hears(sender):
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.cancel(slot, index)


func order_aim(sender: int, at: Vector3) -> void:
	if hears(sender):
		var order := Spoken.new("aim")
		order.at = at
		speak(order)


# Has the launcher open the sky here: it aims, deploys and sends one rocket into the clouds over that spot.
func order_burst(sender: int, at: Vector3) -> void:
	if hears(sender):
		var order := Spoken.new("aim")
		order.at = at
		order.kind = "high"
		speak(order)


func order_unit(sender: int, kind: String) -> void:
	if hears(sender):
		var order := Spoken.new("make")
		order.kind = kind
		speak(order)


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


# The humvee of this side with a free seat that the possessed soldier could get into. The prompts on foot read it too.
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


# Gets into a humvee of this side with a free seat, or out of the one they are in.
func do_ride() -> void:
	if not can_act():
		return
	if possessed.ride != null:
		possessed.ride.let_out(possessed, Vector3(0.0, 0.0, 2.2))
		return
	var best := ride_near()
	if best != null:
		best.take(possessed)


# Who aboard has what the player has not: the gun in the hatch for the driver, and the wheel for everybody else.
func swap_mate() -> Soldier:
	if not can_act() or possessed.ride == null:
		return null
	if possessed.ride.driver != possessed:
		return possessed.ride.driver
	for gunner in possessed.ride.gunners():
		return gunner
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.ride == possessed.ride and soldier != possessed and soldier.hp > 0:
			return soldier
	return null


func do_swap() -> void:
	var mate := swap_mate()
	if mate != null:
		take_soldier(mate)


# Those who plant a charge when the player says so: the one the player is in, and the squad close to it.
func planters() -> Array[Soldier]:
	var out: Array[Soldier] = []
	if not can_act() or possessed.ride != null:
		return out
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.charge and soldier.hp > 0 and soldier.ride == null and (soldier == possessed or soldier.duty == Soldier.Duty.FOLLOW and soldier.leader == possessed and possessed.flat(soldier.position) <= Rules.CHARGE_CALL):
			out.append(soldier)
	return out


func do_plant() -> void:
	for soldier in planters():
		soldier.plant(possessed.quaternion)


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
	if soldier.possessed_by != 0 and soldier.possessed_by != player():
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
	forget(soldier)
	possessed = soldier
	soldier.possessed_by = player()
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
		if soldier.team_slot != slot or soldier == possessed or soldier.ride != null and soldier.ride == possessed.ride:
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
func in_fog(soldier: Node3D) -> bool:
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
		talks = talks and (mode == Mode.TABLE or mode == Mode.POSSESSED)
		head.speak_left = maxf(0.2 if talks else 0.0, head.speak_left - delta)
		# The head stays at its seat and locks onto the soldier being possessed. At the table it looks at a ping.
		head.aim = possessed.position if possessed != null else (head.ping_at if head.ping_left > 0.0 else focus)


func base_position() -> Vector3:
	var x := Rules.BASE_X if slot == 0 else -Rules.BASE_X
	return Vector3(x, 0.0, 0.0)
