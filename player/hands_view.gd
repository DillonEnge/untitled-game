extends Node3D

# What a player sees of the unit it is in: the arms and the rifle of a soldier, or the cab from the driver's seat.
# It also makes the view move like a head: see roll, shift and punch. macro_rig.gd calls step() once the camera is in place.
# All of it is drawn small and close to the camera, which looks the same as large and far, but never sticks into a wall.

const GUN := preload("res://assets/sculta/gun.glb")
const ARMS := preload("res://assets/sculta/arms.glb")
const CAB := preload("res://assets/sculta/cab.glb")
const HELM := preload("res://assets/sculta/helm.glb")
const NEAR := 0.35
# The angles the rifle is drawn with, whatever the camera's are: at the hip, and aimed.
const HIP_FOV := 62.0
const AIM_FOV := 46.0
# Where the middle of its sight is in gun.sculta, and where that goes in front of the eyes.
const SIGHT := Vector3(0.26, 0.985, -0.32)
const HIP := Vector3(0.17, -0.1, -0.5)
const AIMED := Vector3(0.0, 0.0, -0.3)
const MUZZLE := Vector3(0.26, 0.89, -0.83)
# The steering wheel and the needle in cab.sculta.
const WHEEL := Vector3(0.0, -0.4, -0.45)
const WHEEL_TILT := -0.42
const DIAL := Vector3(-0.075, -0.325, -0.533)
const STEER := 0.75
const FLASH_SEC := 0.045

# How the head moves with the body, for the camera: a roll into a turn, a sway, and the kick of a shot. All in radians and meters.
var roll := 0.0
var shift := Vector3.ZERO
var punch := 0.0
# 0 at the hip, 1 aimed. The crosshair reads it, and the kick.
var aimed := 0.0
var kick := 0.0

var _rifle := Node3D.new()
var _cab := Node3D.new()
var _flash := MeshInstance3D.new()
var _helm: Node3D
var _needle: Node3D
var _slot := -1
var _unit: Node3D
var _raised := 0.0
var _last_yaw := 0.0
var _last_pitch := 0.0
var _drag := Vector2.ZERO
var _drift := Vector3.ZERO
var _pace := 0.0
var _clock := 0.0
var _flash_left := 0.0
var _turned := 0.0
var _lean := Quaternion.IDENTITY
var _push := 0.0
var _last_speed := 0.0


func _ready() -> void:
	top_level = true
	for node: Node3D in [_rifle, _cab]:
		add_child(node)
		node.visible = false
	_rifle.add_child(GUN.instantiate())
	_rifle.add_child(ARMS.instantiate())
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 3
	_flash.mesh = ball
	_flash.material_override = Fx._glow(Fx.hot(Color(1.0, 0.8, 0.4), 2.5))
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.position = MUZZLE
	_flash.visible = false
	_rifle.add_child(_flash)
	_cab.add_child(CAB.instantiate())
	_helm = HELM.instantiate()
	_cab.add_child(_helm)
	_needle = _cab.find_child("fire", true, false)


# Puts both in view, so that their shaders are compiled before the match.
func warm(cam: Camera3D, slot: int) -> void:
	_paint(slot)
	for node: Node3D in [_rifle, _cab]:
		node.visible = true
		node.global_transform = cam.global_transform * Transform3D(Basis(), Vector3(0.0, -0.9, -0.6) if node == _rifle else Vector3.ZERO)


func _paint(slot: int) -> void:
	if slot == _slot:
		return
	_slot = slot
	var team := BoardView.team(slot)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh == _flash:
			continue
		var part := String(mesh.name)
		var mat := BoardView.material()
		mat.albedo_color = Color(0.1, 0.1, 0.12) if part == "gun" else team.darkened(0.35 if part == "cab" else 0.1) if not BoardView.PARTS.has(part) else BoardView.PARTS[part]
		# It is drawn at another place than it stands, so the shadows there are not its own.
		mat.disable_receive_shadows = true
		if part == "steel" and _rifle.is_ancestor_of(mesh):
			mat.albedo_color = Color(0.3, 0.31, 0.34)
		if BoardView.HOT.has(part):
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The unit seen from inside, or null. Its own model then only throws its shadow.
func enter(unit: Node3D) -> void:
	if unit == _unit:
		return
	if is_instance_valid(_unit):
		_shade(_unit, false)
	_unit = unit
	_raised = 0.0
	_rifle.visible = false
	_cab.visible = false
	_drag = Vector2.ZERO
	_drift = Vector3.ZERO
	_push = 0.0
	_turned = 0.0
	_last_speed = 0.0
	roll = 0.0
	shift = Vector3.ZERO
	punch = 0.0
	kick = 0.0
	if unit != null:
		_shade(unit, true)
		_lean = (unit.get_meta("lean", Basis()) as Basis).get_rotation_quaternion()


func _shade(unit: Node3D, inside: bool) -> void:
	if inside:
		unit.set_meta("inside", true)
	else:
		unit.remove_meta("inside")
	for name: String in (["Model", "Pod"] if unit is Humvee else ["Gun"]):
		var model := unit.get_node_or_null(name)
		if model == null:
			continue
		for mesh: MeshInstance3D in BoardView._meshes(model):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func fired() -> void:
	kick = 1.0
	_flash_left = FLASH_SEC
	_flash.rotation = Vector3(0.0, 0.0, randf() * TAU)
	_flash.scale = Vector3(randf_range(0.1, 0.16), randf_range(0.05, 0.09), randf_range(0.2, 0.3))


# Where a round seems to leave the rifle, far enough out that its trail does not fill the view.
func muzzle(cam: Camera3D) -> Vector3:
	return cam.global_position + cam.global_position.direction_to(_rifle.global_transform * MUZZLE) * 1.6


# The movement of a head on foot. calm is the player's setting for shaking, 0 to 1.
func sway(body: Soldier, yaw: float, pitch: float, aiming: bool, calm: float, delta: float) -> void:
	_clock += delta
	aimed = move_toward(aimed, 1.0 if aiming else 0.0, delta * 6.0)
	_raised = minf(1.0, _raised + delta * 3.0)
	kick *= exp(-delta * 13.0)
	_flash_left -= delta
	punch = kick * 0.013 * calm
	# The rifle lags behind the eyes.
	var turn := Vector2(angle_difference(_last_yaw, yaw), pitch - _last_pitch) / maxf(delta, 0.001)
	_last_yaw = yaw
	_last_pitch = pitch
	_drag = _drag.lerp((turn * 0.014).limit_length(0.075), 1.0 - exp(-delta * 11.0))
	# The body glides on its jet: it leans into the way it goes, and rides a slow swell.
	var speed := Quaternion(Vector3.UP, yaw).inverse() * (body.get_meta("hover_speed", Vector3.ZERO) as Vector3) / Rules.SOLDIER_SPEED
	_drift = _drift.lerp(speed, 1.0 - exp(-delta * 7.0))
	_pace += delta * (2.2 + 5.0 * minf(1.0, _drift.length()))
	roll = -_drift.x * 0.022 * calm
	shift = Vector3(sin(_pace * 0.5) * 0.012 * _drift.length(), sin(_pace) * (0.004 + 0.016 * _drift.length()), 0.0) * calm


func show_rifle(cam: Camera3D, slot: int) -> void:
	_paint(slot)
	_cab.visible = false
	_rifle.visible = true
	_flash.visible = _flash_left > 0.0
	var aim := smoothstep(0.0, 1.0, aimed)
	var loose := 1.0 - 0.8 * aim
	var up := 1.0 - pow(1.0 - _raised, 3.0)
	var at := HIP.lerp(AIMED, aim)
	at += Vector3(sin(_pace * 0.5) * 0.012, absf(cos(_pace * 0.5)) * 0.01 - 0.005, 0.0) * (0.3 + _drift.length()) * loose
	at += Vector3(_drag.x * 0.45 - _drift.x * 0.012, -_drag.y * 0.35, _drift.z * 0.02) * loose
	at += Vector3(0.0, 0.006 * kick * loose, 0.065 * kick)
	at.y -= 0.4 * (1.0 - up)
	var tip := Vector3(_drag.y * 0.9 + kick * (0.075 * loose + 0.01) - 0.8 * (1.0 - up), _drag.x * 1.1 + 0.03 * (1.0 - aim), (_drag.x * 0.8 - _drift.x * 0.09) * loose - 0.05 * (1.0 - aim))
	var fov := lerpf(HIP_FOV, AIM_FOV, aim)
	var wide := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	var small := Transform3D(Basis.from_scale(Vector3(wide, wide, 1.0) * NEAR), Vector3.ZERO)
	_rifle.global_transform = cam.global_transform * small * Transform3D(Basis.from_euler(tip), at) * Transform3D(Basis(), -SIGHT)


# The driver's head, as a place and a turn in the world, before the player looks around.
func seat(ride: Humvee, calm: float, delta: float) -> Transform3D:
	_clock += delta
	_lean = _lean.slerp((ride.get_meta("lean", Basis()) as Basis).get_rotation_quaternion(), 1.0 - exp(-delta * 9.0))
	# Thrown back by the gas, and to the side by a turn.
	var gain := clampf((ride.speed - _last_speed) / maxf(delta, 0.001) / Rules.HUMVEE_ACCEL, -1.5, 1.5)
	_last_speed = ride.speed
	_push = lerpf(_push, gain, 1.0 - exp(-delta * 5.0))
	var rush := absf(ride.speed) / Rules.HUMVEE_SPEED
	var side := _turned * clampf(ride.speed / 6.0, -1.0, 1.0)
	var buzz := sin(_clock * 61.0) * 0.0006 + sin(_clock * 23.0) * 0.0016 * rush + sin(_clock * 9.0) * 0.004 * rush
	shift = Vector3(side * 0.03, buzz, _push * 0.03) * calm
	roll = side * 0.02 * calm
	punch = -_push * 0.008 * calm
	var frame := ride.global_basis.orthonormalized() * Basis(_lean)
	return Transform3D(frame, ride.global_position + frame * ride.eye())


# steer is -1 to the left and 1 to the right.
func show_cab(ride: Humvee, from: Transform3D, steer: float, slot: int, delta: float) -> void:
	_paint(slot)
	_rifle.visible = false
	_cab.visible = true
	(_cab.find_child("hood", true, false) as Node3D).visible = not ride is Mlrs
	_cab.global_transform = Transform3D(from.basis.scaled_local(Vector3.ONE * ride.cab()), from.origin)
	_turned = lerpf(_turned, steer, 1.0 - exp(-delta * 8.0))
	_helm.transform = Transform3D(Basis(Vector3.RIGHT, WHEEL_TILT) * Basis(Vector3.BACK, -_turned * STEER), WHEEL)
	var dial := Basis(Vector3.BACK, lerpf(2.1, -2.1, clampf(absf(ride.speed) / Rules.HUMVEE_SPEED, 0.0, 1.0)))
	_needle.transform = Transform3D(dial, DIAL - dial * DIAL)
