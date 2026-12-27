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
@export var missile_scene: PackedScene

var host_player := 0
var has_host := false
var metal_bank: Dictionary[int, int] = {}
var oil_bank: Dictionary[int, int] = {}
var fuel_bank: Dictionary[int, int] = {}
var gen_left: Dictionary[int, float] = {}
var solid_only: Dictionary[int, bool] = {}
static var winner := 0
var spawned_soldiers := 0


func _ready() -> void:
	Simulated.match_result(winner)
	Simulated.on(Simulated.player_joined, _join)
	Simulated.on(tick, _tick)
	Simulated.command(debug_kill).with_sender()
	Simulated.command(debug_hurt_heart).with_sender()
	Simulated.command(debug_set_weather).with_sender()
	Simulated.command(debug_teleport).with_sender()
	Simulated.command(debug_break_machine).with_sender()
	Simulated.command(debug_spawn_missile).with_sender()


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
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == slot:
			return
	for i in range(Rules.START_SOLDIERS):
		spawn_soldier(slot, i)


func _tick(delta: float) -> void:
	ensure_board()
	tick_weather(delta)
	tick_deaths()
	tick_requests()
	tick_generation(delta)
	tick_hearts()


func ensure_board() -> void:
	for rules: Rules in Simulated.find_all(Rules):
		if rules.setup_done:
			return
		rules.setup_done = true
		rules.weather_left = Rules.WEATHER_SEC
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


func spawn_deposits() -> void:
	# A quarter favors each side and half lines the middle, on both banks of the river.
	# Each deposit has its own lane, so none overlap each other, the river or a base.
	for i in Rules.DEPOSIT_COUNT:
		var x := randf_range(6.0, 14.0)
		var lane := i - 2
		var width := 13.0
		if i < 2 or i >= 6:
			x = randf_range(20.0, 32.0)
			lane = i % 2
			width = 26.0
		if i < 2 or (i >= 2 and i < 6 and i % 2 == 0):
			x = -x
		var deposit := deposit_scene.instantiate() as Deposit
		deposit.deposit_id = i
		deposit.remaining = 3
		deposit.position = Vector3(x, 0.0, -26.0 + width * (float(lane) + randf_range(0.2, 0.8)))
		add_sibling(deposit)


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


func spawn_missile(slot: int, at: Vector3) -> void:
	var missile := missile_scene.instantiate() as Missile
	missile.slot = slot
	missile.position = at
	add_sibling(missile)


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
		if commander.want_fire:
			spawn_missile(commander.slot, commander.fire_from)
			commander.want_fire = false


func tick_weather(delta: float) -> void:
	for rules: Rules in Simulated.find_all(Rules):
		rules.weather_left -= delta
		if rules.weather_left > 0.0:
			continue
		rules.weather = (rules.weather + 1) % 3
		rules.weather_left = Rules.WEATHER_SEC
		rules.weather_changes += 1


func tick_deaths() -> void:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.hp > 0:
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.possessed == soldier:
				commander.begin_spectator()
		soldier.queue_free()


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
		if not machines_up(slot):
			continue
		var metal: int = metal_bank.get(slot, 0)
		if metal <= 0:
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
		metal_bank[slot] = metal - 1
		if both:
			fuel_bank[slot] = fuel - 1
		spawn_soldier(slot, spawned_soldiers)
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


func debug_spawn_missile(sender: int, slot: int, at: Vector3) -> void:
	if sender != host_player:
		return
	spawn_missile(slot, at)


func debug_set_weather(sender: int, weather: int) -> void:
	if sender != host_player:
		return
	for rules: Rules in Simulated.find_all(Rules):
		rules.weather = clampi(weather, 0, 2)
		rules.weather_left = Rules.WEATHER_SEC
		rules.weather_changes += 1
