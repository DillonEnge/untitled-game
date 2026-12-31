extends Node3D

# What a forge and a still are doing, seen on the machines themselves.
# Forge: its fire flares, the hammer strikes sparks and the stacks smoke while it makes units or arms. Bars beside it are the metal
# in the bank, and rockets in the rack the arms. Somebody operates it at the terminal: a new order lights the lamp
# and the screen there, the operator types while the forge works, and the lamp blinks while orders wait for an operator. Still: color round the tank is the oil and round the drum the fuel. Its wheel turns
# and its column steams while oil burns. A damaged machine smokes black, and a dead one stands cold.

const INGOT := preload("res://assets/sculta/ingot.glb")
const CRATE := preload("res://assets/sculta/shell_crate.glb")
# The most bars and pairs of rockets shown. A pair stands for this many arms.
const BARS := 20
const CRATES := 10
const CRATE_ARMS := Rules.ARMS_CAP / CRATES
# A tank this full of oil shows full.
const OIL_FULL := 12.0 * Rules.CAN
# The bottom of each band of color in still.sculta.
const CRUDE_LOW := 1.25
const FUEL_LOW := 0.75
# The hammer falls this far, once in this many seconds.
const STROKE := 1.5
const BEAT := 1.1
# The terminal, on the side of the heart in front of the forge. Its operator stands at Rules.post().
const DESK := Vector3(5.2, 0.12, -5.4)
# How long an order that came in lights the lamp, in seconds.
const TOLD := 0.9
const AXLE := Vector3(0.4, 1.9, -3.7)

var _bars: Array[MultiMesh] = []
var _racks: Array[MultiMesh] = []
var _stacks: Array[CPUParticles3D] = []
var _soot: CPUParticles3D
var _sparks: CPUParticles3D
var _hammer: Node3D
var _fire: MeshInstance3D
var _crude: Node3D
var _fuel: Node3D
var _wheel: Node3D
var _screen: MeshInstance3D
var _lamp: MeshInstance3D
var _told := 0.0
var _orders := -1
var _typing := 0.0
var _beat := 0.0
var _turn := 0.0
var _heat := 0.0
var _oil_shown := 0.0
var _fuel_shown := 0.0
@onready var _machine := get_parent() as Machine


# Which machine this is comes from the match, after the node is ready.
func _set_up() -> void:
	var forge := _machine.kind == 0
	_soot = _plume(Vector3(0.0, 5.5, 0.0), Color(0.06, 0.055, 0.05), 1.5)
	if forge:
		var hall := _machine.get_node("Forge")
		_hammer = hall.find_child("hammer", true, false)
		_fire = hall.find_child("fire", true, false)
		_bars = _pile(INGOT, _places(BARS, Vector3(0.0, 0.12, 6.4), Vector3(1.9, 0.52, 0.95), 1.25))
		# On the side of the heart. The belt comes out on the other one.
		_racks = _pile(CRATE, _places(CRATES, Vector3(-7.2 if _machine.slot == 0 else 7.2, 0.12, -1.2), Vector3(2.0, 0.95, 2.7), 1.1))
		_stacks = [_plume(Vector3(-2.4, 8.8, 2.2), Color(0.52, 0.5, 0.48), 1.1), _plume(Vector3(2.6, 8.2, 2.4), Color(0.52, 0.5, 0.48), 0.9)]
		_sparks = _make_sparks()
		_add_terminal()
		# The piles came after the board view last colored this machine.
		_machine.remove_meta("paint")
	else:
		var still := _machine.get_node("Still")
		_crude = still.find_child("crude", true, false)
		_fuel = still.find_child("fuel", true, false)
		_wheel = still.find_child("wheel", true, false)
		_stacks = [_plume(Vector3(2.6, 8.6, 1.6), Color(0.85, 0.88, 0.9), 0.8)]


func _add_terminal() -> void:
	var side := Vector3(-1.0 if _machine.slot == 0 else 1.0, 1.0, 1.0)
	var desk := preload("res://assets/sculta/terminal.glb").instantiate() as Node3D
	desk.name = "Terminal"
	desk.position = DESK * side
	add_child(desk)
	_screen = desk.find_child("screen", true, false)
	_lamp = desk.find_child("tally", true, false)


# Two side by side, five deep, and then the next layer.
func _places(count: int, from: Vector3, gap: Vector3, size: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in count:
		var at := from + Vector3((i % 2 - 0.5) * gap.x, float(i / 10) * gap.y, float(i % 10 / 2 - 1) * gap.z)
		if gap.z > 2.0:
			# Rockets are long: two rows of them, stacked higher.
			at = from + Vector3((i % 2 - 0.5) * gap.x, float(i / 4) * gap.y, float(i % 4 / 2) * gap.z)
		out.append(Transform3D(Basis.from_scale(Vector3.ONE * size), at))
	return out


func _pile(model: PackedScene, places: Array[Transform3D]) -> Array[MultiMesh]:
	var made: Array[MultiMesh] = []
	var scene := model.instantiate()
	for part: MeshInstance3D in ([scene] if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = part.mesh
		many.instance_count = places.size()
		many.visible_instance_count = 0
		for i in places.size():
			many.set_instance_transform(i, places[i])
		var show := MultiMeshInstance3D.new()
		# The board view colors parts by name.
		show.name = part.name
		show.multimesh = many
		add_child(show)
		made.append(many)
	scene.free()
	return made


func _plume(at: Vector3, color: Color, size: float) -> CPUParticles3D:
	var puff := SphereMesh.new()
	puff.radius = 0.7 * size
	puff.height = 1.4 * size
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = WarView.smoke_paint()
	var plume := CPUParticles3D.new()
	plume.mesh = puff
	plume.amount = 12
	plume.lifetime = 4.0
	plume.direction = Vector3.UP
	plume.spread = 8.0
	plume.gravity = Vector3.ZERO
	plume.initial_velocity_min = 2.4
	plume.initial_velocity_max = 3.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.9))
	grow.max_value = 2.0
	plume.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.95))
	fade.set_color(1, Color(color.lightened(0.15), 0.0))
	plume.color_ramp = fade
	plume.emitting = false
	plume.position = at
	add_child(plume)
	return plume


func _make_sparks() -> CPUParticles3D:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.16
	bit.material = Fx._glow(Fx.hot(Color(1.0, 0.7, 0.25), 2.5))
	var sparks := CPUParticles3D.new()
	sparks.mesh = bit
	sparks.amount = 14
	sparks.lifetime = 0.6
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3(0.0, 0.8, -1.0)
	sparks.spread = 55.0
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 8.0
	sparks.emitting = false
	sparks.position = Vector3(0.0, 1.3, -4.6)
	add_child(sparks)
	return sparks


func _process(delta: float) -> void:
	if _soot == null:
		_set_up()
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		var up := director.machines_up(_machine.slot)
		var queue := str(director.forge_queue.get(_machine.slot, ""))
		var metal: int = director.metal_bank.get(_machine.slot, 0)
		var left: float = director.gen_left.get(_machine.slot, 0.0)
		var runs := director.forge_works(_machine.slot)
		var units := runs and queue != "" and left > 0.0 and metal >= director.unit_cost(queue.substr(0, 1))
		var arms := runs and float(director.press_left.get(_machine.slot, 0.0)) > 0.0
		var solid := bool(director.solid_only.get(_machine.slot, false))
		var steam := (units and not solid) or (arms and bool(director.press_oil.get(_machine.slot, false)))
		_soot.emitting = _machine.hp < Rules.MACHINE_HP / 2
		if _machine.kind == 0:
			_show_forge(units or arms, up, delta)
			_show_terminal(director.operator_of(_machine.slot), queue.length(), units or arms, up, delta)
			_count(_bars, metal)
			_count(_racks, ceili(float(director.arms_bank.get(_machine.slot, 0)) / CRATE_ARMS))
		else:
			# The fuel of the unit being made goes down as it is made.
			var fuel := minf(1.0, float(director.fuel_bank.get(_machine.slot, 0)) / Rules.CAN)
			if units and not solid:
				fuel = left / Rules.GEN_BOTH
			_show_still(steam, float(director.oil_bank.get(_machine.slot, 0)) / OIL_FULL, fuel, delta)


func _count(piles: Array[MultiMesh], shown: int) -> void:
	for many in piles:
		many.visible_instance_count = clampi(shown, 0, many.instance_count)


func _show_forge(works: bool, up: bool, delta: float) -> void:
	_heat = move_toward(_heat, 1.0 if works else 0.25 if up else 0.0, delta * 0.8)
	var paint := _fire.material_override as StandardMaterial3D
	if paint != null:
		paint.emission_energy_multiplier = _heat * (3.6 + 0.5 * sin(Time.get_ticks_msec() * 0.013) + 0.4 * sin(Time.get_ticks_msec() * 0.031))
	for stack in _stacks:
		stack.emitting = works
	var was := _beat
	# It finishes its stroke before it rests.
	if works or _beat > 0.0:
		_beat += delta / BEAT
	if _beat >= 1.0:
		_beat = fmod(_beat, 1.0) if works else 0.0
	# Up slowly and down hard, at three quarters of the beat.
	var fall := smoothstep(0.65, 0.75, _beat) * (1.0 - smoothstep(0.78, 1.0, _beat))
	_hammer.position.y = -STROKE * fall
	if Fx.live != null:
		Fx.live.run(_machine, "fire", Vector3(0.0, 1.5, -2.0), linear_to_db(maxf(0.0001, _heat)) - 2.0)
	if was < 0.75 and _beat >= 0.75:
		_sparks.restart()
		if Fx.live != null:
			Fx.live.play("strike", _sparks.global_position, 2.0, true, Fx.REACH)


func _show_terminal(operator: Node3D, orders: int, works: bool, up: bool, delta: float) -> void:
	if orders > _orders and _orders >= 0:
		_told = TOLD
	_orders = orders
	_told = maxf(0.0, _told - delta)
	# It types what came in, and keeps at it while the forge works.
	_typing = move_toward(_typing, 1.0 if up and operator != null and (works or _told > 0.0) else 0.0, delta * 4.0)
	var clock := Time.get_ticks_msec() * 0.001
	if operator is Worker:
		# The board view has just posed it.
		var claws := operator.get_node("Claws") as Node3D
		claws.transform = claws.transform * Transform3D(Basis(Vector3.UP, 0.07 * _typing * sin(clock * 9.0)), Vector3(0.0, 0.05 * _typing * sin(clock * 23.0), -0.06 * _typing))
	var screen := _screen.material_override as StandardMaterial3D
	var lamp := _lamp.material_override as StandardMaterial3D
	if screen != null and lamp != null:
		screen.emission_energy_multiplier = 0.0 if not up else 0.05 if operator == null else 0.3 + 0.5 * _typing + 1.6 * _told / TOLD
		lamp.emission = Color(1.0, 0.12, 0.05)
		lamp.emission_energy_multiplier = 4.0 * maxf(smoothstep(0.0, 0.3, _told), 1.0 if up and operator == null and orders > 0 and fmod(clock, 1.0) < 0.5 else 0.0)


func _show_still(works: bool, oil: float, fuel: float, delta: float) -> void:
	_oil_shown = lerpf(_oil_shown, clampf(oil, 0.0, 1.0), 1.0 - exp(-delta * 4.0))
	_fuel_shown = lerpf(_fuel_shown, clampf(fuel, 0.0, 1.0), 1.0 - exp(-delta * 4.0))
	_band(_crude, _oil_shown, CRUDE_LOW)
	_band(_fuel, _fuel_shown, FUEL_LOW)
	_stacks[0].emitting = works
	if works:
		_turn += delta * 4.0
		_wheel.transform = Transform3D(Basis(Vector3.BACK, _turn), AXLE - Basis(Vector3.BACK, _turn) * AXLE)


func _band(band: Node3D, part: float, low: float) -> void:
	band.visible = part > 0.02
	band.scale.y = maxf(part, 0.02)
	band.position.y = low * (1.0 - band.scale.y)
