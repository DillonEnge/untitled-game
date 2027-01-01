extends "res://tests/harness.gd"

# Plays the river: blocked without a bridge, crossed over a planned and built one, blocked again once it is shot down.
# How far from the middle of the river the last walk was with the key still held, so a soldier sinking in and snapping back is caught.
var pushed := 0.0
# The bridge goes where the river runs at its steepest slant.
const AT := 90.0


func _run() -> void:
	if not await _boot():
		return
	var bank := Rules.RIVER_HX + 0.3
	var left := Simulated.find_all(Deposit).filter(func(d: Deposit) -> bool: return d.position.x > bank).size()
	_check(left == Rules.DEPOSIT_COUNT / 2, "each bank has half of the metal")
	await _place(KEY_B, Vector3(0.0, 0.0, 70.0))
	await _place(KEY_B, Vector3(0.0, 0.0, AT))
	_check(_bridges().size() == 1, "a side has one plan at a time")
	if _bridges().is_empty():
		quit(1)
		return
	var bridge: Bridge = _bridges()[0]
	_check(absf(bridge.position.z - AT) < 0.5 and absf(Rules.bank(bridge.position)) < 0.01, "pressing B again moves the plan")
	var soldier: Soldier = Simulated.find_all(Soldier)[0]
	_point_at(soldier.global_position)
	await _press(KEY_E)
	await _land()
	soldier = me.possessed
	if soldier == null:
		_check(false, "a soldier is possessed")
		quit(1)
		return
	for z: float in [AT, 0.0, 30.0, -Rules.TABLE_HZ + 0.4, Rules.TABLE_HZ - 0.4]:
		_clear()
		await _walk_from(soldier, _by(8.0, z), 90)
		_check(minf(Rules.bank(soldier.position), pushed) >= bank - 0.01, "the oil stops a soldier at z %.0f" % z)
	var ore: Deposit = null
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.x > bank and (ore == null or deposit.remaining > ore.remaining):
			ore = deposit
	for i in Rules.BRIDGE_COST:
		_check(not bridge.built(), "the bridge is unfinished with %d metal" % bridge.metal)
		for deposit: Deposit in Simulated.find_all(Deposit):
			if deposit.position.x > bank and deposit.remaining > 0:
				ore = deposit
		_clear()
		await _teleport(soldier, ore.position + Vector3(1.0, 0.05, 0.0))
		await _press(KEY_F)
		await _teleport(soldier, _by(6.0, AT))
		await _press(KEY_R)
	_check(bridge.built() and me.carry_metal == 0, "carried metal finishes the bridge")
	_clear()
	await _walk_from(soldier, _by(8.0, AT), 200)
	_clear()
	_check(Rules.bank(soldier.position) < -bank, "a soldier walks over the finished bridge")
	await _walk_from(soldier, _by(8.0, AT - 20.0), 90)
	_check(Rules.bank(soldier.position) >= bank - 0.01, "the oil still blocks away from the bridge")
	await _teleport(soldier, _by(1.0, AT))
	_check(absf(soldier.position.x - bridge.position.x - 1.0) < 0.1, "a soldier can stand on the bridge")
	_check(absf(soldier.position.y - bridge.position.y - Rules.BRIDGE_TOP) < 0.02, "and stands on its planks, %.2f m up" % (soldier.position.y - bridge.position.y))
	_key(KEY_A, true)
	await _ticks(60)
	_key(KEY_A, false)
	_check(absf(soldier.position.z - bridge.position.z) < Rules.RAIL.z, "the rails keep a soldier on the bridge")
	var other: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s != soldier:
			other = s
	_clear()
	await _teleport(other, _by(-1.0, AT))
	await _teleport(soldier, _by(10.0, AT - 10.0))
	_look_at(bridge.position + Vector3(3.0, 0.1, 0.0))
	_mouse(true)
	# Its deck is thin, and rounds drift.
	await _until(func() -> bool: return bridge.hp < Rules.BRIDGE_HP, 5.0)
	_check(is_instance_valid(bridge) and bridge.hp < Rules.BRIDGE_HP, "shots damage the bridge")
	var deadline := Time.get_ticks_msec() + 30000
	while not _bridges().is_empty() and Time.get_ticks_msec() < deadline:
		# More rounds than one soldier carries.
		Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_CAP])
		_clear()
		await _ticks(10)
	_mouse(false)
	await _ticks(6)
	_check(_bridges().is_empty(), "enough shots bring the bridge down")
	_check(absf(Rules.bank(other.position)) >= bank - 0.01, "a soldier on a falling bridge ends up on a bank")
	await _walk_from(soldier, _by(8.0, AT), 90)
	_check(Rules.bank(soldier.position) >= bank - 0.01, "the oil blocks again without the bridge")
	_finish("BRIDGE")


func _bridges() -> Array:
	return Simulated.find_all(Bridge)


# This far from the middle of the river.
func _by(off: float, z: float) -> Vector3:
	return Vector3(Rules.river_x(z) + off, 0.05, z)


# Walks toward the enemy side for a while.
func _walk_from(soldier: Soldier, at: Vector3, ticks: int) -> void:
	await _teleport(soldier, at)
	current_scene.get_node("MacroRig").set("_yaw", PI * 0.5)
	_key(KEY_W, true)
	await _ticks(ticks * 2)
	pushed = Rules.bank(soldier.position)
	_key(KEY_W, false)
	await _ticks(4)


# Fog would cut the signal and throw the player out of the soldier.
func _clear() -> void:
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
