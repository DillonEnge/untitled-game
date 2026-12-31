extends Node3D

# Past the tip of the nose, in meters from the middle of the head.
const CLEAR := 56.0
# How far the eyes roll up when the player leaves for a soldier's body, and how fast. Past a quarter turn no pupil shows between the lids.
const ROLLED := 1.95
const ROLL_SPEED := 4.0
# Where the neck meets the skull, from the middle of the head, and the height where it leaves the collar.
const SKULL := Vector3(0.0, -24.0, 14.0)
const COLLAR := 130.0
# How far the neck bends forward and stretches up when the head looks straight down.
const REACH := 34.0
const RISE := 6.0
# How high the mouth is, from the middle of the head.
const LIPS := -17.8

var _roll := 0.0
var _layer := 0


func _ready() -> void:
	# A giant by the lamp would put half the table in the dark. Players sit in the dim hall, so they also get less light.
	for mesh: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = SkyView.HALL_LAYER


# Local picture of a player: a giant head that stays at its seat.
# It faces the pointer, or the soldier that player is possessing.
func _process(delta: float) -> void:
	var head := get_parent() as FocusHead
	_roll = move_toward(_roll, ROLLED if _is_away(head) else 0.0, ROLL_SPEED * delta)
	for eye: Node3D in $Eyes.get_children():
		eye.rotation.x = _roll
	# The body carries the head: over the table to shake hands, and down on it to die.
	var body := head.get_node("Body") as BodyView
	body.pose()
	var at := body.carry * head.global_position
	var aim := head.aim.lerp(body.gaze, body.stare)
	look_at_from_position(at, aim, Vector3.UP)
	# The lips part on every syllable of an order. They are thin, so they open about their own middle.
	var part := 1.0 + (2.2 * absf(sin(head.speak_left * 15.0)) if head.speak_left > 0.0 else 0.0)
	var lips := $Model.find_child("lips", true, false) as Node3D
	lips.scale.y = part
	lips.position.y = LIPS * (1.0 - part)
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
		joint = global_transform * SKULL
	var collar := body.carry * Vector3(head.global_position.x, COLLAR, head.global_position.z + SKULL.z * out)
	var turn := Quaternion(Vector3.UP, collar.direction_to(joint))
	($Neck as Node3D).global_transform = Transform3D(Basis(turn) * Basis.from_scale(Vector3(1.0, collar.distance_to(joint), 1.0)), collar)
	# At the table your camera is inside your own head. It appears once the camera has flown clear of it.
	# Under the table your own legs would stand between the water and what it mirrors.
	var layer := MirrorView.HIDDEN_HALL if _is_mine(head) else SkyView.HALL_LAYER
	if _layer != layer:
		_layer = layer
		for mesh: MeshInstance3D in head.get_node("Body/Model").find_children("*", "MeshInstance3D", true, false):
			mesh.layers = layer
	visible = not _is_mine(head) or get_viewport().get_camera_3d().global_position.distance_to(global_position) > CLEAR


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
