class_name MatchDirector
extends SimulatedIdentity

@export var commander_scene: PackedScene
@export var head_scene: PackedScene
@export var soldier_scene: PackedScene
@export var deposit_scene: PackedScene
@export var river_scene: PackedScene
@export var machine_scene: PackedScene
@export var heart_scene: PackedScene
@export var dome_scene: PackedScene
@export var bridge_scene: PackedScene
@export var pipe_scene: PackedScene
@export var building_scene: PackedScene
@export var tree_scene: PackedScene
@export var cloud_scene: PackedScene
@export var trench_scene: PackedScene
@export var mortar_scene: PackedScene
@export var shell_scene: PackedScene
@export var worker_scene: PackedScene

var host_player := 0
var has_host := false
var metal_bank: Dictionary[int, int] = {}
var oil_bank: Dictionary[int, int] = {}
var fuel_bank: Dictionary[int, int] = {}
var gen_left: Dictionary[int, float] = {}
var solid_only: Dictionary[int, bool] = {}
# Front of the string is the unit now building. W worker, S soldier.
var forge_queue: Dictionary[int, String] = {}
static var winner := 0
var spawned_soldiers := 0
var spawned_workers := 0


func _ready() -> void:
	Simulated.match_result(winner)
	Simulated.on(Simulated.player_joined, _join)
	Simulated.on(tick, _tick)
	Simulated.command(debug_kill).with_sender()
	Simulated.command(debug_hurt_heart).with_sender()
	Simulated.command(debug_set_weather).with_sender()
	Simulated.command(debug_place_cloud).with_sender()
	Simulated.command(debug_teleport).with_sender()
	Simulated.command(debug_break_machine).with_sender()
	Simulated.command(debug_spawn_soldier).with_sender()
	Simulated.command(debug_plant_mortar).with_sender()
	Simulated.command(debug_fire_mortar).with_sender()
	Simulated.command(debug_store).with_sender()
	Simulated.command(debug_order).with_sender()
	Simulated.command(debug_fill_ore).with_sender()


func _join(player: int) -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.owner_id == player:
			return
	ensure_board()
	if not has_host:
		host_player = player
		has_host = true
	# Take the free side: a player who left gives theirs up.
	var slot := 0
	for commander: Commander in Simulated.find_all(Commander):
		if commander.slot == 0:
			slot = 1
	var commander := commander_scene.instantiate() as Commander
	commander.slot = slot
	commander.position = Vector3(Rules.BASE_X if slot == 0 else -Rules.BASE_X, 0.0, 0.0)
	commander.give_ownership(player)
	add_sibling(commander)
	var head := head_scene.instantiate() as FocusHead
	head.slot = slot
	head.position = FocusHead.seat(slot)
	add_sibling(head)
	if gen_left.get(slot, 0.0) == 0.0:
		metal_bank[slot] = 0
		oil_bank[slot] = 0
		fuel_bank[slot] = 0
		gen_left[slot] = Rules.GEN_BOTH
		solid_only[slot] = false
		forge_queue[slot] = ""
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			return
	for i in range(Rules.START_SOLDIERS):
		spawn_soldier(slot, i)


func _tick(delta: float) -> void:
	ensure_board()
	tick_weather(delta)
	tick_mortars(delta)
	tick_deaths()
	tick_bridges()
	tick_pipes(delta)
	tick_requests()
	tick_generation(delta)
	tick_hearts()


func ensure_board() -> void:
	for rules: Rules in Simulated.find_all(Rules):
		if rules.setup_done:
			return
		rules.setup_done = true
		rules.weather_left = Rules.CLEAR_SEC
	spawn_buildings()
	spawn_trees()
	spawn_trenches()
	spawn_clouds()
	spawn_smoke()
	spawn_deposits()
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
	forge.position = Vector3(x, 0.0, -5.0)
	add_sibling(forge)
	var still := machine_scene.instantiate() as Machine
	still.slot = slot
	still.kind = 1
	still.hp = Rules.MACHINE_HP
	still.position = Vector3(x, 0.0, 5.0)
	add_sibling(still)
	var heart := heart_scene.instantiate() as Heart
	heart.slot = slot
	heart.hp = Rules.HEART_HP
	heart.position = Vector3(x, 0.0, 0.0)
	add_sibling(heart)
	var dome := dome_scene.instantiate() as Dome
	dome.slot = slot
	dome.ammo = Rules.DOME_AMMO
	dome.position = Vector3(x + (-5.0 if slot == 0 else 5.0), 0.0, 0.0)
	add_sibling(dome)


# Three on each bank, mirrored through the middle so neither side gets better cover.
func spawn_buildings() -> void:
	var spots: Array[Vector3] = [
		Vector3(28.0, 0.0, 40.0), Vector3(28.0, 0.0, -40.0), Vector3(52.0, 0.0, 34.0),
		Vector3(-28.0, 0.0, -40.0), Vector3(-28.0, 0.0, 40.0), Vector3(-52.0, 0.0, -34.0),
	]
	for spot in spots:
		var building := building_scene.instantiate() as Building
		building.position = spot
		add_sibling(building)


# Four trees a side, mirrored, clear of the river, buildings, trenches and bases.
func spawn_trees() -> void:
	var spots: Array[Vector3] = [
		Vector3(22.0, 0.0, 26.0), Vector3(22.0, 0.0, -26.0), Vector3(64.0, 0.0, 28.0), Vector3(64.0, 0.0, -28.0),
		Vector3(-22.0, 0.0, -26.0), Vector3(-22.0, 0.0, 26.0), Vector3(-64.0, 0.0, -28.0), Vector3(-64.0, 0.0, 28.0),
	]
	for spot in spots:
		var tree := tree_scene.instantiate() as BoardTree
		tree.position = spot
		add_sibling(tree)


# Two low banks on each side, mirrored, clear of the river and the buildings.
func spawn_trenches() -> void:
	var spots: Array[Vector3] = [
		Vector3(40.0, 0.0, 18.0), Vector3(40.0, 0.0, -18.0),
		Vector3(-40.0, 0.0, -18.0), Vector3(-40.0, 0.0, 18.0),
	]
	for spot in spots:
		var trench := trench_scene.instantiate() as Trench
		trench.position = spot
		add_sibling(trench)


func spawn_clouds() -> void:
	for i in Rules.RAIN_CLOUDS:
		var cloud := cloud_scene.instantiate() as Cloud
		cloud.half = Vector3(16.0, 1.4, 12.0)
		cloud.drift = 2.4
		cloud.position = Vector3(-70.0 + 20.0 * float(i), 11.0, -28.0 + 16.0 * float(i % 4))
		add_sibling(cloud)
	for i in Rules.FOG_CLOUDS:
		var cloud := cloud_scene.instantiate() as Cloud
		cloud.half = Vector3(22.0, 2.2, 18.0)
		cloud.drift = 0.0
		cloud.low = true
		cloud.position = Vector3(-60.0 + 24.0 * float(i), 2.2, 18.0 if i % 2 == 0 else -18.0)
		add_sibling(cloud)


func spawn_smoke() -> void:
	for slot in [0, 1]:
		var cloud := cloud_scene.instantiate() as Cloud
		cloud.smoke = true
		cloud.slot = slot
		cloud.drift = 0.0
		# Narrower than the spawn line, so a soldier in front of the base can still see its head.
		cloud.half = Vector3(9.0, 3.5, 12.0)
		cloud.position = Vector3(Rules.BASE_X if slot == 0 else -Rules.BASE_X, 4.0, 0.0)
		add_sibling(cloud)


func spawn_deposits() -> void:
	# A quarter favors each side and half lines the middle, on both banks of the river.
	# Each deposit has its own lane, so none overlap each other, the river or a base.
	var span := Rules.TABLE_HZ * 0.8
	for i in Rules.DEPOSIT_COUNT:
		var x := randf_range(9.0, 21.0)
		var lane := i - 2
		var width := span * 0.5
		if i < 2 or i >= 6:
			x = randf_range(30.0, 48.0)
			lane = i % 2
			width = span
		if i < 2 or (i >= 2 and i < 6 and i % 2 == 0):
			x = -x
		var deposit := deposit_scene.instantiate() as Deposit
		deposit.deposit_id = i
		deposit.remaining = Rules.DEPOSIT_METAL
		var z := -span + width * (float(lane) + randf_range(0.2, 0.8))
		# A deposit inside a building could not be mined. Slide it out along the table.
		for building: Building in Simulated.find_all(Building):
			if absf(x - building.position.x) < 5.0 and absf(z - building.position.z) < 4.0:
				z = building.position.z + (5.0 if z >= building.position.z else -5.0)
		for tree: BoardTree in Simulated.find_all(BoardTree):
			if absf(x - tree.position.x) < 3.0 and absf(z - tree.position.z) < 3.0:
				z = tree.position.z + (4.0 if z >= tree.position.z else -4.0)
		deposit.position = Vector3(x, 0.0, z)
		add_sibling(deposit)


func enqueue(slot: int, kind: String) -> void:
	if kind != "W" and kind != "S":
		return
	forge_queue[slot] = str(forge_queue.get(slot, "")) + kind


func spawn_worker(slot: int, index: int) -> void:
	var worker := worker_scene.instantiate() as Worker
	# Soldiers already stand on the BASE_X - 10 rank. A worker spawned there can jam against one.
	var x := Rules.BASE_X - 14.0
	if slot == 1:
		x = -x
	var z := 5.0 + 4.0 * float((index / 2) % 5)
	if index % 2 == 0:
		z = -z
	worker.position = Vector3(x, 0.05, z)
	worker.team_slot = slot
	worker.hp = Rules.SOLDIER_HP
	add_sibling(worker)
	spawned_workers += 1


func spawn_soldier(slot: int, index: int) -> void:
	var soldier := soldier_scene.instantiate() as Soldier
	# In front of the base, alternating sides of the dome, always on the table.
	var x := Rules.BASE_X - 10.0
	if slot == 1:
		x = -x
	var z := 5.0 + 4.0 * float((index / 2) % 5)
	if index % 2 == 0:
		z = -z
	soldier.position = Vector3(x, 0.05, z)
	soldier.team_slot = slot
	soldier.hp = Rules.SOLDIER_HP
	add_sibling(soldier)
	spawned_soldiers += 1


func store(slot: int, metal: int, oil: int) -> void:
	metal_bank[slot] = metal_bank.get(slot, 0) + metal
	oil_bank[slot] = oil_bank.get(slot, 0) + oil


func tick_requests() -> void:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.want_deliver:
			store(commander.slot, commander.carry_metal, commander.carry_oil)
			commander.carry_metal = 0
			commander.carry_oil = 0
			commander.want_deliver = false
		if commander.want_plan:
			commander.want_plan = false
			plan_bridge(commander.slot, commander.focus.z)
		if commander.want_pipe:
			commander.want_pipe = false
			plan_pipe(commander.slot, commander.focus)
		if commander.want_mortar:
			commander.want_mortar = false
			if built_mortar(commander.slot) != null:
				fire_mortar(commander.slot, commander.focus)
			else:
				plan_mortar(commander.slot, commander.focus)


# One plan a side. It can be moved until the first metal goes in.
func plan_bridge(slot: int, z: float) -> void:
	z = clampf(z, -Rules.TABLE_HZ + Rules.BRIDGE_HZ, Rules.TABLE_HZ - Rules.BRIDGE_HZ)
	for building: Building in Simulated.find_all(Building):
		if absf(building.position.x) < Rules.RIVER_HX + 4.0 and absf(building.position.z - z) < Rules.BRIDGE_HZ + 3.0:
			return
	var plan: Bridge = null
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.metal > 0 and absf(bridge.position.z - z) < Rules.BRIDGE_HZ * 2.0:
			return
		if bridge.slot == slot and not bridge.built():
			plan = bridge
	if plan != null:
		if plan.metal == 0:
			plan.position = Vector3(0.0, 0.0, z)
		return
	var bridge := bridge_scene.instantiate() as Bridge
	bridge.slot = slot
	bridge.hp = Rules.BRIDGE_HP
	bridge.position = Vector3(0.0, 0.0, z)
	add_sibling(bridge)


# One surface pipe a side, from this bank of the river to the base. Movable until the first metal.
func plan_pipe(slot: int, at: Vector3) -> void:
	var bank := Rules.RIVER_HX + 1.0
	if slot == 0 and at.x < bank:
		return
	if slot == 1 and at.x > -bank:
		return
	var z := clampf(at.z, -Rules.TABLE_HZ + 1.0, Rules.TABLE_HZ - 1.0)
	if pipe_blocked(slot, z):
		return
	var plan: Pipe = null
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot:
			plan = pipe
	if plan != null:
		if plan.metal == 0:
			plan.position = Vector3(pipe_mid(slot), 0.0, z)
		return
	var pipe := pipe_scene.instantiate() as Pipe
	pipe.slot = slot
	pipe.hp = Rules.PIPE_HP
	pipe.flow_left = Rules.PIPE_FLOW
	pipe.position = Vector3(pipe_mid(slot), 0.0, z)
	add_sibling(pipe)


func pipe_mid(slot: int) -> float:
	var mid := (Rules.RIVER_HX + Rules.BASE_X) * 0.5
	return mid if slot == 0 else -mid


func pipe_blocked(slot: int, z: float) -> bool:
	var inner := Rules.RIVER_HX if slot == 0 else -Rules.BASE_X
	var outer := Rules.BASE_X if slot == 0 else -Rules.RIVER_HX
	for building: Building in Simulated.find_all(Building):
		if building.position.x >= inner - 4.0 and building.position.x <= outer + 4.0 and absf(building.position.z - z) < 3.0 + Rules.PIPE_HZ:
			return true
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if tree.position.x >= inner - 1.6 and tree.position.x <= outer + 1.6 and absf(tree.position.z - z) < 1.6 + Rules.PIPE_HZ:
			return true
	return false


# One mortar a side, on this bank. Movable until the first metal.
func plan_mortar(slot: int, at: Vector3) -> void:
	var bank := Rules.RIVER_HX + 1.0
	if slot == 0 and at.x < bank:
		return
	if slot == 1 and at.x > -bank:
		return
	var x := clampf(at.x, -Rules.TABLE_HX + 2.0, Rules.TABLE_HX - 2.0)
	var z := clampf(at.z, -Rules.TABLE_HZ + 2.0, Rules.TABLE_HZ - 2.0)
	if mortar_blocked(Vector3(x, 0.0, z)):
		return
	var plan: Mortar = null
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot == slot:
			plan = mortar
	if plan != null:
		if plan.metal == 0:
			plan.position = Vector3(x, 0.0, z)
		return
	var mortar := mortar_scene.instantiate() as Mortar
	mortar.slot = slot
	mortar.hp = Rules.MORTAR_HP
	mortar.position = Vector3(x, 0.0, z)
	add_sibling(mortar)


func mortar_blocked(at: Vector3) -> bool:
	for building: Building in Simulated.find_all(Building):
		if absf(at.x - building.position.x) < 5.0 and absf(at.z - building.position.z) < 4.0:
			return true
	for tree: BoardTree in Simulated.find_all(BoardTree):
		if absf(at.x - tree.position.x) < 2.4 and absf(at.z - tree.position.z) < 2.4:
			return true
	return false


func built_mortar(slot: int) -> Mortar:
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.slot == slot and mortar.built():
			return mortar
	return null


func fire_mortar(slot: int, at: Vector3) -> void:
	launch_shell(slot, at, false)


func launch_shell(slot: int, at: Vector3, exact: bool) -> void:
	var mortar := built_mortar(slot)
	if mortar == null:
		return
	launch_from(mortar, at, exact)


func launch_from(mortar: Mortar, at: Vector3, exact: bool) -> void:
	if mortar.wait > 0.0:
		return
	if not exact and not mortar.crewed():
		return
	mortar.wait = Rules.MORTAR_RELOAD
	var land := Vector3(at.x, 0.4, at.z)
	if not exact:
		land.x = clampf(land.x + randf_range(-Rules.MORTAR_SCATTER, Rules.MORTAR_SCATTER), -Rules.TABLE_HX + 0.5, Rules.TABLE_HX - 0.5)
		land.z = clampf(land.z + randf_range(-Rules.MORTAR_SCATTER, Rules.MORTAR_SCATTER), -Rules.TABLE_HZ + 0.5, Rules.TABLE_HZ - 0.5)
	var shell := shell_scene.instantiate() as Shell
	shell.slot = mortar.slot
	shell.start = mortar.position + Vector3(0.0, 2.2, 0.0)
	shell.target = land
	shell.flight = maxf(0.4, shell.start.distance_to(shell.target) / Rules.SHELL_SPEED)
	shell.position = shell.start
	add_sibling(shell)


func tick_mortars(delta: float) -> void:
	for mortar: Mortar in Simulated.find_all(Mortar):
		if mortar.hp <= 0:
			mortar.queue_free()
			continue
		mortar.wait = maxf(0.0, mortar.wait - delta)


func tick_weather(delta: float) -> void:
	for rules: Rules in Simulated.find_all(Rules):
		rules.weather_left -= delta
		if rules.weather_left > 0.0:
			continue
		match rules.weather:
			Rules.Weather.CLEAR:
				rules.change_weather(Rules.Weather.RAIN)
			Rules.Weather.RAIN:
				rules.change_weather(Rules.Weather.FOG)
			Rules.Weather.FOG:
				rules.change_weather(Rules.Weather.CLEAR)


func tick_deaths() -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.hp > 0:
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.possessed == soldier:
				commander.lose_body()
		soldier.queue_free()
	for worker: Worker in Simulated.find_all(Worker):
		if worker.hp <= 0:
			worker.queue_free()


func tick_bridges() -> void:
	for bridge: Bridge in Simulated.find_all(Bridge):
		if bridge.hp <= 0:
			bridge.queue_free()


func tick_pipes(delta: float) -> void:
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.hp <= 0:
			pipe.queue_free()
			continue
		if not pipe.flowing():
			continue
		pipe.flow_left -= delta
		if pipe.flow_left > 0.0:
			continue
		store(pipe.slot, 0, 1)
		pipe.flow_left = Rules.PIPE_FLOW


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


func tick_generation(delta: float) -> void:
	for slot in gen_left.keys():
		var queued: String = str(forge_queue.get(slot, ""))
		if queued == "":
			continue
		if not machines_up(slot):
			continue
		var metal: int = metal_bank.get(slot, 0)
		if metal < Rules.UNIT_METAL:
			continue
		var oil: int = oil_bank.get(slot, 0)
		var fuel: int = fuel_bank.get(slot, 0)
		if oil > 0 and fuel <= 0:
			oil_bank[slot] = oil - 1
			fuel_bank[slot] = fuel + 1
			fuel = fuel_bank[slot]
		var both: bool = fuel > 0
		solid_only[slot] = not both
		var need := Rules.GEN_BOTH if both else Rules.GEN_SOLID
		var left: float = gen_left.get(slot, need)
		gen_left[slot] = left - delta
		if gen_left[slot] > 0.0:
			continue
		metal_bank[slot] = metal - Rules.UNIT_METAL
		if both:
			fuel_bank[slot] = fuel - 1
		if queued.substr(0, 1) == "W":
			spawn_worker(slot, spawned_workers)
		else:
			spawn_soldier(slot, spawned_soldiers)
		forge_queue[slot] = queued.substr(1)
		gen_left[slot] = need


func tick_hearts() -> void:
	if winner != 0:
		return
	for heart: Heart in Simulated.find_all(Heart):
		if heart.hp > 0:
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.slot != heart.slot:
				winner = commander.owner_id
		Match.finish()
		return


func debug_kill(sender: int, soldier: Soldier) -> void:
	if sender != host_player:
		return
	if soldier == null:
		return
	soldier.apply_hurt(99)


func debug_hurt_heart(sender: int, heart: Heart, amount: int) -> void:
	if sender != host_player:
		return
	if heart == null:
		return
	heart.hurt(amount)


func debug_teleport(sender: int, soldier: Soldier, at: Vector3) -> void:
	if sender != host_player:
		return
	if soldier == null:
		return
	soldier.position = at
	Simulated.snap(soldier)


func debug_break_machine(sender: int, machine: Machine) -> void:
	if sender != host_player:
		return
	if machine == null:
		return
	machine.hp = 0


func debug_spawn_soldier(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	spawn_soldier(slot, spawned_soldiers)


# Pipe tests can empty the own bank before a patch. Put metal back on one deposit of that side.
func debug_fill_ore(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	for deposit: Deposit in Simulated.find_all(Deposit):
		var own := deposit.position.x >= 0.0 if slot == 0 else deposit.position.x < 0.0
		if own:
			deposit.remaining = Rules.DEPOSIT_METAL
			return


func debug_plant_mortar(sender: int, slot: int) -> void:
	if sender != host_player:
		return
	if built_mortar(slot) != null:
		return
	var mortar := mortar_scene.instantiate() as Mortar
	mortar.slot = slot
	mortar.hp = Rules.MORTAR_HP
	mortar.metal = Rules.MORTAR_COST
	var x := Rules.BASE_X - 8.0
	mortar.position = Vector3(x if slot == 0 else -x, 0.0, -12.0)
	add_sibling(mortar)


func debug_fire_mortar(sender: int, slot: int, at: Vector3) -> void:
	if sender != host_player:
		return
	launch_shell(slot, at, true)


func debug_store(sender: int, slot: int, metal: int, oil: int) -> void:
	if sender != host_player:
		return
	store(slot, metal, oil)


func debug_order(sender: int, slot: int, kind: String) -> void:
	if sender != host_player:
		return
	enqueue(slot, kind)


func debug_set_weather(sender: int, weather: Rules.Weather) -> void:
	if sender != host_player:
		return
	for rules: Rules in Simulated.find_all(Rules):
		rules.change_weather(weather)


func debug_place_cloud(sender: int, cloud: Cloud, at: Vector3) -> void:
	if sender != host_player or cloud == null:
		return
	cloud.drift = 0.0
	cloud.position = at
	Simulated.snap(cloud)
