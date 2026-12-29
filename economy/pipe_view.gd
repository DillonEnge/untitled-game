class_name PipeView
extends Node3D

# How a pipe looks: a pump at the river, lengths of pipe along its line with a joint at each turn, and a valve and a tank at the still.
# Each load of metal lays the next lengths from the river on. What is not laid yet shows as a see-through plan.
# A leaking pipe has one length torn open, and its pump stands still.

const PIECE := 6.0
# No pipe needs more lengths than this.
const MOST := 80
const LENGTHS := preload("res://assets/sculta/pipe.glb")
const PUMP := preload("res://assets/sculta/pipe_pump.glb")
const TAP := preload("res://assets/sculta/pipe_tap.glb")
const JOINT := preload("res://assets/sculta/pipe_joint.glb")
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
var _pumps: Array[Node3D] = []
var _taps: Array[Node3D] = []
var _burst: Node3D
var _wheel: Node3D
var _turn := 0.0
@onready var _pipe := get_parent() as Pipe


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
	_burst = _add(get_node("Run"), BURST)
	_wheel = _pumps[0].find_child("wheel", true, false) as Node3D


func _process(delta: float) -> void:
	var torn := _pipe.built() and not _pipe.flowing()
	var now := [_pipe.line.duplicate(), _pipe.metal, torn]
	if now != _was and not _pipe.line.is_empty():
		_was = now
		_lay(torn)
	if _pipe.flowing() and _wheel != null:
		_turn += delta * SPIN
		_wheel.transform = Transform3D(Basis(), AXLE) * Transform3D(Basis(Vector3.BACK, _turn), Vector3.ZERO) * Transform3D(Basis(), -AXLE)


func _lay(torn: bool) -> void:
	var line := _pipe.line
	var last := line.size() - 1
	# The pump and the tap are the first and the last leg. The lengths of the others stretch a little to fit.
	var pieces: Array[Transform3D] = []
	# Each joint, and how many lengths lie before it.
	var turns: Array[Vector2i] = []
	for leg in range(1, last - 1):
		var way := line[leg + 1] - line[leg]
		var parts := maxi(1, roundi(way.length() / PIECE))
		var turn := Basis(Vector3.UP, atan2(-way.z, way.x)) * Basis.from_scale(Vector3(way.length() / parts / PIECE, 1.0, 1.0))
		turns.append(Vector2i(leg, pieces.size()))
		for i in parts:
			pieces.append(Transform3D(turn, line[leg] + way * ((i + 0.5) / parts)))
	turns.append(Vector2i(last - 1, pieces.size()))
	count = mini(pieces.size(), MOST)
	laid = count * _pipe.metal / Rules.PIPE_COST
	var middle := count / 2
	for i in count:
		var at := pieces[i]
		if torn and i == middle:
			_burst.transform = at
			at = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin)
		for many: MultiMesh in _rows[0]:
			many.set_instance_transform(i, at)
		# The planned ones count from the still, so the first of them go as the pipe grows.
		for many: MultiMesh in _rows[1]:
			many.set_instance_transform(count - 1 - i, at)
	var done := turns.filter(func(turn: Vector2i) -> bool: return _pipe.metal > 0 and turn.y <= laid).size()
	for i in mini(turns.size(), MOST):
		var at := Transform3D(Basis(), line[turns[i].x])
		for many: MultiMesh in _bends[0]:
			many.set_instance_transform(i, at)
		for many: MultiMesh in _bends[1]:
			many.set_instance_transform(turns.size() - 1 - i, at)
	for kind in 2:
		for many: MultiMesh in _rows[kind]:
			many.visible_instance_count = laid if kind == 0 else count - laid
		for many: MultiMesh in _bends[kind]:
			many.visible_instance_count = done if kind == 0 else turns.size() - done
	_burst.visible = torn
	# Both models look toward +X. Slot 1's base lies the other way.
	var facing := Basis(Vector3.UP, 0.0 if _pipe.slot == 0 else PI)
	for i in 2:
		_pumps[i].transform = Transform3D(facing, line[0])
		_pumps[i].visible = (_pipe.metal > 0) == (i == 0)
		_taps[i].transform = Transform3D(facing, line[last])
		_taps[i].visible = _pipe.built() == (i == 0)


# One MultiMesh for each part of a model.
func _many(holder: Node, model: PackedScene) -> Array:
	var made := []
	var scene := model.instantiate()
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh.mesh
		many.instance_count = MOST
		var show := MultiMeshInstance3D.new()
		# The board view colors parts by name.
		show.name = mesh.name
		show.multimesh = many
		holder.add_child(show)
		made.append(many)
	scene.free()
	return made


func _add(holder: Node, model: PackedScene) -> Node3D:
	var node := model.instantiate() as Node3D
	holder.add_child(node)
	return node
