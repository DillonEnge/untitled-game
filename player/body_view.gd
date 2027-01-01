class_name BodyView
extends Node3D

# The body under a player's giant head, the cable from the heart on their side of the table to their chest, and the microphone
# they speak orders into. The cable and the microphone are built around the middle of the table, so the other seat is only a half turn.
# body.glb, see assets/human, is one skin over one skeleton. The body walks in, shakes hands and dies as ceremony.gd says when.
# The limbs are bent to where the hands and feet have to be.
# In between it lives: it breathes as fast as its heart beats, shifts its weight, turns to what it looks at, and drums its fingers.

# The top of the key of the microphone, in mic.sculta, and the way the finger on it points.
const KEY := Vector3(71.0, 5.0, 157.0)
const ALONG := Vector3(-0.3, -0.1, -0.949)
# How far the finger turns down onto the key, and how far that gives.
const PRESS := 0.11
const KEY_GIVES := 1.4
# How thick the tip of a finger is, and how high a waiting one is over its key.
const FINGER_R := 2.3
const WAITS := 1.9
# Where the left hand lies on the rim of the table, along the glass.
const RIM := Vector3(-128.0, 9.0, 194.0)
# How near the first finger comes to the side of the glass, which is 147 from the middle. The others are longer.
const BEFORE_GLASS := 155.0
# Where the two right hands meet, over the middle of the table.
const GRIP := Vector3(0.0, 104.0, 0.0)
# Where the body bends, and where its feet stand.
const HIPS := Vector3(0.0, -20.0, 239.0)
const WAIST := Vector3(0.0, 50.0, 239.0)
const FOOT := Vector3(28.0, -278.2, 246.0)
# How far below the ankle the sole is, and how far ahead of it the ball of the foot, which the heel lifts off over.
const SOLE := Vector2(22.8, 43.0)
# The steps to the table, left and right in turn, the last ones shorter: when each foot comes down, and how far from its place at the table.
# A foot that is down stays where it is, and the body goes over it.
const DOWN: Array[float] = [-0.78, -0.24, 0.3, 0.84, 1.37, 1.89, 2.42, 2.95]
const AWAY: Array[float] = [938.0, 778.0, 618.0, 458.0, 298.0, 140.0, 0.0, 0.0]
const STEP := 160.0
# How long both feet are down at each step.
const BOTH := 0.11
# How long a leg is from the hip to the ankle, nearly straight.
const LEG := 265.0
# How far each finger is bent, from the little one to the first, then the thumb: hanging, lying flat, round a thing, round another hand, and clawed.
const LOOSE: Array[float] = [0.55, 0.5, 0.44, 0.36, 0.75]
const FLAT: Array[float] = [0.2, 0.16, 0.14, 0.12, 0.0]
const SHAKE: Array[float] = [0.42, 0.36, 0.32, 0.3, 0.3]
const CLAW: Array[float] = [1.15, 1.1, 1.05, 1.0, 0.7]
# A thumb and a first finger that hold something thin, with the others out of the way, and before they close.
const PINCH: Array[float] = [0.6, 0.66, 0.74, 0.8, 0.3]
const OPEN_PINCH: Array[float] = [0.45, 0.46, 0.5, 0.5, 0.1]
# From the tip of that finger to the tip of the thumb, in the turn of a left hand, see _palm.
const APART := Vector3(6.4, 0.0, -4.8)
# Where on the glasses it holds them, from the middle of the lens, by their left arm.
const HOLD := Vector3(-23.6, 3.9, 15.0)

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
# How each finger was bent last, by side and number.
var _fingers := {}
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
	# How far ahead the left foot is, and the right arm, which comes a little after. Then how much of a walk it is, and how far the weight is over the right foot.
	var swing := 0.0
	var arms := 0.0
	var stride := 0.0
	var over := 0.0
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
		var walk := _walk(start)
		feet = walk["feet"]
		pitch = walk["pitch"]
		root.z = walk["at"]
		swing = walk["swing"]
		over = walk["over"]
		stride = walk["stride"]
		arms = _walk(start - 0.07)["swing"]
		root.x = 7.0 * over
		# The hips ride as high as the legs let them: highest over a foot that stands, lowest between two.
		root.y = _ride(feet, root) - _ride([FOOT * Vector3(-1.0, 1.0, 1.0), FOOT], Vector3.ZERO)
		twist = 0.19 * swing
		stoop = 0.03 * stride
		reach = smoothstep(Ceremony.WALKED - 0.15, Ceremony.MEET, start) * (1.0 - smoothstep(Ceremony.PART, Ceremony.PART + 0.7, start))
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
	var lower := Transform3D(Basis.IDENTITY, root) * _about(HIPS, Basis(Vector3.UP, -0.1 * swing) * Basis(Vector3.BACK, 0.045 * over) * Basis(Vector3.RIGHT, -stoop))
	var upper := lower * _about(WAIST, Basis(Vector3.RIGHT, -bow) * Basis(Vector3.BACK, -0.05 * over) * Basis(Vector3.UP, twist))
	carry = global_transform * upper * global_transform.affine_inverse()
	rest = global_transform * Transform3D(Basis.looking_at(Vector3(0.93, -0.12, -0.3), Vector3(0.0, 0.0, -1.0)), Vector3(-6.0, 90.0, 62.0))
	# A body that falls has no life of its own, and one that walks moves enough.
	chest = upper * Transform3D.IDENTITY.interpolate_with(_live, 1.0 - fall)
	_put("Lower", lower * _was["Lower"])
	_put("Belly", lower.interpolate_with(chest, 0.5) * _was["Belly"])
	_put("Upper", chest * _was["Upper"])
	# The left hand hangs, lies on the rim of the table, goes to the heart, and is thrown out over the glass.
	# The right hand goes from the handshake straight to the microphone, and does not hang in between.
	var by_mic := desk if start < 0.0 else float(start > Ceremony.MEET)
	# How much an elbow points back, as on a hanging arm, and not out to the side.
	var tucked: Array[float] = [1.0 - desk, (1.0 - by_mic) * (1.0 - reach)]
	var left_hand := _hanging("L", -arms)
	var left_bend := LOOSE.duplicate()
	left_hand = left_hand.interpolate_with(Transform3D(_hand(Vector3(0.85, -0.12, -0.5), Vector3(0.5, 0.0, 0.85)), RIM), desk)
	# Over the edge of the table, not through it.
	left_hand.origin.y += 30.0 * sin(PI * desk)
	left_bend = _between(left_bend, FLAT, desk)
	# Waiting, the fingers drum on the wood now and then, one after the other.
	var drum := smoothstep(0.93, 0.97, sin(_clock * 0.21)) * desk
	for i in 4:
		left_bend[i] -= 0.3 * drum * maxf(0.0, sin(_clock * 13.0 + i * 0.9))
	left_hand = left_hand.interpolate_with(chest * Transform3D(_hand(Vector3(1.0, 0.1, 0.0), Vector3.UP), Vector3(-52.0, 88.0, 199.0)), clutch)
	left_bend = _between(left_bend, CLAW, clutch)
	left_hand = left_hand.interpolate_with(Transform3D(_hand(Vector3(-0.35, -0.02, -1.0), Vector3.RIGHT), Vector3(-104.0, 69.0, 42.0)), fall)
	left_bend = _between(left_bend, LOOSE, fall)
	# It takes the glasses by their left arm, between the thumb and the first finger, and holds on until they sit.
	var held := VisorView.held()
	var shut := VisorView.shut()
	if held > 0.0:
		var visor := global_transform.affine_inverse() * (get_parent().get_node("Visor") as Node3D).global_transform
		left_bend = _between(left_bend, _between(OPEN_PINCH, PINCH, shut), smoothstep(0.0, 0.6, held))
		# From behind while they lie there, and from below before the face, however the head is bent.
		var raised := VisorView.raised()
		var side := visor.basis.orthonormalized() * Vector3(0.85, -0.1, 0.5)
		var grip := Transform3D(_pinching(Vector3(0.6, -0.4, -0.7).slerp(Vector3(0.5, 0.72, -0.48), raised), side), visor * HOLD)
		grip.origin -= grip.basis * (_tip("L", PINCH[3]) + APART * 0.5)
		# Up over the rim on the way there, and out past the ear on the way back.
		var by := sin(PI * held) * (Vector3(0.0, 16.0, 6.0) if shut <= 0.0 and VisorView.raised() <= 0.0 else Vector3(-34.0, 0.0, 0.0))
		left_hand = left_hand.interpolate_with(grip, held)
		left_hand.origin += by
	# The right one greets, and then lies by the microphone with the first finger over the key.
	var right_hand := _hanging("R", arms)
	var right_bend := LOOSE.duplicate()
	var pumps := 5.0 * sin((start - Ceremony.MEET) * TAU * 2.2) * smoothstep(Ceremony.MEET, Ceremony.MEET + 0.2, start) * (1.0 - smoothstep(Ceremony.PART - 0.3, Ceremony.PART, start))
	var ahead_of := ALONG.normalized()
	var left_of := Vector3.UP.cross(ahead_of).normalized()
	right_hand = right_hand.interpolate_with(Transform3D(_hand(ahead_of, left_of), KEY + Vector3.UP * (FINGER_R + WAITS) - _hand(ahead_of, left_of) * _tip("R", 0.0) * 0.97), by_mic)
	right_bend = _between(right_bend, FLAT, by_mic)
	right_bend[3] = lerpf(right_bend[3], PRESS * smoothstep(0.0, 1.0, _on_air), by_mic)
	# Up, and only then over the glass. Back the same way.
	var meets := GRIP + Vector3(6.0, pumps, 25.0)
	var over_glass := smoothstep(0.45, 1.0, reach)
	var from := right_hand.origin
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3.FORWARD, Vector3.UP), meets), smoothstep(0.0, 0.5, reach))
	right_hand.origin = Vector3(lerpf(from.x, meets.x, over_glass), lerpf(from.y, meets.y, smoothstep(0.0, 0.42, reach)), lerpf(from.z, meets.z, over_glass))
	# The fingers turn forward on the way up. Until it is over the glass, their tips stay this side of it.
	var clear := maxf(right_hand.origin.z, BEFORE_GLASS + 8.0 * smoothstep(0.0, 0.06, reach) - (right_hand.basis * _tip("R", 0.0)).z)
	right_hand.origin.z = lerpf(clear, right_hand.origin.z, smoothstep(0.0, 0.25, over_glass))
	# The hands open on the way, and close once they meet.
	right_bend = _between(right_bend, FLAT, reach)
	right_bend = _between(right_bend, SHAKE, smoothstep(Ceremony.MEET - 0.25, Ceremony.MEET, start) * (1.0 - smoothstep(Ceremony.PART - 0.1, Ceremony.PART + 0.2, start)))
	right_hand = right_hand.interpolate_with(Transform3D(_hand(Vector3(0.25, -0.02, -1.0), Vector3.LEFT), Vector3(88.0, 69.0, 12.0)), fall)
	right_bend = _between(right_bend, LOOSE, fall)
	_arm("L", left_hand, left_bend, Vector3(-0.6, -0.5, 0.6).lerp(Vector3(-0.2, 0.0, 1.0), tucked[0]).lerp(Vector3(-0.4, -1.0, 0.1), held), maxf(shut, 0.5 * tucked[0]))
	_arm("R", right_hand, right_bend, Vector3(0.6, -0.5, 0.6).lerp(Vector3(0.2, 0.0, 1.0), tucked[1]).lerp(Vector3(0.3, -1.0, 0.5), smoothstep(0.0, 0.3, reach)).lerp(Vector3(0.9, -0.2, 0.3), smoothstep(0.35, 0.6, reach)), 0.5 * tucked[1])
	for i in 2:
		_leg("L" if i == 0 else "R", lower, feet[i], pitch[i])


# The walk at this moment: where the feet are and how they tip, where the body is, and how it moves over them.
static func _walk(t: float) -> Dictionary:
	var last := DOWN.size() - 1
	var feet: Array[Vector3] = []
	var pitch: Array[float] = []
	for i in 2:
		# The step this foot stands on, and the one it goes to.
		var from := i
		while from + 2 <= last and DOWN[from + 2] <= t:
			from += 2
		var to := mini(from + 2, last - 1 + (i + last + 1) % 2)
		var lift := DOWN[mini(from + 1, last)] + BOTH
		var size := clampf((AWAY[from] - AWAY[to]) / (2.0 * STEP), 0.0, 1.0)
		var came := clampf((AWAY[maxi(from - 2, 0)] - AWAY[from]) / (2.0 * STEP), 0.0, 1.0)
		var part := clampf((t - lift) / (DOWN[to] - lift), 0.0, 1.0) if to > from else 0.0
		# It lands on the heel, lies flat, goes off over the ball of the foot, and the toes come up again on the way.
		var tip := 0.3 * came * (1.0 - smoothstep(DOWN[from], DOWN[from] + 0.12, t))
		tip -= 0.72 * size * smoothstep(lift - 0.3, lift, t) * (1.0 - smoothstep(0.0, 0.55, part))
		tip += 0.3 * size * smoothstep(0.6, 0.95, part)
		var foot := FOOT * Vector3(1.0 if i == 1 else -1.0, 1.0, 1.0)
		foot.x *= lerpf(0.72, 1.0, smoothstep(DOWN[last - 2], DOWN[last], t))
		foot.z += lerpf(AWAY[from], AWAY[to], smoothstep(0.0, 1.0, part))
		# It turns about what is on the ground: the heel, or the ball.
		var sole := Vector3(0.0, -SOLE.x, -SOLE.y if tip < 0.0 else 14.0)
		foot += sole - Basis(Vector3.RIGHT, tip) * sole + Vector3(0.0, 9.0 * size * sin(PI * part), 0.0)
		feet.append(foot)
		pitch.append(tip)
	# The body is halfway between the feet whenever one comes down.
	var k := 1
	while k < last and DOWN[k + 1] <= t:
		k += 1
	var mid := func(i: int) -> float: return (AWAY[clampi(i, 1, last)] + AWAY[clampi(i, 1, last) - 1]) * 0.5
	var when := func(i: int) -> float: return DOWN[clampi(i, 0, last)] + 0.5 * maxf(0.0, i - last)
	var at := 0.0
	var over := 0.0
	var stride := 0.0
	if t < DOWN[last]:
		var span: float = DOWN[k + 1] - DOWN[k]
		at = maxf(0.0, cubic_interpolate_in_time(mid.call(k), mid.call(k + 1), mid.call(k - 1), mid.call(k + 2), (t - DOWN[k]) / span, span, when.call(k - 1) - DOWN[k], when.call(k + 2) - DOWN[k]))
		stride = clampf((AWAY[k - 1] - AWAY[k + 1]) / (2.0 * STEP), 0.0, 1.0)
		# The weight goes over the foot that stands.
		over = sin(PI * (t - DOWN[k]) / span) * (1.0 if k % 2 == 1 else -1.0) * lerpf(0.4, 1.0, stride)
	return {"feet": feet, "pitch": pitch, "at": at, "over": over, "stride": stride, "swing": clampf((feet[1].z - feet[0].z) / STEP, -1.2, 1.2)}


# How high the hips can be over these feet.
func _ride(feet: Array[Vector3], root: Vector3) -> float:
	var high: Array[float] = []
	for i in 2:
		var off := feet[i] - root - _joint("Thigh" + ("L" if i == 0 else "R"))
		high.append(feet[i].y + sqrt(maxf(1.0, LEG * LEG - off.x * off.x - off.z * off.z)))
	# Without a jolt from one leg to the other.
	var near := maxf(0.0, 14.0 - absf(high[0] - high[1])) / 14.0
	return minf(high[0], high[1]) - near * near * 14.0 * 0.25


# A hand that hangs by the side, and swings ahead by this much as the body walks. The elbow bends more on the way ahead.
func _hanging(side: String, ahead: float) -> Transform3D:
	var mirror := -1.0 if side == "L" else 1.0
	var shoulder := _joint("Arm" + side)
	var high := 0.04 + 0.36 * ahead
	var low := high + 0.24 + 0.2 * maxf(0.0, ahead)
	var upper := Vector3(0.17 * mirror, -cos(high), -sin(high)).normalized() * shoulder.distance_to(_joint("Fore" + side))
	var fore := Vector3(0.03 * mirror, -cos(low), -sin(low)).normalized()
	return chest * Transform3D(_hand(fore + Vector3(-0.06 * mirror, 0.0, 0.12), Vector3(-0.25 * mirror, 0.0, -1.0)), shoulder + upper + fore * _joint("Hand" + side).distance_to(_joint("Fore" + side)))


# A left hand whose fingers point this way and whose thumb is on this side of what it pinches.
static func _pinching(fingers: Vector3, thumb: Vector3) -> Basis:
	var way := fingers.normalized()
	var under := (thumb - way * thumb.dot(way)).normalized()
	return _hand(way, under * 0.6 - way.cross(under) * 0.8)


# Where the tips of all fingers of a hand are, in the world, from the thumb on.
func tips(side: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(1, 6):
		var bone := "Finger%d3%s" % [i, side]
		out.append(global_transform * (_frame.get_bone_global_pose(_frame.find_bone(bone)) * (_was[bone] as Transform3D).affine_inverse() * _end(bone)))
	return out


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


# An arm from the shoulder to the fingertips, with the elbow out to that side. The thumb comes this far to the tip of the first finger, as it does to pinch.
func _arm(side: String, to: Transform3D, much: Array[float], out_to: Vector3, pinch := 0.0) -> void:
	var shoulder := _joint("Arm" + side)
	var elbow := _joint("Fore" + side)
	var hand := _joint("Hand" + side)
	# The shoulder follows the arm a little way.
	var root := _joint("Shoulder" + side)
	var follow := Quaternion.IDENTITY.slerp(Quaternion((hand - shoulder).normalized(), (chest.affine_inverse() * to.origin - shoulder).normalized()), 0.16)
	var blade := chest * _about(root, Basis(follow))
	_put("Shoulder" + side, blade * (_was["Shoulder" + side] as Transform3D))
	var from := blade * shoulder
	var joints := _bend(from, to.origin, out_to, elbow.distance_to(shoulder), hand.distance_to(elbow))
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
		# They hang on the hand, so only one that bends anew has to be put in place.
		var bent := [much[i], much[3] if i == 4 and pinch > 0.0 else 0.0, pinch if i == 4 else 0.0]
		if _fingers.get(side + str(i)) == bent:
			continue
		_fingers[side + str(i)] = bent
		_finger(side, i, much[i], palm, to, _tip(side, much[3]) + APART * Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0) if i == 4 and pinch > 0.0 else Vector3.ZERO, pinch)


# Bends a finger toward the palm, this much at the knuckle and about as much at the next two joints. The thumb, which is the last, closes over them.
func _finger(side: String, which: int, much: float, palm: Transform3D, to: Transform3D, meet := Vector3.ZERO, pinch := 0.0) -> Vector3:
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
	# A thumb that pinches turns at its root.
	var aside := Basis.IDENTITY
	if pinch > 0.0 and which == 4:
		aside = Basis(Quaternion.IDENTITY.slerp(Quaternion((_finger(side, which, much, palm, Transform3D.IDENTITY) - at).normalized(), (meet - at).normalized()), pinch))
	# Fingers that close come together.
	var fan := Vector3(0.0, knuckle.y, knuckle.z * clampf(0.6 - much * 0.8, 0.0, 1.0)).normalized()
	for j in 3:
		var bone := name_of + str(j + 1) + side
		var start := into * _joint(bone)
		var end := into * (_end(bone) if j == 2 else _joint(name_of + str(j + 2) + side))
		turn += steps[j]
		var way := (end - start).normalized()
		var now := Transform3D(aside * Basis(Vector3(-1.0, 0.0, -0.8 * mirror).normalized(), turn), at) * Transform3D(Basis.IDENTITY, -start)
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
