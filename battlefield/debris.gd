class_name Debris
extends Node3D

# What is left of a unit: its own model, taken apart where its parts only touch. The parts fly off, tumble, come to rest on the ground
# and stay there. Each machine shows this for itself; to the match the unit is gone.

const PULL := 14.0
# The most units whose parts lie about. The oldest go first.
const HEAPS := 60
# Bits smaller than this, in meters, are lost.
const LEAST := 0.09
const SOLDIER: Array[String] = ["soldier", "helmet", "gun"]
const BAREHEAD: Array[String] = ["soldier", "gun"]
const WORKER: Array[String] = ["soldier", "hard_hat", "claws"]
const HUMVEE: Array[String] = ["humvee"]
const MLRS: Array[String] = ["mlrs", "mlrs_pod"]
# The pod sits here on its launcher, as in mlrs.tscn.
const POD_SEAT := Vector3(0.0, 1.2, 1.05)
const OWN := {
	"helmet": Color(0.29, 0.33, 0.18),
	"hard_hat": Color(1.0, 0.76, 0.05),
	"gun": Color(0.1, 0.1, 0.12),
}

# The parts of each model, once taken apart: [name of its paint, mesh about its own middle, that middle].
static var _apart := {}
static var _paint: StandardMaterial3D

# Each is the parts of one unit that still move.
var flying: Array[Array] = []
var heaps: Array[MeshInstance3D] = []


func _ready() -> void:
	# Now, and not in the first fight.
	for model: String in ["soldier", "helmet", "gun", "hard_hat", "claws", "humvee", "mlrs", "mlrs_pod"]:
		parts(model)


static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.roughness = 0.9
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
	return _paint


# force is how fast the parts fly, in meters per second. keep names a part that stays where it is, as someone else draws it.
func burst(models: Array[String], at: Vector3, turn: Quaternion, team: Color, force: float, keep := "") -> void:
	var bits: Array = []
	for model in models:
		for part: Array in parts(model):
			var kind: String = part[0]
			if kind == keep:
				continue
			var color: Color = OWN[kind] if OWN.has(kind) else BoardView.PARTS.get(kind, team)
			var mesh := (part[1] as ArrayMesh)
			var middle: Vector3 = part[2] + (POD_SEAT if model == "mlrs_pod" else Vector3.ZERO)
			var bit := MeshInstance3D.new()
			bit.mesh = _tinted(mesh, color.lerp(Color(0.05, 0.045, 0.04), randf_range(0.25, 0.7) if force < 10.0 else randf_range(0.6, 0.9)))
			bit.material_override = paint()
			add_child(bit)
			bit.global_transform = Transform3D(Basis(turn), at + turn * middle)
			var size := mesh.get_aabb().size
			var thin := size.min_axis_index()
			# It comes to rest on its broadest side.
			var up := Vector3.ZERO
			up[thin] = 1.0 if randf() < 0.5 else -1.0
			var lie := Basis(Vector3.UP, randf() * TAU) * Basis(Quaternion(up, Vector3.UP))
			var out := (turn * Vector3(middle.x, 0.0, middle.z)).normalized() + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))
			# Heavy parts do not get far.
			var speed := force * randf_range(0.5, 1.0) / (1.0 + size.length() * 0.5)
			bits.append({
				"node": bit, "kind": kind, "lie": lie, "high": size[thin] * 0.5, "still": false,
				"speed": Vector3(out.x * 0.6, randf_range(0.7, 1.3), out.z * 0.6) * speed,
				"spin": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			})
	flying.append(bits)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	for i in range(flying.size() - 1, -1, -1):
		var moving := false
		for bit: Dictionary in flying[i]:
			if not bool(bit["still"]):
				_fly(bit, delta)
				moving = true
		if not moving:
			_settle(flying[i])
			flying.remove_at(i)


func _fly(bit: Dictionary, delta: float) -> void:
	var node := bit["node"] as Node3D
	var speed: Vector3 = bit["speed"]
	var spin: Vector3 = bit["spin"]
	speed.y -= PULL * delta
	var at := node.position + speed * delta
	var floor_y := _floor(at) + float(bit["high"])
	if at.y <= floor_y and speed.y < 0.0:
		at.y = floor_y
		if speed.y > -1.5:
			# Too slow to bounce: it slides out and lies down flat.
			speed = Vector3(speed.x * exp(-delta * 9.0), 0.0, speed.z * exp(-delta * 9.0))
			spin = Vector3.ZERO
			var lie := _flat(at, bit["lie"])
			node.basis = node.basis.orthonormalized().slerp(lie, 1.0 - exp(-delta * 14.0))
			if speed.length() < 0.15 and node.basis.x.dot(lie.x) > 0.995 and node.basis.y.dot(lie.y) > 0.995:
				bit["still"] = true
		else:
			speed = Vector3(speed.x * 0.55, -speed.y * 0.32, speed.z * 0.55)
			spin *= 0.6
	if spin != Vector3.ZERO:
		node.basis = Basis(spin.normalized(), spin.length() * delta) * node.basis
	node.position = at
	bit["speed"] = speed
	bit["spin"] = spin


# How a part lies on the slope there.
static func _flat(at: Vector3, lie: Basis) -> Basis:
	return (WarView.tip(at, Basis(), Vector2(0.3, 0.3)) * lie).orthonormalized()


# The oil and the ponds take what falls in.
static func _floor(at: Vector3) -> float:
	if absf(Rules.bank(at)) < Rules.RIVER_HX - 0.5:
		return -3.0
	var pond := Air.pond_at(at)
	return WarView.ground(at) - (Air.POND_DEEP * (1.0 - pond * pond) if pond < 1.0 else 0.0)


# Once all parts of a unit lie still they become one mesh, which costs one draw.
func _settle(bits: Array) -> void:
	var lying: Array[Dictionary] = []
	for bit: Dictionary in bits:
		var node := bit["node"] as MeshInstance3D
		lying.append({"mesh": node.mesh, "basis": node.basis, "at": node.position, "lie": bit["lie"], "high": bit["high"]})
		node.queue_free()
	var heap := MeshInstance3D.new()
	heap.material_override = paint()
	heap.set_meta("parts", lying)
	_fuse(heap)
	add_child(heap)
	heaps.append(heap)
	if heaps.size() > HEAPS:
		(heaps.pop_front() as Node).queue_free()


func _fuse(heap: MeshInstance3D) -> void:
	var lying: Array[Dictionary] = heap.get_meta("parts")
	heap.position = lying[0]["at"]
	var net := SurfaceTool.new()
	for part in lying:
		net.append_from(part["mesh"], 0, Transform3D(part["basis"], (part["at"] as Vector3) - heap.position))
	heap.mesh = net.commit()


# What fell in earlier matches stays, but each match has hills and ponds of its own. So every part comes to lie on the new ground.
func lay_again() -> void:
	for heap in heaps:
		for part: Dictionary in heap.get_meta("parts"):
			var at: Vector3 = part["at"]
			at.y = _floor(at) + float(part["high"])
			part["at"] = at
			part["basis"] = _flat(at, part["lie"])
		_fuse(heap)
	for bits in flying:
		for bit: Dictionary in bits:
			bit["still"] = false


static func _tinted(mesh: ArrayMesh, color: Color) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var tint := PackedColorArray()
	tint.resize((data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	tint.fill(color)
	data[Mesh.ARRAY_COLOR] = tint
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return made


# Triangles that share a corner belong to one part. sculta's add() leaves parts that only touch apart.
static func parts(model: String) -> Array:
	if _apart.has(model):
		return _apart[model]
	var found: Array = []
	var scene := (load("res://assets/sculta/%s.glb" % model) as PackedScene).instantiate()
	for piece: MeshInstance3D in BoardView._meshes(scene):
		if piece.name == "fire":
			continue
		var data := piece.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var corners := PackedInt32Array(range(points.size()))
		if data[Mesh.ARRAY_INDEX] != null:
			corners = data[Mesh.ARRAY_INDEX]
		var first := {}
		var same := PackedInt32Array()
		same.resize(points.size())
		for i in points.size():
			var key := points[i].snappedf(0.001)
			if not first.has(key):
				first[key] = i
			same[i] = first[key]
		var boss := PackedInt32Array(range(points.size()))
		for i in range(0, corners.size(), 3):
			var a := _boss(boss, same[corners[i]])
			boss[_boss(boss, same[corners[i + 1]])] = a
			boss[_boss(boss, same[corners[i + 2]])] = a
		var lots := {}
		for i in range(0, corners.size(), 3):
			var lot := _boss(boss, same[corners[i]])
			if not lots.has(lot):
				lots[lot] = PackedInt32Array()
			for k in 3:
				lots[lot].append(corners[i + k])
		for lot: PackedInt32Array in lots.values():
			var box := AABB(points[lot[0]], Vector3.ZERO)
			for i in lot:
				box = box.expand(points[i])
			if box.get_longest_axis_size() < LEAST:
				continue
			var middle := box.get_center()
			var shape := PackedVector3Array()
			var faces := PackedVector3Array()
			for i in lot:
				shape.append(points[i] - middle)
				faces.append(normals[i])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = shape
			arrays[Mesh.ARRAY_NORMAL] = faces
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			found.append([String(piece.name), mesh, middle])
	scene.free()
	_apart[model] = found
	return found


static func _boss(boss: PackedInt32Array, i: int) -> int:
	while boss[i] != i:
		i = boss[i]
	return i
