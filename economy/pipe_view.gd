class_name PipeView
extends Node3D

# How a pipe looks: a pump at the river, lengths of pipe along its line with a joint at each turn, and a valve and a tank at the still.
# Each load of metal lays the next lengths from the river on. What is not laid yet shows as a see-through plan.
# The lengths are glass, and the oil in them runs from the pump. A leaking pipe has one length torn open: its oil runs out there and its pump stands still.

const PIECE := Rules.PIPE_PIECE
# No pipe needs more lengths than this.
const MOST := 80
const LENGTHS := preload("res://assets/sculta/pipe.glb")
const PUMP := preload("res://assets/sculta/pipe_pump.glb")
const TAP := preload("res://assets/sculta/pipe_tap.glb")
const JOINT := preload("res://assets/sculta/pipe_joint.glb")
const RAMP := preload("res://assets/sculta/pipe_ramp.glb")
const BURST := preload("res://assets/sculta/pipe_burst.glb")
# The middle of the pump's flywheel in its model, and its turns.
const AXLE := Vector3(2.7, 1.0, 0.95)
const SPIN := 5.0

# How many lengths lie finished, and how many there are.
var laid := 0
var count := 0
var _was: Array = []
# The MultiMeshes of the finished lengths and of the planned ones.
var _rows: Array[Array] = [[], []]
# The same for the joints.
var _bends: Array[Array] = [[], []]
# And for the ramps.
var _ramps: Array[Array] = [[], []]
var _pumps: Array[Node3D] = []
var _taps: Array[Node3D] = []
var _burst: Node3D
var _wheel: Node3D
var _turn := 0.0
var _glass := glass()
var _flow := flow()
# How far the oil has come from the pump in meters, and the liters that were in the pipe when it was torn.
var _front := -1.0
var _held := 0
var _run := 0.0
var _spill: SpillView
@onready var _pipe := get_parent() as Pipe


static func glass() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://economy/pipe_glass.gdshader")
	# Before the clouds.
	mat.render_priority = -1
	return mat


static func flow() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://economy/pipe_flow.gdshader")
	return mat


func _ready() -> void:
	# The line is in table places, so a plan that moves must not carry this along.
	top_level = true
	global_transform = Transform3D.IDENTITY
	for part: String in ["Run", "Ghost"]:
		var holder := Node3D.new()
		holder.name = part
		add_child(holder)
		_pumps.append(_add(holder, PUMP))
		_taps.append(_add(holder, TAP))
		var kind := 0 if part == "Run" else 1
		_rows[kind] = _many(holder, LENGTHS)
		_bends[kind] = _many(holder, JOINT)
		_ramps[kind] = _many(holder, RAMP)
	_burst = _add(get_node("Run"), BURST)
	(_burst.find_child("tube_wall", true, false) as MeshInstance3D).material_override = _glass
	_wheel = _pumps[0].find_child("wheel", true, false) as Node3D


func _process(delta: float) -> void:
	var torn := _pipe.built() and not _pipe.flowing()
	var now := [_pipe.line.duplicate(), _pipe.metal, torn, _pipe.tear]
	if now != _was and not _pipe.line.is_empty():
		_was = now
		_lay(torn)
	_show_oil(torn, delta)
	if _pipe.flowing() and _wheel != null:
		_turn += delta * SPIN
		_wheel.transform = Transform3D(Basis(), AXLE) * Transform3D(Basis(Vector3.BACK, _turn), Vector3.ZERO) * Transform3D(Basis(), -AXLE)


func _show_oil(torn: bool, delta: float) -> void:
	var speed := Rules.PIPE_LITERS / Rules.PIPE_FLOW / Rules.PIPE_HOLDS
	_glass.set_shader_parameter("tint", BoardView.team(_pipe.slot))
	if torn:
		if _held == 0 and _pipe.oil > 0:
			_held = _pipe.oil
			_spill = _pour(_pipe.oil)
	else:
		if is_instance_valid(_spill):
			_spill.pour = 0.0
		_held = 0
		var to := _pipe.oil / Rules.PIPE_HOLDS + (1.0 if _pipe.oil > 0 else 0.0)
		# It fills smoothly. One that was full before this player came shows full at once.
		_front = to if _front < 0.0 or to < _front else move_toward(_front, to, speed * 1.5 * delta)
		if _pipe.flowing():
			_run += speed * delta
	_flow.set_shader_parameter("front", _front)
	_flow.set_shader_parameter("run", _run)
	_flow.set_shader_parameter("level", float(_pipe.oil) / _held if torn and _held > 0 else 0.0 if torn else 1.0)


# The oil goes to the ground at the tear, and stays there when the pipe is gone.
func _pour(liters: int) -> SpillView:
	var spill := SpillView.new()
	spill.pour = liters
	spill.position = Vector3(_burst.position.x, 0.0, _burst.position.z)
	Fx.live.add_child.call_deferred(spill)
	return spill


# A rocket can take a whole pipe down at once.
func _exit_tree() -> void:
	if _pipe.hp <= 0 and _held == 0 and _pipe.oil > 0 and is_instance_valid(Fx.live) and Fx.live.is_inside_tree():
		_pour(_pipe.oil)


func _lay(torn: bool) -> void:
	var line := _pipe.line
	var last := line.size() - 1
	# The pump and the tap are the first and the last leg. The lengths of the others stretch a little to fit.
	var pieces: Array[Transform3D] = []
	# Each joint, and how many lengths lie before it.
	var turns: Array[Vector2i] = []
	for leg in range(1, last - 1):
		turns.append(Vector2i(leg, pieces.size()))
		pieces.append_array(over_hills(line[leg], line[leg + 1]))
	turns.append(Vector2i(last - 1, pieces.size()))
	count = mini(pieces.size(), MOST)
	laid = count * _pipe.metal / Rules.PIPE_COST
	var over: Array[int] = []
	var lies: Array[Transform3D] = []
	for i in count:
		for j in _pipe.ramps.size():
			var ramp := _pipe.ramps[j]
			if Vector2(pieces[i].origin.x - ramp.x, pieces[i].origin.z - ramp.z).length() < 1.0:
				over.append(i)
				lies.append(lie(ramp, _pipe.beds[j]))
				break
	# The length nearest the tear. A ramp would hide it.
	var broken := 0
	var least := INF
	for i in count:
		var off := Vector2(pieces[i].origin.x - _pipe.tear.x, pieces[i].origin.z - _pipe.tear.z).length()
		if off < least and not i in over:
			least = off
			broken = i
	var open := over.filter(func(i: int) -> bool: return i < laid).size()
	for i in over.size():
		for many: MultiMesh in _ramps[0]:
			many.set_instance_transform(i, lies[i])
		for many: MultiMesh in _ramps[1]:
			many.set_instance_transform(over.size() - 1 - i, lies[i])
	_burst.transform = pieces[broken]
	var gone := line[0].distance_to(line[1])
	for i in count:
		var at := pieces[i]
		var own := Color(gone, at.basis.x.length() * PIECE, 0.0)
		gone += own.g
		if torn and i == broken:
			at = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin)
		for many: MultiMesh in _rows[0]:
			many.set_instance_transform(i, at)
			many.set_instance_custom_data(i, own)
		# The planned ones count from the still, so the first of them go as the pipe grows.
		for many: MultiMesh in _rows[1]:
			many.set_instance_transform(count - 1 - i, at)
	var done := turns.filter(func(turn: Vector2i) -> bool: return _pipe.metal > 0 and turn.y <= laid).size()
	for i in mini(turns.size(), MOST):
		var at := Transform3D(Basis(), WarView.on_ground(line[turns[i].x]))
		for many: MultiMesh in _bends[0]:
			many.set_instance_transform(i, at)
		for many: MultiMesh in _bends[1]:
			many.set_instance_transform(turns.size() - 1 - i, at)
	for kind in 2:
		for many: MultiMesh in _rows[kind]:
			many.visible_instance_count = laid if kind == 0 else count - laid
		for many: MultiMesh in _ramps[kind]:
			many.visible_instance_count = open if kind == 0 else over.size() - open
		for many: MultiMesh in _bends[kind]:
			many.visible_instance_count = done if kind == 0 else turns.size() - done
	_burst.visible = torn
	# Both models look toward +X. Slot 1's base lies the other way.
	var facing := Basis(Vector3.UP, 0.0 if _pipe.slot == 0 else PI)
	for i in 2:
		_pumps[i].transform = Transform3D(facing, WarView.on_ground(line[0]))
		_pumps[i].visible = (_pipe.metal > 0) == (i == 0)
		_taps[i].transform = Transform3D(facing, WarView.on_ground(line[last]))
		_taps[i].visible = _pipe.built() == (i == 0)


# A ramp lies flat on the ground under all of it, and not only along the pipe.
static func lie(ramp: Vector3, bed: Vector3) -> Transform3D:
	var along := Vector3(cos(ramp.y), bed.y, sin(ramp.y)).normalized()
	var across := Vector3(-sin(ramp.y), bed.z, cos(ramp.y))
	var up := across.cross(along).normalized()
	return Transform3D(Basis(along, up, along.cross(up)), Vector3(ramp.x, bed.x, ramp.z))


# The lengths of one leg of a pipe, laid over the hills. Each stretches a little to fit.
static func over_hills(from: Vector3, to: Vector3) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var parts := maxi(1, roundi(from.distance_to(to) / PIECE))
	for i in parts:
		var a := WarView.on_ground(from.lerp(to, float(i) / parts))
		var way := WarView.on_ground(from.lerp(to, (i + 1.0) / parts)) - a
		var turn := Basis(Vector3.UP, atan2(-way.z, way.x)) * Basis(Vector3.BACK, atan2(way.y, Vector2(way.x, way.z).length()))
		out.append(Transform3D(turn * Basis.from_scale(Vector3(way.length() / PIECE, 1.0, 1.0)), a + way * 0.5))
	return out


# One MultiMesh for each part of a model.
func _many(holder: Node, model: PackedScene) -> Array:
	var made := []
	var scene := model.instantiate()
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == "flow" and holder.name == "Ghost":
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh.mesh
		many.instance_count = MOST
		var show := MultiMeshInstance3D.new()
		# The board view colors parts by name.
		show.name = mesh.name
		show.multimesh = many
		if holder.name == "Run" and mesh.name in ["flow", "tube_wall"]:
			show.material_override = _flow if mesh.name == "flow" else _glass
		holder.add_child(show)
		made.append(many)
	scene.free()
	return made


func _add(holder: Node, model: PackedScene) -> Node3D:
	var node := model.instantiate() as Node3D
	holder.add_child(node)
	return node
