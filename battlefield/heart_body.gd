class_name HeartBody
extends RefCounted

# How a heart hangs in its case and how it falls once the case is broken. It drifts and tips in the liquid, and every beat nudges it.
# Without the glass the liquid sinks away under it, and it drops, topples and comes to rest on the plates. This is only a show, run by each
# machine for itself: a body of the engine would be part of the match, and the target stays where the case was.

# The middle of its weight in the model.
const MIDDLE := Vector3(0.0, 14.0, 0.0)
# Where the cable takes over the aorta, in the model.
const SOCKET := Vector3(-3.2, 25.0, -4.3)
const PULL := 13.0
# How it resists being turned, for each part of its weight: about that of a ball 8 m in radius.
const TURNS := 26.0
# It is wet, so its tip slides away under it and it comes down on its side.
const GRIP := 0.16
# The liquid stands this high, as in fluid.gdshader, and falls this fast.
const LEVEL := 29.3
const DRAINS := 0.9
# The plinth it stands on.
const STEP_HALF := Vector3(10.7, 0.5, 14.7)
# How far it may get from its place, so it stays in reach of its cable and off the machines.
const ROAM := Vector3(3.0, 0.0, 4.5)

var place := Vector3.ZERO
var turn := Quaternion.IDENTITY
var speed := Vector3.ZERO
var spin := Vector3.ZERO
var age := 0.0
var still := false
var _loose := false
var _landed := false
# Which way along the base it goes down.
var _side := 1.0
# The points of the model that stick out most, from its middle.
var _corners := PackedVector3Array()


static func step(heart: Heart, delta: float) -> void:
	var model := heart.get_node("Model") as Node3D
	# The front is toward the enemy.
	var front := Quaternion(Vector3.UP, PI if heart.slot == 0 else 0.0)
	if not heart.has_meta("body"):
		var made := HeartBody.new()
		made._corners = _hull(model)
		heart.set_meta("body", made)
		if heart.glass_hp <= 0:
			# It fell before this player came.
			made._drop(heart, front)
			made._landed = true
			for i in 900:
				made._fall(heart.position, 1.0 / 60.0)
	var body := heart.get_meta("body") as HeartBody
	if heart.glass_hp > 0:
		body._float(heart, front)
	else:
		if not body._loose:
			body._drop(heart, front)
		body._fall(heart.position, minf(delta, 0.05))
	model.quaternion = body.turn
	model.position = body.place - body.turn * MIDDLE
	heart.set_meta("pull", model.position + body.turn * SOCKET - front * SOCKET)


func _float(heart: Heart, front: Quaternion) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + heart.slot * 7.0
	var kick := BoardView.squeeze(heart).x
	# Its vessels nearly reach the lid, so it hangs a little lower than the model stands.
	place = MIDDLE + Vector3(0.3 * sin(t * 0.43), -0.55 + 0.4 * sin(t * 0.71) + 0.12 * kick, 0.7 * sin(t * 0.31 + 1.0))
	turn = front * Quaternion.from_euler(Vector3(0.05 * sin(t * 0.53), 0.09 * sin(t * 0.27) + 0.02 * kick, 0.035 * sin(t * 0.61 + 2.0)))


func _drop(heart: Heart, front: Quaternion) -> void:
	_float(heart, front)
	_loose = true
	# Over to one side, along the base, where there is room for it.
	_side = -1.0 if heart.slot == 0 else 1.0
	spin = Vector3(_side * 0.3, 0.12, 0.0)


func _fall(home: Vector3, delta: float) -> void:
	age += delta
	if still:
		return
	const PARTS := 4
	var dt := delta / PARTS
	for part in PARTS:
		var deep := clampf((LEVEL * exp(-age * DRAINS) - place.y + 12.0) / 24.0, 0.0, 1.0)
		speed.y -= PULL * (1.0 - deep) * dt
		speed *= exp(-dt * (0.15 + 1.6 * deep))
		spin *= exp(-dt * (0.3 + 0.8 * deep))
		# The cable at its back keeps it from falling forward, on the dome.
		spin.z *= exp(-dt * 40.0)
		if (turn * Vector3.UP).y > 0.5:
			spin.x += _side * 0.9 * dt
		for corner in _corners:
			var arm := turn * corner
			var at := place + arm
			var under := (STEP_HALF.y if absf(at.x) < STEP_HALF.x and absf(at.z) < STEP_HALF.z else Rules.DECK_Y) - at.y
			if under <= 0.0:
				continue
			var moves := speed + spin.cross(arm)
			var hard := maxf(0.0, -1.15 * moves.y + minf(3.0, under * 6.0)) / (1.0 + (arm.x * arm.x + arm.z * arm.z) / TURNS)
			_push(Vector3(0.0, hard, 0.0), arm)
			var slide := Vector3(-moves.x, 0.0, -moves.z) / (1.0 + arm.length_squared() / TURNS)
			_push(slide.limit_length(hard * GRIP), arm)
			if hard > 1.5 and not _landed:
				_landed = true
				if is_instance_valid(Fx.live):
					Fx.live.thud(home + Vector3(at.x, 1.0, at.z))
		place += speed * dt
		for axis in [0, 2]:
			if absf(place[axis]) > ROAM[axis]:
				place[axis] = clampf(place[axis], -ROAM[axis], ROAM[axis])
				speed[axis] = 0.0
		if spin.length() > 0.0001:
			turn = (Quaternion(spin.normalized(), spin.length() * dt) * turn).normalized()
	still = age > 6.0 and speed.length() < 0.25 and spin.length() < 0.03


func _push(hit: Vector3, arm: Vector3) -> void:
	speed += hit
	spin += arm.cross(hit) / TURNS


# The point farthest out in each of 26 directions.
static func _hull(model: Node3D) -> PackedVector3Array:
	var ways: Array[Vector3] = []
	for i in 27:
		if i != 13:
			ways.append(Vector3(i % 3 - 1, i / 3 % 3 - 1, i / 9 - 1).normalized())
	var far := PackedVector3Array()
	far.resize(ways.size())
	for part: MeshInstance3D in BoardView._meshes(model):
		var points: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 5):
			var point := points[i] - MIDDLE
			for k in ways.size():
				if point.dot(ways[k]) > far[k].dot(ways[k]):
					far[k] = point
	return far
