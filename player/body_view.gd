class_name BodyView
extends Node3D

# The body under a player's giant head, the cable from the heart on their side of the table to their chest, the microphone
# they speak orders into, and the arm that lies beside it. All four models are built around the middle of the table, so the other seat is only a half turn.
# The body walks in, shakes hands and dies as ceremony.gd says when. Its limbs are bent to where the hands and feet have to be.

# The knuckle of the finger on the key of the microphone, and the way that finger points. arm.sculta has them.
const KNUCKLE := Vector3(85.5, 6.4, 174.8)
const ALONG := Vector3(-0.616, 0.0, -0.788)
# How far the finger turns down onto the key, and how far that gives.
const PRESS := 0.165
const KEY_GIVES := 1.4
# Where the two right hands meet, over the middle of the table.
const GRIP := Vector3(0.0, 104.0, 0.0)
# Where the body bends, and its joints. body.sculta and pelvis.sculta stand here.
const HIPS := Vector3(0.0, -20.0, 239.0)
const WAIST := Vector3(0.0, 50.0, 239.0)
const SHOULDER := Vector3(58.0, 126.0, 239.0)
const HIP := Vector3(26.0, -40.0, 239.0)
const FOOT := Vector3(26.0, -281.0, 239.0)
# The lengths of an arm and a leg, above and below their middle joint.
const ARM := Vector2(100.0, 85.0)
const LEG := Vector2(125.0, 120.0)
# How far they walk to the table, and how long a step is.
const WAY := 640.0
const STEP := 170.0

# The upper body, from where it stands at rest to where it is now, in the world. The head goes with it.
var carry := Transform3D.IDENTITY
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


func _ready() -> void:
	var cable := $HeartCable
	for mesh: MeshInstance3D in ([cable] if cable is MeshInstance3D else cable.find_children("*", "MeshInstance3D", true, false)):
		mesh.material_override = _glow


func _process(delta: float) -> void:
	var head := get_parent() as FocusHead
	var slot := head.slot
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
	_glow.set_shader_parameter("lean", global_transform.affine_inverse() * carry * global_transform)
	_on_air = move_toward(_on_air, 1.0 if head.speak_left > 0.0 else 0.0, delta * 8.0)
	var down := smoothstep(0.0, 1.0, _on_air)
	var turn := Basis(ALONG.cross(Vector3.UP).normalized(), -PRESS * down)
	($Arm.find_child("finger", true, false) as Node3D).transform = Transform3D(turn, KNUCKLE - turn * KNUCKLE)
	($Mic.find_child("key", true, false) as Node3D).position.y = -KEY_GIVES * down
	var ring := ($Mic.find_child("tally", true, false) as MeshInstance3D).material_override as StandardMaterial3D
	if ring != null:
		ring.emission = Color(1.0, 0.1, 0.05)
		ring.emission_energy_multiplier = _on_air * 2.5


# Bends the body to this moment of the match.
func pose() -> void:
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
			feet[i] += Vector3(0.0, 30.0 * stride * maxf(0.0, -sin(phase * TAU)), left - ahead * STEP * stride)
			swing = ahead * stride if i == 0 else swing
		root.y = -5.0 * stride * absf(swing) * 2.0
		reach = smoothstep(Ceremony.WALKED + 0.1, Ceremony.MEET, start) * (1.0 - smoothstep(Ceremony.PART, Ceremony.PART + 0.7, start))
		desk = smoothstep(Ceremony.PART + 0.4, Rules.OPENING - 0.2, start)
		stoop = 0.4 * reach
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
	var lower := Transform3D(Basis.IDENTITY, root) * _about(HIPS, Basis(Vector3.RIGHT, -stoop))
	var upper := lower * _about(WAIST, Basis(Vector3.RIGHT, -bow) * Basis(Vector3.UP, twist))
	carry = global_transform * upper * global_transform.affine_inverse()
	rest = global_transform * Transform3D(Basis.looking_at(Vector3(0.93, -0.12, -0.3), Vector3(0.0, 0.0, -1.0)), Vector3(-6.0, 90.0, 62.0))
	($Model/Upper as Node3D).transform = upper
	($Model/Lower as Node3D).transform = lower
	# The left hand hangs, goes to the heart, and is thrown out over the glass. The right one also greets, and rests by the microphone.
	var hang := Vector3(84.0, -52.0, 229.0)
	var left_hand := Transform3D(_hand(Vector3.DOWN, Vector3.FORWARD), root + hang * Vector3(-1.0, 1.0, 1.0) + Vector3(0.0, 0.0, swing * 60.0))
	left_hand = left_hand.interpolate_with(upper * Transform3D(_hand(Vector3(1.0, 0.1, 0.0), Vector3.UP), Vector3(-50.0, 86.0, 198.0)), clutch)
	left_hand = left_hand.interpolate_with(Transform3D(_hand(Vector3(-0.35, -0.02, -1.0), Vector3.RIGHT), Vector3(-104.0, 69.0, 42.0)), fall)
	# It holds the glasses by their left end, from below.
	var held := VisorView.held()
	if held > 0.0:
		var visor := (get_parent().get_node("Visor") as Node3D).global_transform
		left_hand = left_hand.interpolate_with(global_transform.affine_inverse() * visor * Transform3D(_hand(Vector3(0.2, 1.0, -0.1), Vector3(0.6, 0.0, 1.0)), Vector3(-38.0, -50.0, 4.0)), held)
	var right_hand := Transform3D(_hand(Vector3.DOWN, Vector3.FORWARD), root + hang - Vector3(0.0, 0.0, swing * 60.0))
	var pumps := 5.0 * sin((start - Ceremony.MEET) * TAU * 2.2) * smoothstep(Ceremony.MEET, Ceremony.MEET + 0.2, start) * (1.0 - smoothstep(Ceremony.PART - 0.3, Ceremony.PART, start))
	right_hand = right_hand.interpolate_with(Transform3D(_hand(ALONG, Vector3.UP.cross(ALONG)), Vector3(103.0, 10.0, 190.0)), desk)
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3.FORWARD, Vector3.UP), GRIP + Vector3(4.5, pumps, 17.0)), reach)
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3(0.25, -0.02, -1.0), Vector3.LEFT), Vector3(88.0, 69.0, 12.0)), fall)
	# The arm that rests by the microphone is a model of its own.
	var resting := desk >= 1.0 and reach <= 0.0 and fall <= 0.0
	($Arm as Node3D).visible = resting
	($Model/ArmR as Node3D).visible = not resting
	_bend($Model/ArmL, upper * (SHOULDER * Vector3(-1.0, 1.0, 1.0)), left_hand, Vector3(-0.8, -0.5, 0.6), ARM, true)
	_bend($Model/ArmR, upper * SHOULDER, right_hand, Vector3(0.8, -0.5, 0.6), ARM, false)
	for i in 2:
		_bend($Model/LegL if i == 0 else $Model/LegR, lower * (HIP * Vector3(-1.0 if i == 0 else 1.0, 1.0, 1.0)), Transform3D(Basis.IDENTITY, feet[i]), Vector3.FORWARD, LEG, false)


static func _about(joint: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, joint - turn * joint)


# A hand whose fingers and thumb point these ways.
static func _hand(fingers: Vector3, thumb: Vector3) -> Basis:
	var y := -fingers.normalized()
	var z := -(thumb - y * thumb.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


# Bends a limb so that it ends there, with its middle joint out to one side. A hand turns on its own, and a foot goes with the shin.
static func _bend(limb: Node3D, from: Vector3, to: Transform3D, side: Vector3, long: Vector2, mirrored: bool) -> void:
	var way := to.origin - from
	var far := clampf(way.length(), absf(long.x - long.y) + 1.0, long.x + long.y - 0.5)
	way = way.normalized()
	var along := (long.x * long.x - long.y * long.y + far * far) / (2.0 * far)
	var out := (side - way * side.dot(way)).normalized() * sqrt(maxf(0.0, long.x * long.x - along * along))
	var joint := from + way * along + out
	var tip := from + way * far
	(limb.get_child(0) as Node3D).transform = Transform3D(_hand(joint - from, Vector3.FORWARD), from)
	(limb.get_child(1) as Node3D).transform = Transform3D(_hand(tip - joint, Vector3.FORWARD), joint)
	if limb.get_child_count() > 2:
		(limb.get_child(2) as Node3D).transform = Transform3D(to.basis * Basis.from_scale(Vector3(-1.0 if mirrored else 1.0, 1.0, 1.0)), tip)
