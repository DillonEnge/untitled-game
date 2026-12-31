extends RefCounted

# Shared two-peer bot. Local only: it uses the same keys, clicks and forge buttons a player uses.
# ponytail: one policy for both sides. Possession is on because the bank starts empty
# and ordered soldiers do not shoot hearts. Pipe stays off.

const THINK := 30
# Past the end of the clock, which decides a match that no heart did.
const CAP_SEC := Rules.MATCH_SEC + 30.0
const STALL_SEC := 90.0
const STUCK_SEC := 20.0
const WORKERS := 3
const SOLDIERS := 4

var tree: SceneTree
var host := false
var fails: Array[String] = []
var notes: Array[String] = []
var first_metal := -1.0
var first_bridge := -1.0
var first_cross := -1.0
var first_hurt := -1.0
var first_mlrs := -1.0
var first_rocket := -1.0
var rockets_seen := 0
var _seen_rockets: Dictionary[int, bool] = {}
var _stall_mark := ""
var _stall_at := 0.0
# How long a bot waits for its MLRS before it raids without one.
const MLRS_WAIT := 160.0
var _stuck: Dictionary[int, Vector3] = {}
var _stuck_at: Dictionary[int, float] = {}
var _stuck_said: Dictionary[int, bool] = {}
var _river_hit: Dictionary[int, bool] = {}
var _last_think := -999
var _said := -30.0
var snap_time := 0.0
var snap_tick := 0
var snap_winner := 0
var snap_lines: Array[String] = []
var snap_dead := false
var _dead_ms := 0


func run() -> void:
	tree.root.size = Vector2i(1280, 720)
	await tree.process_frame
	var me := _me()
	if me == null:
		_fail("no owned commander")
		return
	_stall_mark = _mark()
	_stall_at = Match.time
	while Match.time < CAP_SEC and not _ended():
		me = _me()
		if me == null:
			if _ended() or Match.time < 1.0:
				break
			_note("commander gone at %.1fs" % Match.time)
			break
		await _play(me)
		_snap()
		if _ended():
			break
		if host:
			_watch()
			_progress()
		await _ticks(THINK)
	_key(KEY_W, false)
	_mouse(false)
	_snap()
	# Heart hp hits 0 on the shot. tick_hearts sets the winner on the next director tick.
	if _winner() == 0 and (snap_dead or _ended()):
		var until := Time.get_ticks_msec() + 2000
		while _winner() == 0 and Time.get_ticks_msec() < until:
			_snap()
			await tree.process_frame
		if _winner() == 0:
			_fail("heart at 0 and no winner")
	_note("stop t %.1f winner %d static %d hearts %s dead %s commanders %d" % [
		Match.time, _winner(), MatchDirector.winner, _heart_hp(), str(snap_dead), Simulated.find_all(Commander).size()])
	if not _ended() and Match.time >= CAP_SEC:
		_fail("time cap %.0fs with no winner" % CAP_SEC)
		if _hearts_full():
			_fail("heart never damaged")


func report(wall: float, client_code: int) -> void:
	var director := _director()
	var winner := _winner()
	var match_s := snap_time if Match.time < snap_time else Match.time
	var tick := snap_tick if Match.tick < snap_tick else Match.tick
	print("SIM REPORT")
	print("end %s winner %d match %.1fs wall %.1fs tick %d client %d" % [
		_end_reason(winner), winner, match_s, wall, tick, client_code])
	print("first metal %.1f bridge %.1f cross %.1f hurt %.1f MLRS %.1f rocket %.1f rockets %d" % [
		first_metal, first_bridge, first_cross, first_hurt, first_mlrs, first_rocket, rockets_seen])
	print("possession=on pipe=off")
	if _director() == null or Match.tick < snap_tick:
		for line in snap_lines:
			print(line)
	else:
		for slot in [0, 1]:
			print(_side_line(slot))
	for note in notes:
		print("note %s" % note)
	for fail in fails:
		print("fail %s" % fail)
	if winner != 0 and fails.is_empty() and (snap_dead or _ended()):
		print("SIM PASS")
	elif fails.is_empty():
		print("SIM STALL")
	else:
		print("SIM FAIL")


func passed() -> bool:
	var dead := snap_dead or _dead_heart()
	return _winner() != 0 and fails.is_empty() and (dead or _ended())


func _alive(me) -> bool:
	return me != null and is_instance_valid(me)


func _play(me) -> void:
	if not _alive(me):
		return
	if me.mode == Commander.Mode.POSSESSING or me.mode == Commander.Mode.LEAVING or me.mode == Commander.Mode.SPECTATING:
		return
	var own_bridge := _own_bridge(me.slot)
	var raiding := own_bridge != null and own_bridge.built()
	if not raiding and _needs_metal(me):
		await _haul(me)
		return
	if not _alive(me):
		return
	if me.mode == Commander.Mode.POSSESSED:
		if raiding:
			await _raid(me)
			return
		await _leave(me)
		return
	if not _alive(me):
		return
	_orders(me)
	await _plan_bridge(me)
	if not _alive(me):
		return
	await _plan_mlrs(me)
	if not _alive(me):
		return
	await _crew(me)
	if not _alive(me):
		return
	await _aim_mlrs(me)
	if not _alive(me):
		return
	await _send_soldiers(me)
	if not _alive(me):
		return
	var own := _own_bridge(me.slot)
	# The MLRS first, so it covers the raid. Past this time the raid goes without it.
	var mlrs := _own_mlrs(me.slot)
	if own != null and own.built() and ((mlrs != null and mlrs.aimed and mlrs.driver != null) or Match.time > MLRS_WAIT):
		await _raid(me)


func _needs_metal(me) -> bool:
	var director := _director()
	if director == null:
		return false
	if _workers(me.slot) > 0:
		return false
	# Carry stays on the soldier until delivery. Leaving now would drop it.
	return int(director.metal_bank.get(me.slot, 0)) < 1


func _haul(me) -> void:
	if not _alive(me):
		return
	if me.mode != Commander.Mode.POSSESSED:
		var soldier := _free_soldier(me)
		if soldier == null:
			return
		_point_at(soldier.global_position)
		await _tap(KEY_E)
		await _land(me)
		return
	if me.carry_metal > 0:
		await _walk(me, me.base_position(), Rules.BASE_RANGE - 1.0)
		if not _alive(me):
			return
		await _tap(KEY_R)
		await _ticks(8)
		return
	var deposit := _nearest_deposit(me)
	if deposit == null:
		_note("slot %d no deposit left for opening haul" % me.slot)
		return
	await _walk(me, deposit.position, Rules.MINE_RANGE - 0.4)
	if not _alive(me):
		return
	await _tap(KEY_F)
	await _ticks(8)


func _leave(me) -> void:
	if not _alive(me) or me.mode != Commander.Mode.POSSESSED:
		return
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _tap(KEY_Q)
	var until := Match.time + 3.0
	while _alive(me) and me.mode == Commander.Mode.POSSESSED and Match.time < until:
		await tree.process_frame
	if _alive(me) and me.mode == Commander.Mode.LEAVING:
		await _land_table(me)


func _orders(me) -> void:
	var director := _director()
	if director == null or me.mode != Commander.Mode.TABLE:
		return
	var queued := str(director.forge_queue.get(me.slot, ""))
	var workers := _workers(me.slot) + queued.count("W")
	var soldiers := _soldiers(me.slot) + queued.count("S")
	if workers < WORKERS:
		Simulated.send_command(me.order_unit, ["W"])
	elif soldiers < SOLDIERS:
		var bank := int(director.metal_bank.get(me.slot, 0))
		if not _mlrs_ready(me) or bank > Rules.METAL_KEEP:
			Simulated.send_command(me.order_unit, ["S"])
	var hands := Simulated.find_all(Worker).filter(func(one: Worker) -> bool: return one.team_slot == me.slot and one.hp > 0)
	if hands.size() > 1 and not hands.any(func(one: Worker) -> bool: return one.task == "F"):
		Simulated.send_command(me.send_operate, [hands[0]])
		return
	# Idle workers build what is planned, else they mine.
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot != me.slot or worker.hp <= 0 or not (worker.idle() or worker.task == "O"):
			continue
		var plan := ""
		for kind in ["B", "M"]:
			if plan == "" and worker.plan_open(kind):
				plan = kind
		var deposit := _nearest_deposit(me)
		if plan != "":
			Simulated.send_command(me.send_build, [worker, plan])
		elif worker.idle() and deposit != null:
			Simulated.send_command(me.send_mine, [worker, deposit])


func _plan_bridge(me) -> void:
	if me.mode != Commander.Mode.TABLE or _own_bridge(me.slot) != null:
		return
	await _tap(KEY_B)
	await _click(Vector3(0.0, 0.0, 0.0))


func _plan_mlrs(me) -> void:
	if me.mode != Commander.Mode.TABLE or not _bridge_built() or _own_mlrs(me.slot) != null:
		return
	var x := Rules.RIVER_HX + 8.0
	await _tap(KEY_M)
	await _click(Vector3(x if me.slot == 0 else -x, 0.0, -16.0))


func _crew(me) -> void:
	var mlrs := _own_mlrs(me.slot)
	if me.mode != Commander.Mode.TABLE or mlrs == null or not mlrs.built() or mlrs.driver != null:
		return
	if _soldiers(me.slot) < 2:
		return
	for walker: Soldier in Simulated.find_all(Soldier):
		if walker.board_for == mlrs:
			return
	var soldier := _free_soldier(me)
	if soldier == null:
		return
	await _send(soldier, mlrs.position)


func _aim_mlrs(me) -> void:
	var mlrs := _own_mlrs(me.slot)
	if me.mode == Commander.Mode.TABLE and mlrs != null and mlrs.can_fire() and mlrs.due == 0 and mlrs.left >= Rules.SALVO:
		Simulated.send_command(me.send_fire, [mlrs, true])
	if me.mode != Commander.Mode.TABLE or mlrs == null or not mlrs.built() or mlrs.aimed:
		return
	await _tap(KEY_M)
	# Where raiders come off the bridge on the far bank, clear of the dome.
	var exit := Vector3(-14.0 if me.slot == 0 else 14.0, 0.0, 0.0)
	_point_at(exit)
	await _click(exit)


func _send_soldiers(me) -> void:
	if me.mode != Commander.Mode.TABLE or not _bridge_built():
		return
	var heart := _enemy_heart(me.slot)
	if heart == null:
		return
	var mlrs := _own_mlrs(me.slot)
	# One stays home to crew the MLRS.
	var spare := _free_soldier(me) if mlrs != null and mlrs.driver == null and Match.time < MLRS_WAIT else null
	for body: Variant in Simulated.find_all(Soldier):
		# One can die while the bot clicks for another.
		if not is_instance_valid(body):
			continue
		var soldier := body as Soldier
		if soldier == spare:
			continue
		# Each order takes a few ticks of clicking, so a unit may be gone by its turn.
		if not is_instance_valid(soldier) or soldier.team_slot != me.slot or soldier.hp <= 0 or soldier.possessed_by != 0:
			continue
		if soldier.ride != null or (mlrs != null and soldier.board_for == mlrs):
			continue
		var foe := _near_foe(soldier)
		if foe != null:
			if soldier.duty != Soldier.Duty.ATTACK:
				await _send(soldier, foe.position)
		elif soldier.duty == Soldier.Duty.HOLD:
			var goal := heart.position + Vector3(28.0 if me.slot == 0 else -28.0, 0.0, 14.0)
			# Close enough already.
			if soldier.position.distance_to(goal) > 12.0:
				await _send(soldier, goal)
		if not _alive(me) or me.mode != Commander.Mode.TABLE:
			return


func _raid(me) -> void:
	var heart := _enemy_heart(me.slot)
	if heart == null:
		return
	if me.mode != Commander.Mode.POSSESSED:
		var soldier := _free_soldier(me)
		if soldier == null:
			return
		_point_at(soldier.global_position)
		await _tap(KEY_E)
		await _land(me)
		if not _alive(me) or me.mode != Commander.Mode.POSSESSED:
			return
	if not _alive(me):
		return
	var body: Soldier = me.possessed
	if body == null:
		return
	if body.rounds <= 0:
		# Left alone it fetches rounds by itself. The next one goes on.
		await _leave(me)
		return
	var stand := heart.position + Vector3(28.0 if me.slot == 0 else -28.0, 0.0, 14.0)
	if body.position.distance_to(stand) > 4.0:
		await _walk(me, stand, 4.0)
		if not _alive(me) or me.possessed == null:
			return
		body = me.possessed
	if body.position.distance_to(heart.position) > Rules.GUN_RANGE - 2.0:
		return
	_look_at(heart.position + Vector3(0.0, 1.6, 0.0))
	_mouse(true)
	await _ticks(20)
	_mouse(false)


func _walk(me, at: Vector3, close: float) -> void:
	if not _alive(me):
		return
	var body: Soldier = me.possessed
	if body == null:
		return
	var goal := _path(body.position, at)
	var start: Vector3 = body.position
	var began := Match.time
	var limit := maxf(25.0, body.position.distance_to(at) / 4.0 + 8.0)
	_key(KEY_W, true)
	while _alive(me) and me.mode == Commander.Mode.POSSESSED and me.possessed != null and Match.time < began + limit and Match.time < CAP_SEC:
		body = me.possessed
		if body.position.distance_to(at) <= close:
			break
		# The table edge can pin a soldier that walked past the target.
		if absf(body.position.z) > Rules.TABLE_HZ - 2.0 or absf(body.position.x) > Rules.TABLE_HX - 2.0:
			goal = Vector3(clampf(at.x, -Rules.TABLE_HX + 8.0, Rules.TABLE_HX - 8.0), 0.0, clampf(at.z, -Rules.TABLE_HZ + 8.0, Rules.TABLE_HZ - 8.0))
		else:
			goal = _path(body.position, at)
		if body.position.distance_to(goal) <= 1.6 and goal.distance_to(at) > close:
			goal = at
		_look_at(goal + Vector3(0.0, 0.6, 0.0))
		if Match.time > began + 4.0 and body.position.distance_to(start) < 0.6:
			_key(KEY_W, false)
			_key(KEY_D, true)
			await _ticks(20)
			_key(KEY_D, false)
			_key(KEY_W, true)
			start = body.position
			began = Match.time
		if host:
			_watch()
		await tree.process_frame
	_key(KEY_W, false)
	await _ticks(2)


func _path(from: Vector3, to: Vector3) -> Vector3:
	var rules: Rules = Simulated.find_all(Rules)[0]
	return rules.cross_goal(from, to)


func _watch() -> void:
	_firsts()
	_rockets()
	_river()
	_stuck_units()
	var mark := _mark()
	if mark != _stall_mark:
		_stall_mark = mark
		_stall_at = Match.time
	elif Match.time - _stall_at >= STALL_SEC:
		_fail("stall %.0fs with no bank, bridge, unit, or heart change" % STALL_SEC)
		_stall_at = Match.time
	if _ended():
		snap_dead = true
	elif _hearts_up():
		snap_dead = false
	if _winner() == 0 and _dead_heart():
		if _dead_ms == 0:
			_dead_ms = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _dead_ms >= 2000:
			_fail("heart at 0 and no winner")


func _firsts() -> void:
	var director := _director()
	if director == null:
		return
	if first_metal < 0.0:
		for slot in [0, 1]:
			if int(director.metal_bank.get(slot, 0)) > 0:
				first_metal = Match.time
	if first_bridge < 0.0 and _bridge_built():
		first_bridge = Match.time
	if first_mlrs < 0.0:
		for mlrs: Mlrs in Simulated.find_all(Mlrs):
			if mlrs.built():
				first_mlrs = Match.time
	if first_cross < 0.0:
		for soldier: Soldier in Simulated.find_all(Soldier):
			if soldier.hp > 0 and ((soldier.team_slot == 0 and Rules.bank(soldier.position) < -Rules.RIVER_HX) or (soldier.team_slot == 1 and Rules.bank(soldier.position) > Rules.RIVER_HX)):
				first_cross = Match.time
	if first_hurt < 0.0:
		for heart: Heart in Simulated.find_all(Heart):
			if heart.glass_hp < Rules.GLASS_HP or heart.hp < Rules.HEART_HP:
				first_hurt = Match.time


func _rockets() -> void:
	for rocket: Rocket in Simulated.find_all(Rocket):
		var id := rocket.get_instance_id()
		if _seen_rockets.has(id):
			continue
		_seen_rockets[id] = true
		rockets_seen += 1
		if first_rocket < 0.0:
			first_rocket = Match.time


func _river() -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		_river_one(soldier.get_instance_id(), soldier.team_slot, soldier.position, soldier.hp > 0)
	for worker: Worker in Simulated.find_all(Worker):
		_river_one(worker.get_instance_id(), worker.team_slot, worker.position, worker.hp > 0)


func _river_one(id: int, slot: int, at: Vector3, alive: bool) -> void:
	if not alive or absf(Rules.bank(at)) >= Rules.RIVER_HX:
		return
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built() and absf(at.z - bridge.position.z) <= Rules.BRIDGE_HZ + 0.4:
			return
	if _river_hit.has(id):
		return
	_river_hit[id] = true
	_fail("slot %d unit on oil off bridge at %.1f %.1f tick %d" % [slot, at.x, at.z, Match.tick])


func _stuck_units() -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.hp <= 0 or soldier.possessed_by != 0:
			continue
		if soldier.duty != Soldier.Duty.MOVE and soldier.duty != Soldier.Duty.ATTACK:
			# It waits, so its next walk starts a new clock.
			_stuck.erase(soldier.get_instance_id())
			continue
		if soldier.ride != null:
			continue
		var heart := _enemy_heart(soldier.team_slot)
		if heart != null and soldier.position.distance_to(heart.position) <= 40.0:
			continue
		# With every bridge down it has to wait at the river.
		if absf(Rules.bank(soldier.position)) < Rules.RIVER_HX + 2.0 and not Simulated.find_all(Bridge).any(func(bridge: Bridge) -> bool: return bridge.built()):
			_stuck.erase(soldier.get_instance_id())
			continue
		# In range of its prey it stands to shoot, and without rounds anywhere it just stands.
		if soldier.duty == Soldier.Duty.ATTACK and soldier.prey_alive() and soldier.flat(soldier.prey_at()) <= Rules.AI_RANGE * 0.7 and soldier.sees(soldier.prey_at()):
			_stuck.erase(soldier.get_instance_id())
			continue
		_stuck_one(soldier.get_instance_id(), soldier.team_slot, soldier.position, "soldier", "%s rounds %d goal %s prey %s" % [Soldier.Duty.find_key(soldier.duty), soldier.rounds, soldier.goal, soldier.prey_at()])
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp <= 0 or worker.operates() or worker.job == Worker.Job.IDLE or worker.job == Worker.Job.MINING:
			_stuck.erase(worker.get_instance_id())
			continue
		_stuck_one(worker.get_instance_id(), worker.team_slot, worker.position, "worker")


func _stuck_one(id: int, slot: int, at: Vector3, kind: String, state := "") -> void:
	if not _stuck.has(id) or at.distance_to(_stuck[id]) >= 0.5:
		_stuck[id] = at
		_stuck_at[id] = Match.time
		return
	if Match.time - float(_stuck_at[id]) < STUCK_SEC or _stuck_said.has(id):
		return
	_stuck_said[id] = true
	_fail("stuck %s slot %d at %.1f %.1f tick %d %s" % [kind, slot, at.x, at.z, Match.tick, state])


func _mark() -> String:
	var director := _director()
	if director == null:
		return ""
	var bits: Array[String] = []
	for slot in [0, 1]:
		bits.append("%d:%d" % [slot, int(director.metal_bank.get(slot, 0))])
	for bridge: Bridge in Simulated.find_all(Bridge):
		bits.append("b%d" % bridge.metal)
	bits.append("u%d" % (Simulated.find_all(Soldier).size() + Simulated.find_all(Worker).size()))
	for heart: Heart in Simulated.find_all(Heart):
		bits.append("h%d:%d" % [heart.glass_hp, heart.hp])
	for worker: Worker in Simulated.find_all(Worker):
		bits.append("w%d:%d" % [worker.team_slot, worker.carry_metal])
	return ",".join(bits)


func _snap() -> void:
	if _ended():
		snap_dead = true
	elif _hearts_up():
		snap_dead = false
	var director := _director()
	if _winner() != 0 and (snap_dead or _dead_heart()):
		snap_winner = _winner()
	elif _hearts_up():
		snap_winner = 0
	if Match.tick < snap_tick or director == null:
		return
	snap_time = Match.time
	snap_tick = Match.tick
	snap_lines = [_side_line(0), _side_line(1)]


func _progress() -> void:
	if Match.time < _said + 30.0:
		return
	_said = Match.time
	print("SIM t %.0f %s | %s" % [Match.time, _side_line(0), _side_line(1)])
	for commander: Commander in Simulated.find_all(Commander):
		var body := commander.possessed
		var at := Vector3.ZERO if body == null else body.position
		print("SIM cmd s%d mode %d carry %d at %.0f %.0f rounds %d signal %.2f arms %d" % [
			commander.slot, commander.mode, commander.carry_metal, at.x, at.z, 0 if body == null else body.rounds, commander.link, _director().arms_bank.get(commander.slot, 0)])
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp > 0:
			print("SIM worker s%d %s carry %d at %.0f %.0f" % [
				worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])


func _side_line(slot: int) -> String:
	var director := _director()
	var metal := 0
	var oil := 0
	var fuel := 0
	if director != null:
		metal = int(director.metal_bank.get(slot, 0))
		oil = int(director.oil_bank.get(slot, 0))
		fuel = int(director.fuel_bank.get(slot, 0))
	var bridge := _own_bridge(slot)
	var mlrs := _own_mlrs(slot)
	var heart := _heart(slot)
	return "slot %d metal %d oil %d fuel %d workers %d soldiers %d bridge %s MLRS %s heart %d glass %d" % [
		slot, metal, oil, fuel, _workers(slot), _soldiers(slot),
		"none" if bridge == null else ("built" if bridge.built() else "plan %d" % bridge.metal),
		"none" if mlrs == null else (("aimed crewed" if mlrs.driver != null else "aimed") if mlrs.aimed else ("crewed" if mlrs.driver != null else ("built" if mlrs.built() else "plan"))),
		0 if heart == null else heart.hp,
		0 if heart == null else heart.glass_hp]


func _end_reason(winner: int) -> String:
	if winner != 0 and (snap_dead or _ended()):
		return "heart"
	if not fails.is_empty():
		return "fail"
	return "stall"


func _winner() -> int:
	if MatchDirector.winner != 0:
		return MatchDirector.winner
	if snap_winner != 0:
		return snap_winner
	var director := _director()
	if director != null:
		return int(director.winner)
	return 0


func _ended() -> bool:
	# Finish frees the hearts and rewinds the clock before the next snapshot.
	if _dead_heart():
		return true
	if _winner() == 0:
		return false
	if Simulated.find_all(Heart).is_empty():
		return true
	return snap_time > 1.0 and Match.time + 1.0 < snap_time


func _over() -> bool:
	return _ended() and _winner() != 0


func _heart_hp() -> String:
	var bits: Array[String] = []
	for heart: Heart in Simulated.find_all(Heart):
		bits.append("%d:%d" % [heart.slot, heart.hp])
	return ",".join(bits)


func _hearts_up() -> bool:
	var n := 0
	for heart: Heart in Simulated.find_all(Heart):
		n += 1
		if heart.hp <= 0:
			return false
	return n == 2


func _dead_heart() -> bool:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.hp <= 0:
			return true
	return false


func _hearts_full() -> bool:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.hp < Rules.HEART_HP or heart.glass_hp < Rules.GLASS_HP:
			return false
	return true


func _mlrs_ready(me) -> bool:
	var mlrs := _own_mlrs(me.slot)
	return mlrs != null and mlrs.built() and mlrs.aimed and mlrs.driver != null


func _bridge_built() -> bool:
	return _built_bridge() != null


func _built_bridge() -> Bridge:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built():
			return bridge
	return null


func _own_bridge(slot: int) -> Bridge:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == slot:
			return bridge
	return null


func _own_mlrs(slot: int) -> Mlrs:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot:
			return mlrs
	return null


func _heart(slot: int) -> Heart:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot:
			return heart
	return null


func _enemy_heart(slot: int) -> Heart:
	return _heart(1 - slot)


func _workers(slot: int) -> int:
	var n := 0
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == slot and worker.hp > 0:
			n += 1
	return n


func _soldiers(slot: int) -> int:
	var n := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot and soldier.hp > 0:
			n += 1
	return n


func _free_soldier(me) -> Soldier:
	for soldier: Soldier in Simulated.find_all(Soldier):
		# Each order takes a few ticks of clicking, so a unit may be gone by its turn.
		if not is_instance_valid(soldier) or soldier.team_slot != me.slot or soldier.hp <= 0 or soldier.possessed_by != 0:
			continue
		if soldier.ride == null and soldier.board_for == null and soldier.rounds > 0:
			return soldier
	return null


func _near_foe(soldier: Soldier) -> Soldier:
	var best: Soldier = null
	var best_d := Rules.HOLD_SIGHT
	for foe: Soldier in Simulated.find_all(Soldier):
		if foe.team_slot == soldier.team_slot or foe.hp <= 0:
			continue
		var d := soldier.position.distance_to(foe.position)
		if d < best_d:
			best_d = d
			best = foe
	return best


func _nearest_deposit(me) -> Deposit:
	var best: Deposit = null
	var best_d := 10000.0
	var from: Vector3 = me.base_position()
	if me.possessed != null:
		from = me.possessed.position
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.remaining <= 0:
			continue
		if (deposit.position.x >= 0.0) != (me.base_position().x >= 0.0):
			continue
		var d: float = from.distance_to(deposit.position)
		if d < best_d:
			best_d = d
			best = deposit
	return best


func _me() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null


func _director() -> MatchDirector:
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		return director
	return null


func _fail(text: String) -> void:
	if fails.has(text):
		return
	fails.append(text)


func _note(text: String) -> void:
	if notes.has(text):
		return
	notes.append(text)


func _land(me) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while _alive(me) and me.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	await tree.process_frame


func _land_table(me) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while _alive(me) and me.mode == Commander.Mode.LEAVING and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	await tree.process_frame


func _look_at(at: Vector3) -> void:
	var rig := tree.current_scene.get_node("MacroRig")
	# Guest camera can stay on the table seat. Aim from the soldier, which is what W follows.
	var from := tree.root.get_camera_3d().global_position
	var me := _me()
	if me != null and me.possessed != null and is_instance_valid(me.possessed):
		from = me.possessed.position + Vector3(0.0, Rules.EYE_H, 0.0)
	var dir := from.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


func _point_at(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = tree.root.get_camera_3d().unproject_position(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(at: Vector3, which := MOUSE_BUTTON_LEFT) -> void:
	_point_at(at)
	var screen := tree.root.get_camera_3d().unproject_position(at)
	var down := InputEventMouseButton.new()
	down.button_index = which
	down.pressed = true
	down.position = screen
	down.global_position = screen
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await _ticks(6)
	var up := InputEventMouseButton.new()
	up.button_index = which
	up.pressed = false
	up.position = screen
	up.global_position = screen
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _ticks(6)


func _send(soldier: Soldier, at: Vector3) -> void:
	await _click(soldier.global_position)
	await _click(at, MOUSE_BUTTON_RIGHT)


func _tap(key: Key) -> void:
	_key(key, true)
	await _ticks(6)
	_key(key, false)
	await _ticks(6)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 20000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		if _ended():
			_snap()
			return
		await tree.process_frame
