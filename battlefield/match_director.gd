class_name MatchDirector
extends SimulatedIdentity

@export var commander_scene: PackedScene
@export var head_scene: PackedScene
@export var soldier_scene: PackedScene
@export var deposit_scene: PackedScene
@export var pickup_scene: PackedScene
@export var river_scene: PackedScene
@export var machine_scene: PackedScene
@export var heart_scene: PackedScene
@export var dome_scene: PackedScene
@export var bridge_scene: PackedScene
@export var pipe_scene: PackedScene
@export var building_scene: PackedScene
@export var tree_scene: PackedScene
@export var trench_scene: PackedScene
@export var mlrs_scene: PackedScene
@export var rocket_scene: PackedScene
@export var interceptor_scene: PackedScene
@export var worker_scene: PackedScene
@export var humvee_scene: PackedScene
@export var arms_box_scene: PackedScene

var host_player := 0
var has_host := false
# Stands in for a player number when a bot wins, which has none of its own. The result of a match turns a negative one into 0.
# A match with a bot has one player, so no real number is this high.
const BOT := 99
# And when nobody does.
const DRAW := 98
var metal_bank: Dictionary[int, int] = {}
# Oil and fuel are in liters.
var oil_bank: Dictionary[int, int] = {}
var fuel_bank: Dictionary[int, int] = {}
# Seconds left on the unit now building. 0 when none has started.
var gen_left: Dictionary[int, float] = {}
# Whether the unit now building started without fuel.
var solid_only: Dictionary[int, bool] = {}
# Front of the string is what is now building. W worker, S soldier, H humvee, A a box of arms.
var forge_queue: Dictionary[int, String] = {}
var self_run := false
static var winner := 0
# Whether the other side gave up, and its heart still beats.
static var resigned := false
# What the players do: nothing yet, walk in and shake hands, play, or see one of them die. The match counts the seconds of the second and the last.
enum Stage { SEATS, OPENING, PLAY, CLOSING }
var stage: Stage = Stage.SEATS
# Up from 0, and 0 in between: a view blends from the last value, and would show the end first if this counted down.
var stage_age := 0.0
var late := 0.0
# Runs only while both seats are taken.
var time_left: float = Rules.MATCH_SEC
# Where each side's new soldiers walk to. A side without an entry has not set one.
var rally: Dictionary[int, Vector3] = {}
var spawned_soldiers := 0
var spawned_workers := 0
var spawned_humvees := 0
# Munitions of each side, the seconds left of the press at its forge, and whether that press has oil.
var arms_bank: Dictionary[int, int] = {}
var press_left: Dictionary[int, float] = {}
var press_oil: Dictionary[int, bool] = {}
var planned_trenches := 0


func _ready() -> void:
	Simulated.match_result(winner, resigned)
	Simulated.on(Simulated.player_joined, _join)
	Simulated.on(tick, _tick)
	Simulated.command(add_bot).with_sender()
	# Cheetah leaves .dev() commands out of release exports.
	Simulated.command(debug_kill).with_sender().dev()
	Simulated.command(debug_clock).with_sender().dev()
	Simulated.command(debug_play).with_sender().dev()
	Simulated.command(debug_clear_trees).with_sender()
	Simulated.command(debug_quick).with_sender().dev()
	Simulated.command(debug_self_run).with_sender().dev()
	Simulated.command(debug_dig).with_sender().dev()
	Simulated.command(debug_kill_workers).with_sender().dev()
	Simulated.command(debug_hurt_heart).with_sender().dev()
	Simulated.command(debug_set_hour).with_sender().dev()
	Simulated.command(debug_set_air).with_sender().dev()
	Simulated.command(debug_teleport).with_sender().dev()
	Simulated.command(debug_put).with_sender().dev()
	Simulated.command(debug_tough).with_sender().dev()
	Simulated.command(debug_break_machine).with_sender().dev()
	Simulated.command(debug_spawn_soldier).with_sender().dev()
	Simulated.command(debug_plant_pipe).with_sender().dev()
	Simulated.command(debug_lay_pipe).with_sender().dev()
	Simulated.command(debug_hurt_pipe).with_sender().dev()
	Simulated.command(debug_break_bridges).with_sender().dev()
	Simulated.command(debug_hurt_units).with_sender().dev()
	Simulated.command(debug_plant_mlrs).with_sender().dev()
	Simulated.command(debug_fire_mlrs).with_sender().dev()
	Simulated.command(debug_store).with_sender().dev()
	Simulated.command(debug_empty).with_sender()
	Simulated.command(debug_seat).with_sender().dev()
	Simulated.command(debug_ride).with_sender().dev()
	Simulated.command(debug_dry).with_sender().dev()
	Simulated.command(debug_order).with_sender().dev()
	Simulated.command(debug_arm).with_sender().dev()
	Simulated.command(debug_level).with_sender().dev()
	Simulated.command(debug_fill_ore).with_sender().dev()
	Simulated.command(debug_spawn_humvee).with_sender().dev()
	Simulated.command(debug_plant_bridge).with_sender().dev()


func _join(player: int) -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.owner_id == player:
			return
	ensure_board()
	if not has_host:
		host_player = player
		has_host = true
	sit(player, 0, 0.0)


# The host may put a bot in the other seat while nobody has it.
func add_bot(sender: int, stray: float) -> void:
	if sender == host_player and Simulated.find_all(Commander).size() == 1:
		sit(0, sender, clampf(stray, 0.0, 1.0))


# Seats a player, or the bot that bot_of plays.
func sit(player: int, bot_of: int, stray: float) -> void:
	# Take the free side: a player who left gives theirs up.
	var slot := 0
	for commander: Commander in Simulated.find_all(Commander):
		if commander.slot == 0:
			slot = 1
	var commander := commander_scene.instantiate() as Commander
	commander.slot = slot
	commander.position = Vector3(Rules.BASE_X if slot == 0 else -Rules.BASE_X, 0.0, 0.0)
	commander.bot_of = bot_of
	commander.bot_stray = stray
	if player != 0:
		commander.give_ownership(player)
	add_sibling(commander)
	var head := head_scene.instantiate() as FocusHead
	head.slot = slot
	head.position = FocusHead.seat(slot)
	add_sibling(head)
	if not gen_left.has(slot):
		metal_bank[slot] = Rules.METAL_KEEP
		oil_bank[slot] = 0
		fuel_bank[slot] = 0
		gen_left[slot] = 0.0
		solid_only[slot] = false
		arms_bank[slot] = Rules.ARMS_START
		press_left[slot] = 0.0
		press_oil[slot] = false
		forge_queue[slot] = ""
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			return
	for i in range(Rules.START_SOLDIERS):
		spawn_soldier(slot, i, false)
	for i in range(Rules.START_WORKERS):
		spawn_worker(slot, i, false)


func _tick(delta: float) -> void:
	ensure_board()
	tick_mlrs(delta)
	tick_domes(delta)
	tick_deaths()
	tick_bridges()
	tick_pipes(delta)
	tick_requests()
	tick_generation(delta)
	tick_press(delta)
	tick_supply()
	tick_stage(delta)
	tick_resign()
	tick_hearts(delta)
	tick_clock(delta)


func ensure_board() -> void:
	for rules: Rules in Simulated.find_all(Rules):
		if rules.setup_done:
			return
		rules.setup_done = true
		rules.ground_seed = randi_range(1, 30000)
	spawn_buildings()
	spawn_trees(spawn_deposits())
	var river := river_scene.instantiate() as OilRiver
	river.position = Vector3(0.0, 0.0, 0.0)
	add_sibling(river)
	spawn_side(0)
	spawn_side(1)


func spawn_side(slot: int) -> void:
	var x := Rules.BASE_X if slot == 0 else -Rules.BASE_X
	var forge := machine_scene.instantiate() as Machine
	forge.slot = slot
	forge.kind = 0
	forge.hp = Rules.MACHINE_HP
	forge.position = Vector3(x, 0.0, -Rules.MACHINE_Z)
	# Fronts toward the river.
	var front := Quaternion(Vector3.UP, PI * (0.5 if slot == 0 else -0.5))
	forge.quaternion = front
	add_sibling(forge)
	var still := machine_scene.instantiate() as Machine
	still.slot = slot
	still.kind = 1
	still.hp = Rules.MACHINE_HP
	still.position = Vector3(x, 0.0, Rules.MACHINE_Z)
	still.quaternion = front
	add_sibling(still)
	var heart := heart_scene.instantiate() as Heart
	heart.slot = slot
	heart.hp = Rules.HEART_HP
	heart.glass_hp = Rules.GLASS_HP
	heart.position = Vector3(x, 0.0, 0.0)
	add_sibling(heart)
	var dome := dome_scene.instantiate() as Dome
	dome.slot = slot
	dome.ammo = Rules.DOME_AMMO
	dome.position = Vector3(x + (-Rules.DOME_X if slot == 0 else Rules.DOME_X), 0.0, 0.0)
	dome.quaternion = front
	add_sibling(dome)


# Three on each bank, mirrored through the middle so neither side gets better cover.
func spawn_buildings() -> void:
	for spot in building_spots():
		var building := building_scene.instantiate() as Building
		building.position = spot
		add_sibling(building)


# The same turned round the middle of the table.
func building_spots() -> Array[Vector3]:
	return [
		Vector3(84.0, 0.0, 120.0), Vector3(84.0, 0.0, -120.0), Vector3(156.0, 0.0, 102.0),
		Vector3(-84.0, 0.0, -120.0), Vector3(-84.0, 0.0, 120.0), Vector3(-156.0, 0.0, -102.0),
	]


# New places every match. Each tree has a twin on the other half, turned round the middle, so neither side gets better cover.
# None grows on metal or hides it from a player.
func spawn_trees(metal: Array[Vector3]) -> void:
	var spots: Array[Vector3] = []
	# Room runs out long before the tries do.
	for i in Rules.TREES * 20:
		var at := Vector3(randf_range(22.0, Rules.TABLE_HX - 12.0), 0.0, randf_range(12.0 - Rules.TABLE_HZ, Rules.TABLE_HZ - 12.0))
		if spots.size() >= Rules.TREES or not tree_fits(at, spots, metal):
			continue
		spots.append(at)
	for spot in spots:
		for side: float in [1.0, -1.0]:
			var tree := tree_scene.instantiate() as BoardTree
			tree.position = on_ground(spot * side)
			add_sibling(tree)


# Clear of the river, the way between the bases, the bases, ponds, buildings, metal and other trees.
func tree_fits(at: Vector3, others: Array[Vector3], metal: Array[Vector3]) -> bool:
	if Rules.bank(at) < 16.0:
		return false
	if absf(at.z) < Rules.TREE_LANE and at.x < Rules.BASE_X + Rules.PAD.x + 6.0:
		return false
	if absf(at.x - Rules.BASE_X) < Rules.PAD.x + 6.0 and absf(at.z) < Rules.PAD.z + 6.0:
		return false
	# Where new units gather. The twin of a tree stands on the other side of the other base.
	if absf(at.x - Rules.BASE_X) < 22.0 and absf(at.z) < Rules.BELT_END + 22.0:
		return false
	for pond in Air.pond_spots():
		if Vector2(at.x - pond.x, at.z - pond.z).length() < pond.y + 4.0:
			return false
	# By place: buildings made in this same tick are not in find_all() yet.
	for spot in building_spots():
		if absf(at.x - spot.x) < 9.0 and absf(at.z - spot.z) < 9.0:
			return false
	for other in others:
		if at.distance_to(other) < Rules.TREE_GAP:
			return false
	for spot in metal:
		for side: float in [1.0, -1.0]:
			var tree := on_ground(at * side)
			if absf(spot.x - tree.x) < 5.0 and absf(spot.z - tree.z) < 5.0 or hides(spot, tree, Rules.TREE_LOOK):
				return false
	return true


# True when something this large, half its size, stands between a deposit and the head of either player.
func hides(metal: Vector3, at: Vector3, half: Vector3) -> bool:
	# As wide as the deposit too, so no part of it is behind.
	var size := half + Vector3(0.7, 0.0, 0.7)
	for rules: Rules in Simulated.find_all(Rules):
		for slot in 2:
			if rules.hits_box(FocusHead.seat(slot), metal, at + Vector3(0.0, half.y, 0.0), size):
				return true
	return false


# Metal both players can see from their seats, past the buildings and the hills.
func in_view(metal: Vector3) -> bool:
	for spot in building_spots():
		if absf(metal.x - spot.x) < 6.0 and absf(metal.z - spot.z) < 5.0 or hides(metal, spot, Rules.HOUSE_LOOK):
			return false
	for rules: Rules in Simulated.find_all(Rules):
		for slot in 2:
			if rules.behind_hill(FocusHead.seat(slot), metal + Vector3(0.0, 0.5, 0.0), 1.0):
				return false
	return true


func spawn_deposits() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in Rules.DEPOSIT_COUNT:
		var at := deposit_spot(i)
		# Far more tries than it takes.
		for again in 40:
			if in_view(at):
				break
			at = deposit_spot(i)
		spots.append(at)
		var deposit := deposit_scene.instantiate() as Deposit
		deposit.deposit_id = i
		deposit.position = at
		for rules: Rules in Simulated.find_all(Rules):
			deposit.remaining = rules.deposit_metal(at)
		add_sibling(deposit)
	return spots


# A quarter favors each side and half lines the middle, on both banks of the river.
# Each deposit has its own lane, so none overlap each other, the river or a base.
func deposit_spot(i: int) -> Vector3:
	var span := Rules.TABLE_HZ * 0.8
	var x := randf_range(27.0, 63.0)
	var lane := i - 2
	var width := span * 0.5
	if i < 2 or i >= 6:
		x = randf_range(90.0, 124.0)
		lane = i % 2
		width = span
	if i < 2 or (i >= 2 and i < 6 and i % 2 == 0):
		x = -x
	var z := -span + width * (float(lane) + randf_range(0.2, 0.8))
	if width == span:
		# Near enough to the base to start on.
		z = randf_range(23.0, 63.0) * (1.0 if lane == 1 else -1.0)
	# None in a pond.
	for pond in Air.pond_spots():
		if Vector2(absf(x) - pond.x, z - pond.z).length() < pond.y + 2.0:
			x = signf(x) * (pond.x + (pond.y + 2.0) * (1.0 if absf(x) > 80.0 else -1.0))
	return on_ground(Vector3(x, 0.0, z))


func enqueue(slot: int, kind: String) -> void:
	if kind != "W" and kind != "S" and kind != "H" and kind != "A":
		return
	var queued: String = str(forge_queue.get(slot, ""))
	if queued.length() >= Rules.FORGE_MAX:
		return
	forge_queue[slot] = queued + kind


func spawn_worker(slot: int, index: int, rides: bool) -> void:
	var worker := worker_scene.instantiate() as Worker
	# Soldiers already stand on the BASE_X - 28 rank. A worker spawned there can jam against one.
	var x := Rules.BASE_X - 32.0
	if slot == 1:
		x = -x
	var z := 5.0 + 4.0 * float((index / 2) % 5)
	if index % 2 == 0:
		z = -z
	worker.position = Vector3(x, 0.05, z)
	worker.team_slot = slot
	worker.hp = Rules.SOLDIER_HP
	if not rides and index == 0:
		worker.position = Rules.post(slot) + Vector3(0.0, 0.05, 0.0)
		worker.task = "F"
	if rides:
		worker.position = belt_start(slot)
		worker.belt = Rules.BELT_SEC
		worker.goal = belt_place(slot, index, -1.0)
		worker.job = Worker.Job.WALK
		worker.fresh = true
	add_sibling(worker)
	spawned_workers += 1


func spawn_soldier(slot: int, index: int, rides: bool) -> void:
	var soldier := soldier_scene.instantiate() as Soldier
	# In front of the base, alternating sides of the dome, always on the table.
	var x := Rules.BASE_X - 28.0
	if slot == 1:
		x = -x
	var z := 5.0 + 4.0 * float((index / 2) % 5)
	if index % 2 == 0:
		z = -z
	soldier.position = Vector3(x, 0.05, z)
	soldier.team_slot = slot
	soldier.hp = Rules.SOLDIER_HP
	if rides:
		soldier.position = belt_start(slot)
		soldier.belt = Rules.BELT_SEC
		soldier.goal = belt_place(slot, index, 1.0)
		soldier.duty = Soldier.Duty.MOVE
		soldier.fresh = true
	if rally.has(slot):
		soldier.goal = rally[slot]
		soldier.duty = Soldier.Duty.MOVE
	add_sibling(soldier)
	spawned_soldiers += 1


func spawn_humvee(slot: int, index: int, rides: bool) -> void:
	var humvee := humvee_scene.instantiate() as Humvee
	var x := Rules.BASE_X - 36.0
	if slot == 1:
		x = -x
	var z := 8.0 + 4.0 * float(index % 4)
	if index % 2 == 0:
		z = -z
	humvee.position = Vector3(x, 0.05, z)
	humvee.slot = slot
	humvee.hp = Rules.HUMVEE_HP
	if rides:
		humvee.position = belt_start(slot)
		humvee.belt = Rules.BELT_SEC
		humvee.rolls = true
# The place nearest the river fills first, and the far row before the near one, so nobody parks in the way.
		var river := -1.0 if slot == 0 else 1.0
		humvee.onward = Vector3(humvee.position.x + (7.5 - float(index % 4) * 5.0) * river, 0.0, -Rules.BELT_END - 20.0 + 6.0 * float(index / 4 % 2))
		humvee.goal = humvee.onward - Vector3(6.0 * river, 0.0, 0.0)
		humvee.duty = Humvee.Duty.MOVE
	add_sibling(humvee)
	spawned_humvees += 1


func spawn_box(slot: int) -> void:
	var box := arms_box_scene.instantiate() as ArmsBox
	box.slot = slot
	box.position = belt_start(slot)
	add_sibling(box)


# A new unit rides the belt out of the forge and drops off outside the base. Then it makes room for the next one: soldiers gather
# on the side of the river or go to the rally point, workers wait on the other side, and humvees roll on ahead.
# There they all turn to the enemy.
func belt_start(slot: int) -> Vector3:
	return Vector3(Rules.BASE_X if slot == 0 else -Rules.BASE_X, Rules.BELT_TOP, -Rules.BELT_FROM)


# Where one waits then. hand is 1 toward the river and -1 away from it.
func belt_place(slot: int, index: int, hand: float) -> Vector3:
	var place := index % 15
	var off := (4.5 + 3.0 * float(place % 5)) * hand
	return Vector3(Rules.BASE_X - off if slot == 0 else off - Rules.BASE_X, 0.0, -Rules.BELT_END - 2.0 - 3.0 * float(place / 5))


func set_rally(slot: int, at: Vector3) -> void:
	rally[slot] = at


# The forge takes metal only as a unit comes out, so a cancelled one costs nothing.
func cancel(slot: int, index: int) -> void:
	var queued: String = str(forge_queue.get(slot, ""))
	if index < 0 or index >= queued.length():
		return
	forge_queue[slot] = queued.substr(0, index) + queued.substr(index + 1)
	if index == 0:
		gen_left[slot] = 0.0


func unit_cost(kind: String) -> int:
	if kind == "H":
		return Rules.HUMVEE_METAL
	if kind == "A":
		return Rules.BOX_METAL
	return Rules.UNIT_METAL


func store(slot: int, metal: int, oil: int) -> void:
	metal_bank[slot] = metal_bank.get(slot, 0) + metal
	oil_bank[slot] = oil_bank.get(slot, 0) + oil


func leave_goods(at: Vector3, metal: int, oil: int) -> void:
	if metal <= 0 and oil <= 0:
		return
	var pile := pickup_scene.instantiate() as Pickup
	pile.metal = metal
	pile.oil = oil
	pile.position = at
	add_sibling(pile)


func tick_requests() -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.want_deliver:
			store(commander.slot, commander.carry_metal, commander.carry_oil)
			commander.carry_metal = 0
			commander.carry_oil = 0
			commander.want_deliver = false


# Places a plan, or moves this side's own while no metal is in it. Unfinished plans are one of each kind a side. Trenches have plan_trenches().
func plan(slot: int, kind: String, at: Vector3) -> void:
	if plan_error(slot, kind, at) != "":
		return
	var spot := plan_spot(slot, kind, at)
	if kind == "B":
		plan_bridge(slot, spot)
	elif kind == "P":
		plan_pipe(slot, spot)
	elif kind == "M":
		plan_mlrs(slot, spot)


# Where a plan asked for here comes to stand. The table preview draws it there.
func plan_spot(slot: int, kind: String, at: Vector3) -> Vector3:
	var x := 0.0
	var edge := 1.0 if kind == "P" else 2.0
	var z := clampf(at.z, -Rules.TABLE_HZ + edge, Rules.TABLE_HZ - edge)
	if kind == "B":
		x = Rules.river_x(z)
	elif kind == "P":
		x = Rules.river_x(z) + Rules.RIVER_HX * (1.0 if slot == 0 else -1.0)
	else:
		x = clampf(at.x, -Rules.TABLE_HX + 2.0, Rules.TABLE_HX - 2.0)
	return Vector3(x, 0.0, z)


# Why a plan cannot go here, in words for the player, or "" when it can.
func plan_error(slot: int, kind: String, at: Vector3) -> String:
	var spot := plan_spot(slot, kind, at)
	# A table click on the bank line can land a hair short of it.
	var clear := Rules.RIVER_HX + 0.95
	if kind != "B" and Rules.bank(at) * (1.0 if slot == 0 else -1.0) < clear:
		return "Your side of the river only"
	if kind == "M" and Rules.at_belt(spot, 1.5):
		return "Too close to the base"
	if kind == "M" and absf(absf(spot.x) - Rules.BASE_X) < Rules.PAD.x + 5.0 and absf(spot.z) < Rules.PAD.z + 2.0:
		return "Too close to the base"
	if kind == "B":
		for building: Building in Simulated.find_all(Building):
			if absf(building.position.x - spot.x) < Rules.BRIDGE_HX + 4.0 and absf(building.position.z - spot.z) < Rules.BRIDGE_HZ + 3.0:
				return "A building is in the way"
		for trench: Trench in Simulated.find_all(Trench):
			if trench.metal > 0 and shuts_exit(trench.position, trench.facing, spot.z):
				return "A trench would block the exit"
		for bridge: Bridge in Simulated.find_all(Bridge):
			if bridge.slot == slot and not bridge.built() and bridge.metal > 0:
				return "Workers already started it"
			if bridge.metal > 0 and absf(bridge.position.z - spot.z) < Rules.BRIDGE_HZ * 2.0:
				return "Too close to another bridge"
	elif kind == "P":
		for pipe: Pipe in Simulated.find_all(Pipe):
			if pipe.slot == slot and pipe.metal > 0:
				return "One pipe a side"
		for rules: Rules in Simulated.find_all(Rules):
			if rules.pipe_route(slot, spot.z).is_empty():
				return "No way to the still from here"
	elif kind == "M":
		for mlrs: Mlrs in Simulated.find_all(Mlrs):
			if mlrs.slot == slot and mlrs.metal > 0:
				return "One MLRS a side"
		if mlrs_blocked(spot):
			return "A building, tree or pipe is in the way"
	else:
		return "Unknown plan"
	return ""


func plan_bridge(slot: int, spot: Vector3) -> void:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.slot == slot and not bridge.built():
			bridge.position = spot
			return
	var bridge := bridge_scene.instantiate() as Bridge
	bridge.slot = slot
	bridge.hp = Rules.BRIDGE_HP
	bridge.position = spot
	add_sibling(bridge)


# A surface pipe runs from this bank of the river to the still.
func plan_pipe(slot: int, spot: Vector3) -> void:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot:
			pipe.position = spot
			pipe.line = pipe_line(slot, spot.z)
			pipe.ramps = pipe_ramps(pipe.line)
			pipe.beds = ramp_beds(pipe.ramps)
			pipe.raise()
			return
	var pipe := pipe_scene.instantiate() as Pipe
	pipe.slot = slot
	pipe.hp = Rules.PIPE_HP
	pipe.flow_left = Rules.PIPE_FLOW
	pipe.position = spot
	pipe.line = pipe_line(slot, spot.z)
	pipe.ramps = pipe_ramps(pipe.line)
	pipe.beds = ramp_beds(pipe.ramps)
	add_sibling(pipe)


func ramp_beds(ramps: Array[Vector3]) -> Array[Vector3]:
	var beds: Array[Vector3] = []
	for rules: Rules in Simulated.find_all(Rules):
		for ramp in ramps:
			beds.append(rules.ramp_bed(ramp))
	return beds


func pipe_ramps(line: Array[Vector3]) -> Array[Vector3]:
	var ramps: Array[Vector3] = []
	for rules: Rules in Simulated.find_all(Rules):
		ramps = rules.pipe_ramps(line)
	return ramps


func pipe_line(slot: int, z: float) -> Array[Vector3]:
	var line: Array[Vector3] = []
	for rules: Rules in Simulated.find_all(Rules):
		line = rules.pipe_route(slot, z)
	return line


func plan_mlrs(slot: int, spot: Vector3) -> void:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot:
			mlrs.position = on_ground(spot)
			return
	var mlrs := mlrs_scene.instantiate() as Mlrs
	mlrs.side = slot
	mlrs.quaternion = Quaternion(Vector3.UP, PI * (0.5 if slot == 0 else -0.5))
	mlrs.position = on_ground(spot)
	add_sibling(mlrs)


func on_ground(at: Vector3) -> Vector3:
	for rules: Rules in Simulated.find_all(Rules):
		return rules.on_ground(at)
	return at


# Which way trenches on this line run. A line too short to tell runs along the table.
func trench_facing(from: Vector3, to: Vector3) -> Vector2:
	var line := Vector2(to.x - from.x, to.z - from.z)
	return line.normalized() if line.length() > 2.0 else Vector2(1.0, 0.0)


# The middles of the trenches that make a line from here to there, as many as the side has left. At least one, however short the line is.
func trench_run(slot: int, from: Vector3, to: Vector3) -> Array[Vector3]:
	var left := Rules.TRENCH_SIDE
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == slot:
			left -= 1
	var facing := trench_facing(from, to)
	var spots: Array[Vector3] = []
	for i in mini(left, maxi(1, roundi(Vector2(to.x - from.x, to.z - from.z).length() / Rules.TRENCH_STEP))):
		var along := (i + 0.5) * Rules.TRENCH_STEP
		spots.append(Vector3(from.x + facing.x * along, 0.0, from.z + facing.y * along))
	return spots


# Where a line begun here starts: on the trench beside it, or right here.
func trench_start(at: Vector3) -> Vector3:
	var best := Vector3(at.x, 0.0, at.z)
	var near := 3.0
	for trench: Trench in Simulated.find_all(Trench):
		var spot := trench.middle(at)
		var gap := Vector2(at.x - spot.x, at.z - spot.z).length()
		if gap < near:
			near = gap
			best = spot
	return best


# Plans every trench of the line that fits. The others are left out.
func plan_trenches(slot: int, from: Vector3, to: Vector3) -> void:
	var facing := trench_facing(from, to)
	for spot in trench_run(slot, from, to):
		if trench_error(slot, spot, facing) != "":
			continue
		var trench := trench_scene.instantiate() as Trench
		trench.slot = slot
		planned_trenches += 1
		trench.number = planned_trenches
		trench.facing = facing
		trench.quaternion = Quaternion(Vector3.UP, atan2(-facing.y, facing.x))
		trench.position = spot
		add_sibling(trench)


# This side's unfinished trench at this spot.
func trench_plan(slot: int, at: Vector3) -> Trench:
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == slot and not trench.built():
			var off := trench.local(at)
			if absf(off.x) < Rules.TRENCH_HALF.x and absf(off.z) < Rules.TRENCH_HALF.z + 1.0:
				return trench
	return null


# True when a trench here would stand in the way off a bridge at this z.
func shuts_exit(at: Vector3, facing: Vector2, z: float) -> bool:
	for i in 5:
		var along := (i - 2) * 2.5
		if absf(at.x + facing.x * along - Rules.river_x(z)) < Rules.EXIT_HX and absf(at.z + facing.y * along - z) < Rules.EXIT_HZ:
			return true
	return false


# Why one trench cannot go here, in words for the player, or "" when it can. Trenches may meet and cross.
func trench_error(slot: int, at: Vector3, facing: Vector2) -> String:
	var ends := Vector3(facing.x, 0.0, facing.y) * Rules.TRENCH_HALF.x
	for i in 5:
		var spot := at + ends * ((i - 2) * 0.55)
		if absf(spot.x) > Rules.TABLE_HX - 1.5 or absf(spot.z) > Rules.TABLE_HZ - 1.5:
			return "Off the table"
		if Rules.bank(spot) * (1.0 if slot == 0 else -1.0) < Rules.RIVER_HX + 1.5:
			return "Your side of the river only"
		if Rules.at_belt(spot, 0.5):
			return "Too close to the base"
		if absf(absf(spot.x) - Rules.BASE_X) < Rules.PAD.x + 1.5 and absf(spot.z) < Rules.PAD.z + 1.5:
			return "Too close to the base"
		for pond in Air.pond_spots():
			if Vector2(absf(spot.x) - pond.x, spot.z - pond.z).length() < pond.y + 1.5:
				return "A pond is in the way"
	for trench: Trench in Simulated.find_all(Trench):
		if at.distance_to(trench.position) < 4.0:
			return "A trench is already there"
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot == slot and humvee.velocity.length() < 0.1 and Rules.parked_on(humvee.position, at, facing):
			return "A vehicle is in the way"
	for bridge: Bridge in Simulated.find_all(Bridge):
		if shuts_exit(at, facing, bridge.position.z):
			return "It would block a bridge"
	for pipe: Pipe in Simulated.find_all(Pipe):
		for ramp in pipe.ramps:
			for i in 5:
				var spot := at + ends * ((i - 2) * 0.5)
				if Vector2(spot.x - ramp.x, spot.z - ramp.z).length() < Rules.RAMP_FOOT + 1.5:
					return "A pipe ramp is in the way"
	for rules: Rules in Simulated.find_all(Rules):
		for building: Building in Simulated.find_all(Building):
			if at.distance_to(building.position) < 12.0 and rules.hits_box(at - ends, at + ends, building.position, Vector3(4.0, 1.0, 4.0)):
				return "A building is in the way"
		for tree: BoardTree in Simulated.find_all(BoardTree):
			var trunk := Vector3(tree.position.x, 0.0, tree.position.z)
			if at.distance_to(trunk) < 10.0 and rules.hits_box(at - ends, at + ends, trunk, Vector3(Rules.TREE_HALF.x + 1.0, 1.0, Rules.TREE_HALF.z + 1.0)):
				return "A tree is in the way"
	return ""


func mlrs_blocked(at: Vector3) -> bool:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.covers(at, Rules.RAMP_FOOT):
			return true
	for building: Building in Simulated.find_all(Building):
		if absf(at.x - building.position.x) < 5.0 and absf(at.z - building.position.z) < 4.0:
			return true
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if absf(at.x - tree.position.x) < 1.6 + Rules.TREE_HALF.x and absf(at.z - tree.position.z) < 1.6 + Rules.TREE_HALF.z:
			return true
	return false


func built_mlrs(slot: int) -> Mlrs:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot and mlrs.built():
			return mlrs
	return null


# High is up in the clouds over that spot, and sends a rocket there at once. What it still had to fire at the other kind of target is off.
func aim_mlrs(slot: int, at: Vector3, high := false) -> bool:
	var mlrs := built_mlrs(slot)
	if mlrs == null or not mlrs.in_range(at):
		return false
	mlrs.aim = Vector3(clampf(at.x, -Rules.TABLE_HX + 0.5, Rules.TABLE_HX - 0.5), 0.0, clampf(at.z, -Rules.TABLE_HZ + 0.5, Rules.TABLE_HZ - 0.5))
	mlrs.aimed = true
	if mlrs.high != high:
		mlrs.due = 0
	mlrs.high = high
	if high:
		mlrs.due = mini(mlrs.due + 1, Rules.SALVO)
	mlrs.deploy()
	return true


func launch_rocket(slot: int, at: Vector3, exact: bool) -> void:
	var mlrs := built_mlrs(slot)
	if mlrs == null:
		return
	launch_from(mlrs, at, exact)


func launch_from(mlrs: Mlrs, at: Vector3, exact: bool) -> void:
	if mlrs.wait > 0.0:
		return
	if exact:
		# One rocket from any launcher, for tests.
		if mlrs.left <= 0 and not load_rocket(mlrs):
			return
	elif mlrs.due <= 0 or mlrs.left <= 0 or not mlrs.can_fire():
		return
	mlrs.left -= 1
	mlrs.due = maxi(0, mlrs.due - 1) if mlrs.left > 0 else 0
	mlrs.wait = Rules.SALVO_GAP
	var land := Vector3(at.x, 0.4, at.z)
	if not exact:
		var span := sqrt(randf()) * Rules.MLRS_SCATTER
		var turn := randf() * TAU
		land.x = clampf(land.x + cos(turn) * span, -Rules.TABLE_HX + 0.5, Rules.TABLE_HX - 0.5)
		land.z = clampf(land.z + sin(turn) * span, -Rules.TABLE_HZ + 0.5, Rules.TABLE_HZ - 0.5)
	land.y = on_ground(land).y + 0.4
	# One that comes down on the heart bursts on top of its case.
	for heart: Heart in Simulated.find_all(Heart):
		if absf(land.x - heart.position.x) < Rules.HEART_HALF.x and absf(land.z - heart.position.z) < Rules.HEART_HALF.z:
			land.y = Rules.HEART_HALF.y * 2.0
	var rocket := rocket_scene.instantiate() as Rocket
	rocket.slot = mlrs.slot
	rocket.start = mlrs.position + Vector3(0.0, 2.8, 0.0)
	if mlrs.high:
		# In the cloud that hides the spot from its own player, who looks at it from the side.
		var seat := FocusHead.seat(mlrs.slot)
		land = land.lerp(seat, Rules.ROCKET_HIGH / seat.y)
		land.y = Rules.ROCKET_HIGH
		rocket.high = true
	rocket.target = land
	rocket.flight = maxf(0.4, rocket.start.distance_to(rocket.target) / Rules.ROCKET_SPEED)
	rocket.position = rocket.start
	var tube := rocket.start
	add_sibling(rocket)
	Simulated.view(func(): Fx.live.launch(tube))


# From the blast to the nearest side of something wide, along the ground.
func gap(at: Vector3, center: Vector3, half: Vector3) -> float:
	return Vector2(maxf(absf(at.x - center.x) - half.x, 0.0), maxf(absf(at.z - center.z) - half.z, 0.0)).length()


# A rocket or a charge goes off here. It hurts all that is near, whoever it belongs to. Heavy is what it does to anything but people.
func blast(at: Vector3, heavy: int) -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		# The humvee takes the hit for its driver.
		if soldier.ride == null and soldier.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			soldier.apply_hurt(Rules.ROCKET_SOLDIER)
	for worker: Worker in Simulated.find_all(Worker):
		if worker.ride == null and worker.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			worker.apply_hurt(Rules.ROCKET_SOLDIER)
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.position.distance_to(at) <= Rules.ROCKET_RADIUS:
			humvee.hurt(heavy)
	for machine: Machine in Simulated.find_all(Machine):
		if gap(at, machine.position, Vector3(Rules.MACHINE_HALF, 0.0, Rules.MACHINE_HALF)) <= Rules.ROCKET_RADIUS:
			machine.hurt(heavy)
	for heart: Heart in Simulated.find_all(Heart):
		if gap(at, heart.position, Rules.HEART_HALF) <= Rules.ROCKET_RADIUS:
			heart.hurt(heavy, at)
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.position.distance_to(at) <= Rules.ROCKET_RADIUS + Rules.BRIDGE_HZ:
			bridge.hurt(heavy)
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.covers(at, Rules.ROCKET_RADIUS + Rules.PIPE_HZ):
			pipe.hurt(heavy, at)
	for building: Building in Simulated.find_all(Building):
		if building.position.distance_to(at) <= Rules.ROCKET_RADIUS + 4.0:
			building.queue_free()
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if tree.position.distance_to(at) <= Rules.ROCKET_RADIUS + 2.0:
			tree.queue_free()


func load_rocket(mlrs: Mlrs) -> bool:
	if mlrs.left >= Rules.SALVO or mlrs.arms < Rules.ROCKET_ARMS:
		return false
	mlrs.arms -= Rules.ROCKET_ARMS
	mlrs.left += 1
	return true


func tick_mlrs(delta: float) -> void:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if not mlrs.built():
			continue
		mlrs.wait = maxf(0.0, mlrs.wait - delta)
		launch_from(mlrs, mlrs.aim, false)
		mlrs.load = mlrs.load + delta if mlrs.left < Rules.SALVO else 0.0
		if mlrs.load >= Rules.MLRS_LOAD:
			mlrs.load = 0.0 if load_rocket(mlrs) else Rules.MLRS_LOAD


# A dome shoots so that rocket and interceptor meet as the rocket comes into range, or as soon as they can after that.
func tick_domes(delta: float) -> void:
	for dome: Dome in Simulated.find_all(Dome):
		reload_dome(dome, delta)
		for rocket: Rocket in Simulated.find_all(Rocket):
			if dome.ammo > 0 and rocket.slot != dome.slot and not rocket.hunted:
				intercept(dome, rocket)


# An empty tube fills from the side's arms, one at a time.
func reload_dome(dome: Dome, delta: float) -> void:
	var arms: int = arms_bank.get(dome.slot, 0)
	if dome.ammo >= Rules.DOME_AMMO or arms < Rules.ROCKET_ARMS + Rules.ARMS_KEEP:
		dome.wait = Rules.DOME_RELOAD
		return
	dome.wait -= delta
	if dome.wait > 0.0:
		return
	dome.wait = Rules.DOME_RELOAD
	dome.ammo += 1
	arms_bank[dome.slot] = arms - Rules.ROCKET_ARMS


func intercept(dome: Dome, rocket: Rocket) -> void:
	var tube := dome.position + dome.quaternion * (Rules.DOME_MOUTH + Vector3(Rules.DOME_TUBE * (dome.ammo % 3 - 1), 0.0, 0.0))
	var due := rocket.age
	while due < rocket.flight - 0.05:
		due += 0.05
		var meet := rocket.place(due)
		if meet.distance_to(dome.position) > Rules.DOME_RANGE:
			continue
		var takes := tube.distance_to(meet) / Rules.DOME_SPEED
		var left := due - rocket.age
		if left < takes:
			continue
		# Too early. A later tick sends it.
		if left > takes + 0.1:
			return
		launch_interceptor(dome, rocket, tube, meet, left)
		return


func launch_interceptor(dome: Dome, rocket: Rocket, tube: Vector3, meet: Vector3, flight: float) -> void:
	dome.ammo -= 1
	rocket.hunted = true
	var shot := interceptor_scene.instantiate() as Interceptor
	shot.dome = dome
	shot.prey = rocket
	shot.start = tube
	shot.bend = tube + dome.quaternion * Rules.DOME_WAY * tube.distance_to(meet) * 0.4
	shot.meet = meet
	shot.flight = flight
	shot.position = tube
	add_sibling(shot)
	Simulated.view(func(): Fx.live.launch(tube))


func tick_deaths() -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.hp > 0:
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.possessed == soldier:
				commander.lose_body()
		var fell := soldier.position
		var side := soldier.team_slot
		var faced := soldier.quaternion
		var hatted := soldier.helmet
		Simulated.view(func(): Fx.live.death(fell, faced, side, false, hatted))
		soldier.queue_free()
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp <= 0:
			leave_goods(worker.position, worker.carry_metal, worker.carry_oil)
			var fell := worker.position
			var side := worker.team_slot
			var faced := worker.quaternion
			Simulated.view(func(): Fx.live.death(fell, faced, side, true, true))
			worker.queue_free()
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.hp <= 0:
			humvee.drop()
			leave_goods(humvee.position, humvee.cargo, 0)
			var wreck := humvee.position
			var turn := humvee.quaternion
			var big := humvee is Mlrs
			var owner_slot := humvee.slot
			Simulated.view(func(): Fx.live.wreck(wreck, turn, big, owner_slot))
			humvee.queue_free()
	for pile: Pickup in Simulated.find_all(Pickup):
		if pile.empty():
			pile.queue_free()


func tick_bridges() -> void:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.hp <= 0:
			bridge.queue_free()


func tick_pipes(delta: float) -> void:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.hp <= 0:
			pipe.queue_free()
			continue
		if not pipe.built():
			continue
		pipe.flow_left -= delta
		if pipe.flow_left > 0.0:
			continue
		pipe.flow_left = Rules.PIPE_FLOW
		if not pipe.flowing():
			pipe.oil = maxi(0, pipe.oil - Rules.PIPE_LEAK)
		elif pipe.oil < pipe.holds():
			pipe.oil += Rules.PIPE_LITERS
		else:
			store(pipe.slot, 0, Rules.PIPE_LITERS)


func machines_up(slot: int) -> bool:
	var forge := false
	var still := false
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot != slot or machine.hp <= 0:
			continue
		if machine.kind == 0:
			forge = true
		if machine.kind == 1:
			still = true
	return forge and still


# Who stands at the terminal of this side's forge: a worker, a soldier, or null.
func operator_of(slot: int) -> Node3D:
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == slot and worker.operates():
			return worker
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot and soldier.operates():
			return soldier
	return null


func forge_works(slot: int) -> bool:
	return machines_up(slot) and (self_run or operator_of(slot) != null)


func tick_generation(delta: float) -> void:
	for slot in gen_left.keys():
		var queued: String = str(forge_queue.get(slot, ""))
		if queued == "":
			continue
		if not forge_works(slot):
			continue
		var metal: int = metal_bank.get(slot, 0)
		var cost := unit_cost(queued.substr(0, 1))
		if metal < cost:
			continue
		var oil: int = oil_bank.get(slot, 0)
		var fuel: int = fuel_bank.get(slot, 0)
		if oil >= Rules.CAN and fuel < Rules.CAN:
			oil_bank[slot] = oil - Rules.CAN
			fuel_bank[slot] = fuel + Rules.CAN
			fuel = fuel_bank[slot]
		# Fuel counts when the unit starts. Fuel that arrives later is kept for the next one.
		if gen_left.get(slot, 0.0) <= 0.0:
			solid_only[slot] = fuel < Rules.CAN
			gen_left[slot] = Rules.GEN_BOTH if fuel >= Rules.CAN else Rules.GEN_SOLID
		gen_left[slot] = gen_left[slot] - delta
		if gen_left[slot] > 0.0:
			continue
		metal_bank[slot] = metal - cost
		if not solid_only[slot]:
			# A vehicle may have filled its tank from it meanwhile.
			fuel_bank[slot] = maxi(0, fuel - Rules.CAN)
		if queued.substr(0, 1) == "W":
			spawn_worker(slot, spawned_workers, true)
		elif queued.substr(0, 1) == "H":
			spawn_humvee(slot, spawned_humvees, true)
		elif queued.substr(0, 1) == "A":
			spawn_box(slot)
		else:
			spawn_soldier(slot, spawned_soldiers, true)
		forge_queue[slot] = queued.substr(1)
		gen_left[slot] = 0.0


# The forge presses arms beside its units, out of the metal they do not need.
func tick_press(delta: float) -> void:
	for slot in arms_bank.keys():
		var left: float = press_left.get(slot, 0.0)
		var arms: int = arms_bank.get(slot, 0)
		if not forge_works(slot):
			continue
		if left <= 0.0:
			var metal: int = metal_bank.get(slot, 0)
			var oil: int = oil_bank.get(slot, 0)
			if arms >= Rules.ARMS_CAP or metal <= Rules.METAL_KEEP:
				continue
			metal_bank[slot] = metal - 1
			press_oil[slot] = oil >= Rules.CAN
			if oil >= Rules.CAN:
				oil_bank[slot] = oil - Rules.CAN
			left = Rules.ARMS_SEC
		left -= delta
		press_left[slot] = maxf(0.0, left)
		if left <= 0.0:
			arms_bank[slot] = mini(Rules.ARMS_CAP, arms + (Rules.ARMS_OIL if press_oil.get(slot, false) else Rules.ARMS_SOLID))


# Arms and fuel go out by themselves: from the base to whoever is near it, and from a humvee's crate to the launcher and the
# soldiers round it.
func tick_supply() -> void:
	for box: ArmsBox in Simulated.find_all(ArmsBox):
		if box.belt <= -ArmsBox.STANDS:
			arms_bank[box.slot] = arms_bank.get(box.slot, 0) + Rules.BOX_ARMS
			box.queue_free()
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if not mlrs.built() or mlrs.hp <= 0:
			continue
		if not mlrs.stocked:
			mlrs.stocked = true
			load_up(mlrs, Rules.SALVO_ARMS)
		for humvee: Humvee in Simulated.find_all(Humvee):
			if humvee is Mlrs or humvee.slot != mlrs.slot or humvee.arms <= 0 or mlrs.arms >= mlrs.hold() or mlrs.flat(humvee.position) > Rules.SUPPLY_RIDE:
				continue
			var load := mini(mlrs.hold() - mlrs.arms, humvee.arms)
			mlrs.arms += load
			humvee.arms -= load
			humvee.loads += 1
			var at := mlrs.position
			Simulated.view(func(): Fx.live.play("thud", at, -8.0))
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.hp <= 0 or not near_base(humvee.slot, humvee.position):
			continue
		if humvee is Mlrs and not (humvee as Mlrs).built():
			continue
		if humvee.cargo > 0:
			store(humvee.slot, humvee.cargo, 0)
			humvee.cargo = 0
			humvee.loads += 1
			var at := humvee.position
			Simulated.view(func(): Fx.live.play("thud", at, -8.0))
		humvee.flats = 0
		load_up(humvee, humvee.hold())
		refuel(humvee)
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.rounds >= Rules.ROUNDS and soldier.charge or soldier.hp <= 0:
			continue
		if near_base(soldier.team_slot, soldier.position):
			var arms: int = arms_bank.get(soldier.team_slot, 0)
			var load := mini(Rules.ROUNDS - soldier.rounds, arms)
			soldier.rounds += load
			arms -= load
			if not soldier.charge and arms >= Rules.ARMS_KEEP + Rules.CHARGE_ARMS:
				soldier.charge = true
				arms -= Rules.CHARGE_ARMS
			arms_bank[soldier.team_slot] = arms
		for humvee: Humvee in Simulated.find_all(Humvee):
			if not humvee is Mlrs and humvee.slot == soldier.team_slot and humvee.arms > 0 and soldier.flat(humvee.position) <= Rules.SUPPLY_RIDE:
				var load := mini(Rules.ROUNDS - soldier.rounds, humvee.arms)
				soldier.rounds += load
				humvee.arms -= load
				if not soldier.charge and humvee.arms >= Rules.CHARGE_ARMS:
					soldier.charge = true
					humvee.arms -= Rules.CHARGE_ARMS


# A launcher and the humvee sent to one take the last arms too. Any other humvee leaves some for the guns.
func load_up(humvee: Humvee, most: int) -> void:
	var arms: int = arms_bank.get(humvee.slot, 0)
	var load := mini(most - humvee.arms, arms - (0 if humvee is Mlrs or humvee.serves != null else Rules.ARMS_KEEP))
	if load > 0:
		humvee.arms += load
		arms_bank[humvee.slot] = arms - load


func refuel(humvee: Humvee) -> void:
	var fuel: int = fuel_bank.get(humvee.slot, 0)
	var oil: int = oil_bank.get(humvee.slot, 0)
	var load := mini(floori(Rules.TANK - humvee.tank), fuel + oil)
	if load <= 0:
		return
	humvee.tank += float(load)
	var first := mini(load, fuel)
	fuel_bank[humvee.slot] = fuel - first
	oil_bank[humvee.slot] = oil - (load - first)


# The finished launcher of this side that this spot is beside, or null.
func launcher_at(slot: int, at: Vector3) -> Mlrs:
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot and mlrs.built() and mlrs.hp > 0 and mlrs.flat(at) <= Rules.SUPPLY_RIDE:
			return mlrs
	return null


func near_base(slot: int, at: Vector3) -> bool:
	return Vector2(at.x - (Rules.BASE_X if slot == 0 else -Rules.BASE_X), at.z).length() <= Rules.SUPPLY_BASE


# Both players walk in once both machines are ready. A bot always is, and does not mind if this is cut short.
func tick_stage(delta: float) -> void:
	var seats := Simulated.find_all(Commander)
	if stage == Stage.SEATS and seats.size() == 2:
		stage = Stage.OPENING
	if stage == Stage.OPENING or stage == Stage.CLOSING:
		late += delta
		var here := true
		var hurry := true
		for commander: Commander in seats:
			here = here and (commander.here or commander.bot_of != 0)
			hurry = hurry and (commander.hurry or commander.bot_of != 0)
		if here or late > Rules.LATE:
			stage_age += delta
		if hurry or seats.size() < 2 or stage_age >= (Rules.OPENING if stage == Stage.OPENING else Rules.CLOSING):
			stage_age = 0.0
			for commander: Commander in seats:
				commander.hurry = false
			if stage == Stage.CLOSING:
				Match.finish()
			else:
				stage = Stage.PLAY
	for commander: Commander in seats:
		commander.away = stage == Stage.OPENING or stage == Stage.CLOSING


# The match is decided. The heart of the loser stops, and both watch them die. Nobody dies of a draw.
func close() -> void:
	if winner == DRAW:
		Match.finish()
		return
	stage = Stage.CLOSING
	stage_age = 0.0
	late = 0.0
	for commander: Commander in Simulated.find_all(Commander):
		commander.hurry = false
		# Whoever is out in a unit comes back to their own head first. It starts once both have said that they are there.
		commander.here = false
		commander.away = true
		if commander.mode != Commander.Mode.TABLE and commander.mode != Commander.Mode.LEAVING:
			commander.change_mode(Commander.Mode.LEAVING)
		for heart: Heart in Simulated.find_all(Heart):
			if heart.slot == commander.slot and winner != (commander.owner_id if commander.bot_of == 0 else BOT):
				heart.hp = 0


func tick_resign() -> void:
	if winner != 0 or Simulated.find_all(Commander).size() < 2:
		return
	for commander: Commander in Simulated.find_all(Commander):
		if not commander.gave_up:
			continue
		for other: Commander in Simulated.find_all(Commander):
			if other != commander:
				winner = other.owner_id if other.bot_of == 0 else BOT
		resigned = true
		close()
		return


func tick_hearts(delta: float) -> void:
	if winner != 0:
		return
	for heart: Heart in Simulated.find_all(Heart):
		if heart.glass_hp <= 0 and heart.hp > 0:
			heart.bleed += delta
			while heart.bleed >= Rules.HEART_BLEED and heart.hp > 0:
				heart.bleed -= Rules.HEART_BLEED
				heart.hp -= 1
		if heart.hp > 0:
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.slot != heart.slot:
				winner = commander.owner_id if commander.bot_of == 0 else BOT
		close()
		return


func tick_clock(delta: float) -> void:
	if winner != 0 or stage != Stage.PLAY or Simulated.find_all(Commander).size() < 2:
		return
	time_left -= delta
	if time_left > 0.0:
		return
	var most := -1
	winner = DRAW
	for commander: Commander in Simulated.find_all(Commander):
		var left := 0
		for heart: Heart in Simulated.find_all(Heart):
			if heart.slot == commander.slot:
				left = heart.hp + heart.glass_hp
		if left == most:
			winner = DRAW
		elif left > most:
			most = left
			winner = commander.owner_id if commander.bot_of == 0 else BOT
	close()


# Ends the match soon, to test how that goes.
func debug_clock(sender: int, left: float) -> void:
	if sender == host_player:
		time_left = left


# Lets a bot play the host's own seat too, for matches of bot against bot.
func debug_play(sender: int, stray: float) -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if sender == host_player and commander.owner_id == sender:
			commander.bot_of = sender
			commander.bot_stray = stray


func debug_kill(sender: int, soldier: Soldier) -> void:
	if sender != host_player:
		return
	if soldier == null:
		return
	soldier.apply_hurt(99)


func debug_clear_trees(sender: int, at: Vector3, reach: float) -> void:
	if sender != host_player:
		return
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if Vector2(tree.position.x - at.x, tree.position.z - at.z).length() < reach:
			tree.queue_free()


func debug_kill_workers(sender: int) -> void:
	if sender != host_player:
		return
	for worker: Worker in Simulated.find_all(Worker):
		worker.hp = 0


func debug_hurt_heart(sender: int, heart: Heart, amount: int) -> void:
	if sender != host_player:
		return
	if heart == null:
		return
	heart.hurt(amount, heart.position + Vector3(signf(-heart.position.x) * Rules.HEART_HALF.x, randf_range(4.0, 24.0), randf_range(-10.0, 10.0)))


func debug_teleport(sender: int, soldier: Soldier, at: Vector3) -> void:
	if sender != host_player:
		return
	if soldier == null:
		return
	soldier.position = at
	Simulated.snap(soldier)


func debug_tough(sender: int, soldier: Soldier) -> void:
	if sender != host_player or soldier == null:
		return
	soldier.hp = 9999
	soldier.helmet = true


func debug_put(sender: int, worker: Worker, at: Vector3) -> void:
	if sender != host_player or worker == null:
		return
	worker.position = at
	Simulated.snap(worker)


func debug_break_machine(sender: int, machine: Machine) -> void:
	if sender != host_player:
		return
	if machine == null:
		return
	machine.hp = 0


func debug_spawn_soldier(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	spawn_soldier(slot, spawned_soldiers, false)


func debug_spawn_humvee(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	spawn_humvee(slot, spawned_humvees, false)


func debug_plant_bridge(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.built():
			return
	var bridge := bridge_scene.instantiate() as Bridge
	bridge.slot = slot
	bridge.hp = Rules.BRIDGE_HP
	bridge.metal = Rules.BRIDGE_COST
	bridge.position = Vector3(0.0, 0.0, 0.0)
	add_sibling(bridge)


# Leaves no metal in the ground within this reach.
func debug_dry(sender: int, at: Vector3, reach: float) -> void:
	if sender != host_player:
		return
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.distance_to(at) <= reach:
			deposit.remaining = 0


# Pipe tests can empty the own bank before a patch. Put metal back on one deposit of that side.
func debug_fill_ore(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	for deposit: Deposit in Simulated.find_all(Deposit):
		var own := deposit.position.x >= 0.0 if slot == 0 else deposit.position.x < 0.0
		if own:
			for rules: Rules in Simulated.find_all(Rules):
				deposit.remaining = rules.deposit_metal(deposit.position)
			return


# Forges that need no operator, for tests of other things.
func debug_self_run(sender: int, on: bool) -> void:
	if sender == host_player:
		self_run = on


func debug_quick(sender: int, seconds: float) -> void:
	if sender != host_player:
		return
	for commander: Commander in Simulated.find_all(Commander):
		commander.hear_sec = seconds


func debug_dig(sender: int, slot: int, from: Vector3, to: Vector3) -> void:
	if sender != host_player:
		return
	var facing := trench_facing(from, to)
	for spot in trench_run(slot, from, to):
		var trench := trench_scene.instantiate() as Trench
		trench.slot = slot
		trench.metal = Rules.TRENCH_COST
		trench.facing = facing
		trench.quaternion = Quaternion(Vector3.UP, atan2(-facing.y, facing.x))
		trench.position = spot
		add_sibling(trench)


# A finished pipe from this z of the river.
func debug_plant_pipe(sender: int, slot: int, z: float) -> void:
	if sender != host_player:
		return
	plan_pipe(slot, plan_spot(slot, "P", Vector3(Rules.river_x(z) + (4.0 if slot == 0 else -4.0), 0.0, z)))
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot:
			pipe.add_metal(Rules.PIPE_COST)


# A pipe with only this much metal in it so far.
func debug_lay_pipe(sender: int, slot: int, metal: int) -> void:
	if sender != host_player:
		return
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot:
			pipe.metal = 0
			pipe.add_metal(metal)


# Takes health off every soldier, worker and vehicle of one side.
func debug_hurt_units(sender: int, slot: int, foot: int, vehicle: int) -> void:
	if sender != host_player:
		return
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			soldier.hp -= foot
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == slot:
			worker.hp -= foot
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.slot == slot:
			humvee.hp -= vehicle


func debug_break_bridges(sender: int) -> void:
	if sender != host_player:
		return
	for bridge: Bridge in Simulated.find_all(Bridge):
		bridge.hurt(1000)


func debug_hurt_pipe(sender: int, slot: int, amount: int) -> void:
	if sender != host_player:
		return
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot:
			pipe.hurt(amount, pipe.line[pipe.line.size() / 2])


func debug_plant_mlrs(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	if built_mlrs(slot) != null:
		return
	var mlrs := mlrs_scene.instantiate() as Mlrs
	mlrs.side = slot
	mlrs.quaternion = Quaternion(Vector3.UP, PI * (0.5 if slot == 0 else -0.5))
	mlrs.metal = Rules.MLRS_COST
	var x := Rules.BASE_X - 30.0
	mlrs.position = Vector3(x if slot == 0 else -x, 0.0, -12.0)
	add_sibling(mlrs)


func debug_fire_mlrs(sender: int, slot: int, at: Vector3) -> void:
	if sender != host_player:
		return
	launch_rocket(slot, at, true)


func debug_store(sender: int, slot: int, metal: int, oil: int) -> void:
	if sender != host_player:
		return
	store(slot, metal, oil)


# Sets the arms of a side and fills its guns.
func debug_arm(sender: int, slot: int, amount: int) -> void:
	if sender != host_player:
		return
	arms_bank[slot] = amount
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			soldier.rounds = Rules.ROUNDS
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot:
			mlrs.stocked = true
			mlrs.arms = mini(amount, mlrs.hold())


# Puts a vehicle here with this much fuel.
func debug_ride(sender: int, humvee: Humvee, at: Vector3, tank: float) -> void:
	if sender != host_player or humvee == null:
		return
	humvee.position = at
	humvee.tank = tank
	Simulated.snap(humvee)


func debug_seat(sender: int, humvee: Humvee, soldier: Soldier) -> void:
	if sender == host_player and humvee != null and soldier != null:
		humvee.take(soldier)


func debug_empty(sender: int, soldier: Soldier) -> void:
	if sender != host_player or soldier == null:
		return
	soldier.rounds = 0
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee == soldier.ride:
			# Or it would load up from the crate at once.
			humvee.arms = 0


# A table without hills, for tests that measure in straight lines.
func debug_level(sender: int) -> void:
	if sender != host_player:
		return
	for rules: Rules in Simulated.find_all(Rules):
		rules.ground_seed = 0
	for tree: BoardTree in Simulated.find_all(BoardTree):
		tree.position = Vector3(tree.position.x, 0.0, tree.position.z)
	for deposit: Deposit in Simulated.find_all(Deposit):
		deposit.position = Vector3(deposit.position.x, 0.0, deposit.position.z)


func debug_order(sender: int, slot: int, kind: String) -> void:
	if sender != host_player:
		return
	enqueue(slot, kind)


# Seconds since sunrise. 40 is noon, and the lamp sets at 80.
func debug_set_hour(sender: int, hour: float) -> void:
	if sender != host_player:
		return
	for air: Air in Simulated.find_all(Air):
		air.start_hour(hour)


# Sets the cloud and fog of every cell within reach of a spot. 1 of either hides.
func debug_set_air(sender: int, at: Vector3, reach: float, cloud: float, fog: float) -> void:
	if sender != host_player:
		return
	for air: Air in Simulated.find_all(Air):
		air.set_near(at, reach, cloud, fog)
