extends Node3D

# Past the tip of the nose, in meters from the middle of the head.
const CLEAR := 56.0
# How far the eyes roll up when the player leaves for a soldier's body, and how fast. Past a quarter turn no pupil shows between the lids.
const ROLLED := 1.95
const ROLL_SPEED := 4.0
# Where the neck meets the skull, from the middle of the head, and how far down that it ends in the collar, and where that is in the upper body.
const SKULL := Vector3(0.0, -24.0, 14.0)
const ROOT := Vector3(0.0, -44.0, 14.0)
const COLLAR := Vector3(0.0, 157.0, 242.0)
# How far the neck bends forward and stretches up when the head looks straight down.
const REACH := 24.0
const RISE := 2.0
# Where the lips meet, from the middle of the head, where the jaw turns, and how far it drops to speak.
const LIPS := -16.7
const JAW := Vector3(0.0, -9.0, 1.0)
const SPEAKS := 0.11

# How fast the head turns to what the player looks at. A head has weight, so it is a little late.
const HEED := 11.0
# Seconds for a blink, and the longest wait between two.
const BLINK := 0.16
const WAIT := 6.0
# How far the lids come down. They stand over the eyes like the visor of a helmet.
const SHUT := 1.25
const OPEN := 0.3
# The lids open to the outside of the middle of the eyeballs, and a little below it. An eye that looks straight ahead is turned this far, so that the iris is in the middle of them.
const STRAIGHT := Vector2(-0.06, 0.2)
# How close the eyes can meet, how far they see, and how fast they settle on another distance.
const NEAREST := 25.0
const FARTHEST := 900.0
const SETTLE := 14.0

var _roll := 0.0
# How far the jaw is down, from 0 to 1, for a player who talks.
var _says := 0.0
var _look := Vector3.ZERO
var _clock := randf() * 60.0
var _blink := randf() * WAIT
# Where the eyes dart to, ahead of the head, and when next.
var _dart := Vector2.ZERO
var _rest := 0.0
# One over how far off the thing is that the eyes meet on: how much they cross goes with that.
var _cross := 1.0 / FARTHEST
var _layer := 0
# The head is bone 0, the collar bone 1 and the jaw bone 2. The neck between head and collar is the skin of both.
var _neck: Skeleton3D


func _ready() -> void:
	_neck = Bones.give($Model.find_child("skin", true, false), [Vector3.ZERO, ROOT, JAW], [-1, 0, 0], func(at: Vector3) -> Array:
		# The lips part sharply, and the cheeks only stretch.
		var soft := smoothstep(5.0, 13.0, absf(at.x))
		var jaw := smoothstep(LIPS + 0.2 + 4.0 * soft, LIPS - 0.3 - 9.0 * soft, at.y) * smoothstep(-4.0, -15.0, at.z)
		return [0, 2, jaw] if jaw > 0.0 else [0, 1, smoothstep(SKULL.y + 2.0, ROOT.y + 5.0, at.y + 0.35 * (SKULL.z - at.z))])
	# A giant by the lamp would put half the table in the dark. Players sit in the dim hall, so they also get less light.
	for mesh: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = SkyView.HALL_LAYER


# Local picture of a player: a giant head that stays at its seat.
# It faces the pointer, or the soldier that player is possessing.
func _process(delta: float) -> void:
	var head := get_parent() as FocusHead
	_roll = move_toward(_roll, ROLLED if _is_away(head) else 0.0, ROLL_SPEED * delta)
	_clock += delta
	_blink -= delta
	if _blink < -BLINK:
		_blink = randf_range(1.2, WAIT)
	# The body carries the head: over the table to shake hands, and down on it to die.
	var body := head.get_node("Body") as BodyView
	body.pose()
	var at := body.carry * head.global_position
	var goal := head.aim.lerp(body.gaze, body.stare)
	# A machine without a picture has no time to wait for.
	_look = goal if VisorView.brisk or _look == Vector3.ZERO or body.stare > 0.0 and body.stare < 1.0 else _look.lerp(goal, 1.0 - exp(-delta * HEED))
	var aim := _look
	look_at_from_position(at, aim, Vector3.UP)
	# The jaw drops on every syllable of an order, and as far as a player who really talks is loud.
	_says = move_toward(_says, float(head.loud) / FocusHead.LOUDEST if head.speak_left > 0.0 else 0.0, delta * 9.0)
	var syllable := absf(sin(head.speak_left * 15.0)) if head.speak_left > 0.21 else 0.0
	_neck.set_bone_pose_rotation(2, Quaternion(Vector3.RIGHT, -SPEAKS * maxf(syllable, _says)))
	var hop := 0.0
	if head.emote_left > 0.0:
		var swing := sin(head.emote_left * 14.0)
		match head.emote:
			FocusHead.Emote.NOD:
				rotate_object_local(Vector3.RIGHT, swing * 0.25)
			FocusHead.Emote.SHAKE:
				rotate_object_local(Vector3.UP, swing * 0.35)
			FocusHead.Emote.LAUGH:
				rotate_object_local(Vector3.RIGHT, 0.3)
				hop = absf(swing) * 14.0
	# The head turns on top of the neck. To look down, the neck bends toward the aim, so the chin passes in front of the chest.
	var out := signf(head.global_position.z)
	var down := maxf(0.0, global_basis.z.y)
	var ahead := ((aim - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	var joint := body.carry * (head.global_position + Vector3(0.0, SKULL.y + hop, SKULL.z * out)) + (ahead * REACH + Vector3.UP * RISE) * down
	global_position = joint - global_basis * SKULL
	if body.limp > 0.0:
		global_transform = global_transform.orthonormalized().interpolate_with(body.rest, body.limp)
	_neck.set_bone_pose(1, global_transform.affine_inverse() * body.global_transform * body.chest * Transform3D(Basis.IDENTITY, COLLAR))
	# Last, as the eyes look from where the head has come to be.
	_eyes(body, goal, delta)
	# At the table your camera is inside your own head. It appears once the camera has flown clear of it, but never as you watch your heart stop.
	# Under the table your own legs would stand between the water and what it mirrors.
	var layer := MirrorView.HIDDEN_HALL if _is_mine(head) else SkyView.HALL_LAYER
	if _layer != layer:
		_layer = layer
		for mesh: MeshInstance3D in head.get_node("Body/Model").find_children("*", "MeshInstance3D", true, false):
			mesh.layers = layer
	visible = not _is_mine(head) or Ceremony.closing() < 0.0 and get_viewport().get_camera_3d().global_position.distance_to(global_position) > CLEAR


# The eyes are at the goal before the head is, dart about it, and blink. Away, they roll back under half shut lids, and the dead do not blink.
func _eyes(body: BodyView, goal: Vector3, delta: float) -> void:
	_rest -= delta
	if _rest <= 0.0:
		_rest = randf_range(0.4, 2.2)
		_dart = Vector2(randf_range(-0.07, 0.07), randf_range(-0.045, 0.045))
	var to := global_transform.affine_inverse() * goal
	var turn := Vector2(clampf(asin(clampf(to.normalized().y, -1.0, 1.0)), -0.25, 0.25), clampf(atan2(-to.x, -to.z), -0.4, 0.4)) + Vector2(_dart.y, _dart.x) * (1.0 - body.stare)
	var shut := SHUT * sin(PI * clampf(-_blink / BLINK, 0.0, 1.0)) * (1.0 - body.limp)
	shut = maxf(shut, maxf(0.35 * _roll / ROLLED, 0.55 * body.limp))
	# Both eyes meet on the first thing in the way of the look: crossed for a near one, side by side for a far one.
	var middle := ($Eyes/Left.position + $Eyes/Right.position) * 0.5 as Vector3
	var look := Basis.from_euler(Vector3(turn.x, turn.y, 0.0)) * Vector3.FORWARD
	_cross = lerpf(_cross, 1.0 / clampf(_sight(to_global(middle), global_basis.orthonormalized() * look), NEAREST, FARTHEST), 1.0 - exp(-delta * SETTLE))
	for eye: Node3D in $Eyes.get_children():
		var way := middle + look / _cross - eye.position
		eye.rotation = Vector3(_roll, 0.0, 0.0) if _roll > 0.0 else Vector3(atan2(way.y, Vector2(way.x, way.z).length()) + STRAIGHT.x, atan2(-way.x, -way.z) - STRAIGHT.y * signf(eye.position.x), 0.0)
		var lid := eye.find_child("lid", true, false) as Node3D
		lid.basis = eye.basis.inverse() * Basis(Vector3.RIGHT, OPEN - shut + 0.7 * minf(0.0, turn.x))


# How far a look goes before something stops it: the ground, whatever stands on it, or the head of the other player. Nothing of the glass is in the way, as it has no body.
func _sight(from: Vector3, dir: Vector3) -> float:
	var end: Vector3 = WarView.land(from, dir) if dir.y < -0.02 else from + dir * FARTHEST
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end))
	if not hit.is_empty():
		end = hit["position"]
	for other: FocusHead in Simulated.find_all(FocusHead):
		if other != get_parent():
			var met := Geometry3D.segment_intersects_sphere(from, end, (other.get_node("View") as Node3D).global_position, Rules.HEAD_HALF)
			if not met.is_empty():
				end = met[0]
	return from.distance_to(end)


# Its player is in a soldier's body, or on the way there.
func _is_away(head: FocusHead) -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.slot == head.slot:
			return commander.mode in [Commander.Mode.POSSESSING, Commander.Mode.POSSESSED, Commander.Mode.SPECTATING]
	return false


func _is_mine(head: FocusHead) -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot == head.slot
	return false
