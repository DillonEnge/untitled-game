class_name BodyView
extends Node3D

# The body under a player's giant head, the cable from the heart on their side of the table to their chest, and the microphone
# they speak orders into. The cable and the microphone are built around the middle of the table, so the other seat is only a half turn.
# body.glb, see assets/human, is one skin over one skeleton. The body walks in, shakes hands and dies as ceremony.gd says when.
# The limbs are bent to where the hands and feet have to be.
# In between it lives: it breathes as fast as its heart beats, shifts its weight, turns to what it looks at, and drums its fingers.

# The top of the key of the microphone, in mic.sculta, and the way the finger on it points.
const KEY := Vector3(71.0, 5.0, 157.0)
const ALONG := Vector3(-0.616, -0.1, -0.788)
# How far the finger turns down onto the key, and how far that gives.
const PRESS := 0.11
const KEY_GIVES := 1.4
# How thick the tip of a finger is, and how high a waiting one is over its key.
const FINGER_R := 2.3
const WAITS := 1.9
# Where the left hand lies on the rim of the table.
const RIM := Vector3(-106.0, 9.0, 192.0)
# Where the two right hands meet, over the middle of the table.
const GRIP := Vector3(0.0, 104.0, 0.0)
# Where the body bends, and where its feet stand.
const HIPS := Vector3(0.0, -20.0, 239.0)
const WAIST := Vector3(0.0, 50.0, 239.0)
const FOOT := Vector3(28.0, -278.2, 246.0)
# How far below the ankle the sole is, and how far ahead of it the ball of the foot, which the heel lifts off over.
const SOLE := Vector2(22.8, 43.0)
# How far they walk to the table, and how long a step is.
const WAY := 640.0
const STEP := 170.0
# How far each finger is bent, from the little one to the first, then the thumb: hanging, lying flat, round a thing, round another hand, and clawed.
const LOOSE: Array[float] = [0.55, 0.5, 0.42, 0.32, 0.25]
const FLAT: Array[float] = [0.2, 0.16, 0.14, 0.12, 0.0]
const GRASP: Array[float] = [1.0, 0.95, 0.85, 0.72, 0.5]
const SHAKE: Array[float] = [0.42, 0.36, 0.32, 0.3, 0.3]
const CLAW: Array[float] = [1.15, 1.1, 1.05, 1.0, 0.7]

# The upper body, from where it stands at rest to where it is now, in the world. The head goes with it.
var carry := Transform3D.IDENTITY
# The same with its breath and its sway, in this body.
var chest := Transform3D.IDENTITY
# What the player looks at in place of the board, and how much. Then how far the head has gone limp, and where it comes to lie.
var gaze := Vector3.ZERO
var stare := 0.0
# The middle of the heart that keeps it alive.
var own_heart := Vector3.ZERO
var limp := 0.0
var rest := Transform3D.IDENTITY

var _glow := BoardView.flesh(true, BoardView.HEART)
# How bright the ring on the microphone is, and how far down its key.
var _on_air := 0.0
# How the body sits apart from what the match has it do, and its clock. Only drawn.
var _live := Transform3D.IDENTITY
var _clock := randf() * 60.0
var _breath := randf() * TAU
var _facing := 0.0
var _frame: Skeleton3D
# The skeleton as it stands in body.glb, and how it is bent now, by the names of its bones.
var _was := {}
var _now := {}
# In which frame it was bent last.
var _bent := -1


func _ready() -> void:
	_frame = $Model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in _frame.get_bone_count():
		_was[_frame.get_bone_name(i)] = _frame.get_bone_global_rest(i)
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		# A bent body reaches out of the box of the straight one.
		mesh.extra_cull_margin = 700.0
	var cable := $HeartCable
	for mesh: MeshInstance3D in ([cable] if cable is MeshInstance3D else cable.find_children("*", "MeshInstance3D", true, false)):
		mesh.material_override = _glow


func _process(delta: float) -> void:
	var head := get_parent() as FocusHead
	var slot := head.slot
	_on_air = move_toward(_on_air, 1.0 if head.speak_left > 0.0 else 0.0, delta * 8.0)
	_live_on(head, delta)
	_bent = -1
	pose()
	# The cable beats with the heart, and goes dark when the heart stops.
	var beat := 0.0
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot:
			beat = BoardView.beat(heart)
			# Its end goes where the heart goes.
			_glow.set_shader_parameter("pull", global_basis.inverse() * (heart.get_meta("pull", Vector3.ZERO) as Vector3))
	_glow.set_shader_parameter("beat", beat)
	var start := Ceremony.opening()
	# The cable grows from the heart to the chest once they have shaken hands.
	_glow.set_shader_parameter("grown", smoothstep(Ceremony.PLUG, Rules.OPENING - 0.2, start) if start >= 0.0 else 1.0)
	_glow.set_shader_parameter("lean", chest)
	var down := smoothstep(0.0, 1.0, _on_air)
	($Mic.find_child("key", true, false) as Node3D).position.y = -KEY_GIVES * down
	var ring := ($Mic.find_child("tally", true, false) as MeshInstance3D).material_override as StandardMaterial3D
	if ring != null:
		ring.emission = Color(1.0, 0.1, 0.05)
		ring.emission_energy_multiplier = _on_air * 2.5


# The small things a body does by itself.
func _live_on(head: FocusHead, delta: float) -> void:
	_clock += delta
	# Four beats to a breath. A frightened heart is fast, so its player pants.
	var pace := 60.0
	var life := 1.0
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == head.slot:
			pace = float((heart.get_meta("pulse", {}) as Dictionary).get("pace", 60.0))
			life = Ceremony.life(heart)
	_breath = fmod(_breath + delta * pace / 240.0 * TAU * (0.3 + 0.7 * life), TAU)
	var deep := (1.0 + 0.9 * smoothstep(70.0, 130.0, pace)) * life
	# The shoulders follow the look a little, and late.
	var to := (global_basis.inverse() * (head.aim - head.global_position)) * Vector3(1.0, 0.0, 1.0)
	_facing = lerpf(_facing, clampf(atan2(-to.x, -to.z), -0.9, 0.9) * 0.16 if to.length() > 1.0 else 0.0, 1.0 - exp(-delta * 2.5))
	var sway := sin(_clock * 0.37) + 0.5 * sin(_clock * 0.83 + 2.0)
	var laugh := absf(sin(head.emote_left * 14.0)) if head.emote == FocusHead.Emote.LAUGH and head.emote_left > 0.0 else 0.0
	var lean := Basis.from_euler(Vector3(0.012 * sin(_breath) * deep - 0.05 * _on_air - 0.05 * laugh, _facing, 0.008 * sway))
	_live = Transform3D(Basis.IDENTITY, Vector3(1.4 * sway, 1.1 * sin(_breath) * deep + 3.0 * laugh, 0.0)) * _about(WAIST, lean)


# Bends the body to this moment of the match, once a frame however many ask.
func pose() -> void:
	if _bent == Engine.get_process_frames():
		return
	_bent = Engine.get_process_frames()
	var slot := (get_parent() as FocusHead).slot
	global_transform = Transform3D(Basis(Vector3.UP, PI if slot == 0 else 0.0), Vector3.ZERO)
	var start := Ceremony.opening()
	var end := Ceremony.closing()
	var root := Vector3.ZERO
	var stoop := 0.0
	var bow := 0.0
	var twist := 0.0
	var feet: Array[Vector3] = [FOOT * Vector3(-1.0, 1.0, 1.0), FOOT]
	var swing := 0.0
	var hips := 0.0
	var pitch: Array[float] = [0.0, 0.0]
	# How far the right hand has gone out to the other's, and down to the microphone.
	var reach := 0.0
	var desk := 1.0
	var clutch := 0.0
	var fall := 0.0
	gaze = -FocusHead.seat(slot) * Vector3(1.0, -1.0, 1.0)
	stare = 0.0
	for one: Heart in Simulated.find_all(Heart):
		if one.slot == slot:
			own_heart = one.global_position + ((one.get_meta("body") as HeartBody).place if one.has_meta("body") else HeartBody.MIDDLE)
	if start >= 0.0:
		var part := clampf(start / Ceremony.WALKED, 0.0, 1.0)
		# Slower over the last steps.
		var left := WAY * pow(1.0 - part, 1.5)
		var stride := smoothstep(0.0, 160.0, left)
		root.z = left
		for i in 2:
			var phase := fposmod((WAY - left) / STEP * 0.5 + i * 0.5, 1.0)
			# On the ground for half of the time, where it goes back as fast as the body goes on.
			var ahead := 0.5 - phase * 2.0 if phase < 0.5 else phase * 2.0 - 1.5
			# It lands on the heel, lies flat, and goes off over the ball of the foot, which the toes follow until they clear the floor.
			pitch[i] = stride * (0.34 * (smoothstep(0.78, 0.97, phase) + 1.0 - smoothstep(0.0, 0.1, phase)) - 0.6 * smoothstep(0.34, 0.5, phase) * (1.0 - smoothstep(0.5, 0.72, phase)))
			feet[i] += Vector3(0.0, 20.0 * stride * maxf(0.0, -sin(phase * TAU)), left - ahead * STEP * stride)
			feet[i] += Vector3(0.0, SOLE.y * sin(maxf(0.0, -pitch[i])) + SOLE.x * 0.6 * sin(maxf(0.0, pitch[i])), 0.0)
			swing = ahead * stride if i == 0 else swing
			# The hips pass over the foot that stands.
			root.x += (4.0 if i == 1 else -4.0) * stride * maxf(0.0, sin(phase * TAU))
		root.y = -7.0 * stride * absf(swing) * 2.0
		hips = 0.16 * swing
		twist = -0.3 * swing
		# They look where they go, lean into it, and straighten up as they stop.
		stoop = 0.07 * stride
		reach = smoothstep(Ceremony.WALKED + 0.1, Ceremony.MEET, start) * (1.0 - smoothstep(Ceremony.PART, Ceremony.PART + 0.7, start))
		desk = smoothstep(Ceremony.PART + 0.4, Rules.OPENING - 0.2, start)
		# The right shoulder goes along with the hand.
		stoop += 0.44 * reach
		twist += 0.26 * reach
		stare = 1.0 - smoothstep(Ceremony.SIT, Rules.OPENING, start)
	elif end >= 0.0 and Ceremony.loser() == slot:
		# At their heart, and then ahead.
		gaze = own_heart.lerp(gaze, smoothstep(Ceremony.LOOK, Ceremony.FALL, end))
		stare = smoothstep(0.0, Ceremony.SEES, end)
		clutch = smoothstep(Ceremony.STOPS - 0.4, Ceremony.STOPS + 0.4, end)
		var down := clampf((end - Ceremony.FALL) / (Ceremony.LANDS - Ceremony.FALL), 0.0, 1.0)
		# It falls faster and faster, and gives a little when it lands.
		fall = down * down - 0.06 * maxf(0.0, sin((end - Ceremony.LANDS) * 11.0)) * exp(-(end - Ceremony.LANDS) * 6.0) * float(end > Ceremony.LANDS)
		bow = lerpf(0.16 * clutch + 0.02 * sin(end * 23.0) * clutch, 0.88, fall)
		stoop = lerpf(0.06 * clutch, 0.4, fall)
		twist = 0.12 * fall
		root = Vector3(0.0, 30.0, -28.0) * fall - Vector3(0.0, 6.0, 0.0) * clutch * (1.0 - fall)
		desk = 1.0 - smoothstep(0.0, 0.5, fall)
		limp = fall
		for i in 2:
			feet[i] = feet[i].lerp(feet[i] + Vector3(8.0 if i == 1 else -4.0, 34.0, 26.0 + i * 14.0), fall)
	elif end >= 0.0:
		stare = smoothstep(Ceremony.STOPS, Ceremony.LOOK, end)
	if fall <= 0.0:
		limp = 0.0
	var lower := Transform3D(Basis.IDENTITY, root) * _about(HIPS, Basis(Vector3.UP, hips) * Basis(Vector3.RIGHT, -stoop))
	var upper := lower * _about(WAIST, Basis(Vector3.RIGHT, -bow) * Basis(Vector3.UP, twist))
	carry = global_transform * upper * global_transform.affine_inverse()
	rest = global_transform * Transform3D(Basis.looking_at(Vector3(0.93, -0.12, -0.3), Vector3(0.0, 0.0, -1.0)), Vector3(-6.0, 90.0, 62.0))
	# A body that falls has no life of its own, and one that walks moves enough.
	chest = upper * Transform3D.IDENTITY.interpolate_with(_live, 1.0 - fall)
	_put("Lower", lower * _was["Lower"])
	_put("Belly", lower.interpolate_with(chest, 0.5) * _was["Belly"])
	_put("Upper", chest * _was["Upper"])
	# The left hand hangs, lies on the rim of the table, goes to the heart, and is thrown out over the glass.
	var hang := Vector3(80.0, -50.0, 229.0)
	var left_hand := Transform3D(_hand(Vector3(0.0, -1.0, -0.12 - swing * 0.5), Vector3.FORWARD), chest * (hang * Vector3(-1.0, 1.0, 1.0) + Vector3(0.0, 9.0 * absf(swing), swing * 78.0)))
	var left_bend := LOOSE.duplicate()
	left_hand = left_hand.interpolate_with(Transform3D(_hand(Vector3(0.34, -0.12, -1.0), Vector3(1.0, 0.0, 0.34)), RIM), desk)
	left_bend = _between(left_bend, FLAT, desk)
	# Waiting, the fingers drum on the wood now and then, one after the other.
	var drum := smoothstep(0.93, 0.97, sin(_clock * 0.21)) * desk
	for i in 4:
		left_bend[i] -= 0.3 * drum * maxf(0.0, sin(_clock * 13.0 + i * 0.9))
	left_hand = left_hand.interpolate_with(chest * Transform3D(_hand(Vector3(1.0, 0.1, 0.0), Vector3.UP), Vector3(-52.0, 88.0, 199.0)), clutch)
	left_bend = _between(left_bend, CLAW, clutch)
	left_hand = left_hand.interpolate_with(Transform3D(_hand(Vector3(-0.35, -0.02, -1.0), Vector3.RIGHT), Vector3(-104.0, 69.0, 42.0)), fall)
	left_bend = _between(left_bend, LOOSE, fall)
	# It holds the glasses by their left end, from below.
	var held := VisorView.held()
	if held > 0.0:
		var visor := (get_parent().get_node("Visor") as Node3D).global_transform
		left_hand = left_hand.interpolate_with(global_transform.affine_inverse() * visor * Transform3D(_hand(Vector3(0.2, 1.0, -0.1), Vector3(0.6, 0.0, 1.0)), Vector3(-38.0, -50.0, 4.0)), held)
		left_bend = _between(left_bend, GRASP, held * 0.8)
	# The right one greets, and then lies by the microphone with the first finger over the key.
	var right_hand := Transform3D(_hand(Vector3(0.0, -1.0, -0.12 + swing * 0.5), Vector3.FORWARD), chest * (hang + Vector3(0.0, 9.0 * absf(swing), -swing * 78.0)))
	var right_bend := LOOSE.duplicate()
	var pumps := 5.0 * sin((start - Ceremony.MEET) * TAU * 2.2) * smoothstep(Ceremony.MEET, Ceremony.MEET + 0.2, start) * (1.0 - smoothstep(Ceremony.PART - 0.3, Ceremony.PART, start))
	var ahead_of := ALONG.normalized()
	var left_of := Vector3.UP.cross(ahead_of).normalized()
	right_hand = right_hand.interpolate_with(Transform3D(_hand(ahead_of, left_of), KEY + Vector3.UP * (FINGER_R + WAITS) - _hand(ahead_of, left_of) * _tip("R", 0.0) * 0.97), desk)
	right_bend = _between(right_bend, FLAT, desk)
	right_bend[3] = lerpf(right_bend[3], PRESS * smoothstep(0.0, 1.0, _on_air), desk)
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3.FORWARD, Vector3.UP), GRIP + Vector3(6.0, pumps, 25.0)), reach)
	# The hands open on the way, and close once they meet.
	right_bend = _between(right_bend, FLAT, reach)
	right_bend = _between(right_bend, SHAKE, smoothstep(Ceremony.MEET - 0.25, Ceremony.MEET, start) * (1.0 - smoothstep(Ceremony.PART - 0.1, Ceremony.PART + 0.2, start)))
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3(0.25, -0.02, -1.0), Vector3.LEFT), Vector3(88.0, 69.0, 12.0)), fall)
	right_bend = _between(right_bend, LOOSE, fall)
	_arm("L", left_hand, left_bend)
	_arm("R", right_hand, right_bend)
	for i in 2:
		_leg("L" if i == 0 else "R", lower, feet[i], pitch[i])


# Where the tip of the first finger of the right hand is, in the world.
func fingertip() -> Vector3:
	return global_transform * ((_now["Finger23R"] as Transform3D) * (_was["Finger23R"] as Transform3D).affine_inverse() * _end("Finger23R"))


# Where a wrist is, in the world.
func wrist(side: String) -> Vector3:
	return global_transform * (_now["Hand" + side] as Transform3D).origin


static func _between(from: Array[float], to: Array[float], part: float) -> Array[float]:
	var out: Array[float] = []
	for i in from.size():
		out.append(lerpf(from[i], to[i], part))
	return out


static func _about(joint: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, joint - turn * joint)


# A hand whose fingers and thumb point these ways.
static func _hand(fingers: Vector3, thumb: Vector3) -> Basis:
	var y := -fingers.normalized()
	var z := -(thumb - y * thumb.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


# Where a limb points, with what is behind a bent elbow or before a bent knee turned to -Z.
static func _along(way: Vector3, out: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(_hand(way, out), at)


# Puts a bone there, in this body. Its parents go first.
func _put(bone: String, at: Transform3D) -> void:
	_now[bone] = at
	var i := _frame.find_bone(bone)
	var up := _frame.get_bone_parent(i)
	_frame.set_bone_pose(i, (_now[_frame.get_bone_name(up)] as Transform3D).affine_inverse() * at if up >= 0 else at)


# Takes a bone along with something that stood like this in body.glb and is like that now.
func _take(bone: String, was: Transform3D, now: Transform3D) -> void:
	_put(bone, now * was.affine_inverse() * (_was[bone] as Transform3D))


func _joint(bone: String) -> Vector3:
	return (_was[bone] as Transform3D).origin


# The far end of the last bone of a finger, which is as long again as the one before it.
func _end(bone: String) -> Vector3:
	var middle := _joint(bone.replace("3", "2") if not bone.begins_with("Finger3") else "Finger32" + bone.right(1))
	return _joint(bone) * 2.0 - middle


# A hand in body.glb, as _hand turns one.
func _palm(side: String) -> Transform3D:
	return Transform3D(_hand(_joint("Finger31" + side) - _joint("Hand" + side), _joint("Finger21" + side) - _joint("Finger51" + side)), _joint("Hand" + side))


# An arm from the shoulder to the fingertips.
func _arm(side: String, to: Transform3D, much: Array[float]) -> void:
	var mirror := -1.0 if side == "L" else 1.0
	var shoulder := _joint("Arm" + side)
	var elbow := _joint("Fore" + side)
	var hand := _joint("Hand" + side)
	# The shoulder follows the arm a little way.
	var root := _joint("Shoulder" + side)
	var follow := Quaternion.IDENTITY.slerp(Quaternion((hand - shoulder).normalized(), (chest.affine_inverse() * to.origin - shoulder).normalized()), 0.16)
	var blade := chest * _about(root, Basis(follow))
	_put("Shoulder" + side, blade * (_was["Shoulder" + side] as Transform3D))
	var from := blade * shoulder
	var joints := _bend(from, to.origin, Vector3(0.8 * mirror, -0.5, 0.6), elbow.distance_to(shoulder), hand.distance_to(elbow))
	var out := elbow - Geometry3D.get_closest_point_to_segment(elbow, shoulder, hand)
	_take("Arm" + side, _along(elbow - shoulder, out, shoulder), _along(joints[0] - from, joints[2], from))
	var fore_was := _along(hand - elbow, out, elbow)
	var fore := _along(joints[1] - joints[0], joints[2], joints[0])
	# The two bones of the forearm wind about each other, so the turn of the hand is spread over it.
	var palm := _palm(side)
	var way := (joints[1] - joints[0]).normalized()
	var turn := (to.basis * (fore.basis * fore_was.basis.inverse() * palm.basis).inverse()).get_rotation_quaternion()
	var wound := wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(way), turn.w), -PI, PI)
	_take("Fore" + side, fore_was, _about(joints[0], Basis(way, wound * 0.2)) * fore)
	_take("Wrist" + side, fore_was, _about(joints[0], Basis(way, wound * 0.7)) * fore)
	to.origin = joints[1]
	_take("Hand" + side, palm, to)
	for i in 5:
		_finger(side, i, much[i], palm, to)


# Bends a finger toward the palm, this much at the knuckle and about as much at the next two joints. The thumb, which is the last, closes over them.
func _finger(side: String, which: int, much: float, palm: Transform3D, to: Transform3D) -> Vector3:
	var mirror := -1.0 if side == "L" else 1.0
	var name_of := "Finger%d" % (5 - which)
	var into := palm.affine_inverse()
	var at := into * _joint(name_of + "1" + side)
	var turn := 0.0
	# A flat finger that only presses stays straight.
	var steps: Array[float] = [much, maxf(0.0, much * 1.25 - 0.1), maxf(0.0, much * 0.8 - 0.1)]
	if which == 4:
		steps = [much * 0.5, much * 0.6, much * 0.7]
	var knuckle := into.basis * (_joint(name_of + "2" + side) - _joint(name_of + "1" + side))
	# Fingers that close come together.
	var fan := Vector3(0.0, knuckle.y, knuckle.z * clampf(0.75 - much * 0.6, 0.0, 1.0)).normalized()
	for j in 3:
		var bone := name_of + str(j + 1) + side
		var start := into * _joint(bone)
		var end := into * (_end(bone) if j == 2 else _joint(name_of + str(j + 2) + side))
		turn += steps[j]
		var way := (end - start).normalized()
		var now := Transform3D(Basis(Vector3(-1.0, 0.0, -0.8 * mirror).normalized(), turn), at) * Transform3D(Basis.IDENTITY, -start)
		if which < 4:
			var bent := Basis(Vector3.FORWARD * mirror, turn) * fan
			now = _along(bent, Vector3.FORWARD, at) * _along(way, Vector3.FORWARD, start).affine_inverse()
		if to != Transform3D.IDENTITY:
			_put(bone, to * now * into * (_was[bone] as Transform3D))
		at = now * end
	return at


# Where the tip of the first finger is from the wrist, in the turn of the hand.
func _tip(side: String, much: float) -> Vector3:
	return _finger(side, 3, much, _palm(side), Transform3D.IDENTITY)


# A leg from the hip to the toes.
func _leg(side: String, lower: Transform3D, foot: Vector3, pitch: float) -> void:
	var hip := _joint("Thigh" + side)
	var knee := _joint("Shin" + side)
	var ankle := _joint("Foot" + side)
	var from := lower * hip
	var joints := _bend(from, foot, Vector3(-0.12 if side == "L" else 0.12, 0.0, -1.0), knee.distance_to(hip), ankle.distance_to(knee))
	_take("Thigh" + side, _along(knee - hip, Vector3.FORWARD, hip), _along(joints[0] - from, joints[2], from))
	_take("Shin" + side, _along(ankle - knee, Vector3.FORWARD, knee), _along(joints[1] - joints[0], joints[2], joints[0]))
	var sole := Transform3D(Basis(Vector3.RIGHT, pitch), joints[1]) * Transform3D(Basis.IDENTITY, -ankle)
	_put("Foot" + side, sole * (_was["Foot" + side] as Transform3D))
	# The toes stay on the floor when the heel lifts.
	_put("Toes" + side, sole * _about(_joint("Toes" + side), Basis(Vector3.RIGHT, -0.85 * minf(pitch, 0.0))) * (_was["Toes" + side] as Transform3D))


# Bends a limb of two parts so that it ends there, with its middle joint out to one side. Returns that joint, the end, and which way out the joint is.
static func _bend(from: Vector3, to: Vector3, side: Vector3, high: float, low: float) -> Array[Vector3]:
	var way := to - from
	var far := clampf(way.length(), absf(high - low) + 1.0, high + low - 0.5)
	way = way.normalized()
	var along := (high * high - low * low + far * far) / (2.0 * far)
	var out := (side - way * side.dot(way)).normalized()
	return [from + way * along + out * sqrt(maxf(0.0, high * high - along * along)), from + way * far, out]
