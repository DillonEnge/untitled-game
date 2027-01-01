class_name SpillView
extends MeshInstance3D

# The liquid of a heart whose case broke, or the oil of a torn pipe. The first starts as the column it was, and the other pours out at the tear. It falls, runs round the machines and down the hills, and soaks away.
# It is a small simulation of water on a grid: each cell holds a depth, and the water at each side between two cells has a speed,
# which grows with the slope of the surface there. Only a show, and each machine runs its own.

const STEP := 0.05
const PULL := 9.8
# Oil is thick and stays. Its field is smaller and finer. Each liter shows as this many cubic meters, or nobody would see it from the table.
const SHOWN := 0.12
# How much of its speed the liquid keeps each second, and how fast the ground takes it in, in meters a second and as a part of the depth.
# The liquid in the case, as in fluid.gdshader: half its width and length, and how high it stands.
const COLUMN := Vector3(8.28, 27.5, 12.28)
# The wet mark dries this long after the case broke, in seconds.
const LASTS := 70.0
# Nothing moves any more by then.
const RUNS := 30.0

# The liters still to come out of a pipe. What has any when it starts is oil.
var pour := 0.0
var depth := PackedFloat32Array()
var _oil := false
var _cells := 38
var _cell := 2.4
var _keep := 0.55
var _soak := 0.035
var _soak_part := 0.09
# A layer this thin does not run any more. Oil leaves a coat behind on a slope.
var _clings := 0.005
var _drops: CPUParticles3D
var _floor := PackedFloat32Array()
var _shut := PackedByteArray()
# The speed through the side toward +X of each cell, and through the one toward +Z.
var _along := PackedFloat32Array()
var _down := PackedFloat32Array()
var _wet := PackedFloat32Array()
var _age := 0.0
var _wait := 0.0
var _old: ImageTexture
var _new: ImageTexture
var _last: Image
var _mat := paint()


static func paint() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/spill.gdshader")
	# Before the clouds and the glass.
	mat.render_priority = -1
	return mat


func _ready() -> void:
	_oil = pour > 0.0
	if _oil:
		_cells = 26
		_cell = 0.6
		_keep = 0.12
		_soak = 0.0003
		_soak_part = 0.0
		_clings = 0.035
		_drops = _make_drops()
	_mat.set_shader_parameter("cells", float(_cells))
	_mat.set_shader_parameter("wide", _cell)
	_mat.set_shader_parameter("oil", 1.0 if _oil else 0.0)
	var count := _cells * _cells
	for list: PackedFloat32Array in [depth, _floor, _along, _down, _wet]:
		list.resize(count)
	_shut.resize(count)
	for i in count:
		var at := spot(i)
		var off := (at - position).abs()
		_floor[i] = WarView.ground(at)
		if not _oil and off.x < Rules.HEART_HALF.x + 1.0 and off.z < Rules.HEART_HALF.z + 1.0:
			_floor[i] = 0.5
		elif absf(absf(at.x) - Rules.BASE_X) < Rules.PAD.x and absf(at.z) < Rules.PAD.z:
			_floor[i] = 0.12
		if not _oil and off.x < COLUMN.x and off.z < COLUMN.z:
			depth[i] = COLUMN.y
		for machine: Machine in Simulated.find_all(Machine):
			var gap := (at - machine.position).abs()
			if gap.x < Rules.MACHINE_HALF and gap.z < Rules.MACHINE_HALF:
				_shut[i] = 1
		for dome: Dome in Simulated.find_all(Dome):
			if Vector2(at.x - dome.position.x, at.z - dome.position.z).length() < Rules.DOME_HALF:
				_shut[i] = 1
	_last = _picture()
	_old = ImageTexture.create_from_image(_last)
	_new = ImageTexture.create_from_image(_last)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _cell * (_cells - 1)
	plane.subdivide_width = _cells * 2 - 3
	plane.subdivide_depth = _cells * 2 - 3
	mesh = plane
	# Oil lies on the ground, and this keeps the two apart from far away.
	_mat.set_shader_parameter("lift", 0.09 if _oil else 0.05)
	custom_aabb = AABB(Vector3(-50.0, -1.0, -50.0), Vector3(100.0, 40.0, 100.0))
	layers = MirrorView.HIDDEN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.set_shader_parameter("before", _old)
	_mat.set_shader_parameter("after", _new)
	material_override = _mat


# The middle of a cell, on the table.
func spot(i: int) -> Vector3:
	return Vector3(position.x + (i % _cells - (_cells - 1) * 0.5) * _cell, 0.0, position.z + (i / _cells - (_cells - 1) * 0.5) * _cell)


func _process(delta: float) -> void:
	_age += delta
	if _age > LASTS:
		queue_free()
		return
	_mat.set_shader_parameter("dry", smoothstep(LASTS * 0.5, LASTS, _age))
	for air: Air in Simulated.find_all(Air):
		_mat.set_shader_parameter("day", smoothstep(-SkyView.BULB, SkyView.FULL * 0.5, air.lamp().y))
	if _age > RUNS:
		return
	# One step a frame at most: on a slow machine it runs slower and never piles up.
	_wait += delta
	if _wait >= STEP:
		_wait = minf(_wait - STEP, STEP)
		if pour > 0.0:
			var out := minf(pour, Rules.PIPE_LEAK / Rules.PIPE_FLOW * STEP)
			pour -= out
			# On the nine cells under the tear.
			for i in 9:
				depth[(_cells / 2 + i / 3 - 1) * _cells + _cells / 2 + i % 3 - 1] += out * SHOWN / (9.0 * _cell * _cell)
		if _drops != null:
			_drops.emitting = pour > 0.0
		flow()
		# Kept here: on the web a picture read back from the graphics card has lost all above 1, and the liquid jumped with every step.
		_old.update(_last)
		_last = _picture()
		_new.update(_last)
	_mat.set_shader_parameter("blend", clampf(_wait / STEP, 0.0, 1.0))


# What spurts from the tear.
func _make_drops() -> CPUParticles3D:
	var bit := SphereMesh.new()
	bit.radius = 0.06
	bit.height = 0.12
	bit.radial_segments = 12
	bit.rings = 6
	var paint := WarView.smoke_paint()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	bit.material = paint
	var drops := CPUParticles3D.new()
	drops.mesh = bit
	drops.amount = 40
	drops.lifetime = 0.9
	drops.direction = Vector3.UP
	drops.spread = 50.0
	drops.initial_velocity_min = 2.0
	drops.initial_velocity_max = 4.5
	drops.color = Color(0.09, 0.035, 0.13)
	drops.position.y = WarView.ground(position) + 0.4
	add_child(drops)
	return drops


func flow() -> void:
	var keep := pow(_keep, STEP)
	# No faster than a third of a cell in a step, or the water would jump over its neighbors.
	var most := _cell / STEP * 0.33
	var part := STEP / _cell
	var change := PackedFloat32Array()
	change.resize(depth.size())
	for i in depth.size():
		if _shut[i] == 1:
			continue
		var here := depth[i]
		var high := _floor[i] + here
		for way in 2:
			var j := i + (1 if way == 0 else _cells)
			var edge := (i % _cells == _cells - 1) if way == 0 else (i >= _cells * (_cells - 1))
			if edge or _shut[j] == 1 or (here < _clings and depth[j] < _clings):
				continue
			var list := _along if way == 0 else _down
			var speed := clampf((list[i] + PULL * STEP * (high - _floor[j] - depth[j]) / _cell) * keep, -most, most)
			# Water does not climb out of a dry cell.
			var from := here if speed > 0.0 else depth[j]
			if from < _clings:
				speed = 0.0
			elif _oil:
				# Thick stuff: the thinner the layer, the slower it creeps, so it draws a long tail.
				speed = clampf(speed, -from * 5.0, from * 5.0)
			if way == 0:
				_along[i] = speed
			else:
				_down[i] = speed
			# Each cell has four sides, so none may take more than a quarter.
			var most_out := maxf(0.0, from - _clings) * 0.25
			var moved := clampf(speed * from * part, -most_out, most_out)
			change[i] -= moved
			change[j] += moved
	for i in depth.size():
		var now := maxf(0.0, depth[i] + change[i])
		now = maxf(0.0, now - (_soak + _soak_part * now) * STEP)
		# What runs off the grid is gone.
		if i % _cells == 0 or i % _cells == _cells - 1 or i < _cells or i >= _cells * (_cells - 1):
			now *= 0.7
		depth[i] = now
		_wet[i] = maxf(_wet[i], minf(1.0, now * 5.0))


# Red is the height of the surface, green the depth, blue how wet the ground is and alpha how fast the water runs.
func _picture() -> Image:
	var image := Image.create(_cells, _cells, false, Image.FORMAT_RGBAH)
	for i in depth.size():
		image.set_pixel(i % _cells, i / _cells, Color(_floor[i] + depth[i], depth[i], _wet[i], absf(_along[i]) + absf(_down[i])))
	return image
