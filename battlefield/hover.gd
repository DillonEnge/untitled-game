class_name Hover

# How units on foot fly: they hover on the jet of soldier.sculta. The jet swings so that it blows away from where the unit is
# pushed, and the body leans into the move. A unit that slows down is pushed back, so its jet swings forward and brakes it.
# Only a show: to the match a unit still stands on the ground.

# The ball the jet turns on, in soldier.sculta.
const BALL := Vector3(0.0, 0.45, 0.0)
const JET: Array[String] = ["jet", "petal", "fire"]
const HEAD: Array[String] = ["plate", "visor", "ear"]
# How far the jet and the body tip at full push, in radians.
const SWING := 0.8
const LEAN := 0.24
# The push at a soldier's full speed, and the push for each meter a second gained in a second.
const CRUISE := 0.75
const THRUST := 0.03
# The sway up and down, in meters.
const BOB := 0.025
# A jump longer than this in one frame is no flight.
const LEAP := 2.0
# Two sit side by side, so they are drawn this much smaller.
const RIDER := 0.75
# Dust shows this near a camera, in meters.
const DUST := 90.0

static var _dust: StandardMaterial3D


# close is true when the camera looks out of this unit's own head, which must then stay where it is.
static func step(unit: Node3D, close: bool, delta: float) -> void:
	var at := unit.global_position
	var way: Vector3 = at - (unit.get_meta("hover_at", at) as Vector3)
	unit.set_meta("hover_at", at)
	way.y = 0.0
	if way.length() > LEAP or delta <= 0.0:
		return
	var was: Vector3 = unit.get_meta("hover_speed", Vector3.ZERO)
	var speed := was.lerp(way / delta, 1.0 - exp(-delta * 9.0))
	unit.set_meta("hover_speed", speed)
	var push := (speed / Rules.SOLDIER_SPEED * CRUISE + (speed - was) / delta * THRUST).limit_length(1.0)
	push = (unit.get_meta("hover_push", Vector3.ZERO) as Vector3).lerp(push, 1.0 - exp(-delta * 10.0))
	unit.set_meta("hover_push", push)
	# In the unit's own directions.
	var local := unit.global_basis.orthonormalized().inverse() * push

	# Each sways in its own time.
	var clock := Time.get_ticks_msec() * 0.001 + float(unit.get_instance_id() % 97)
	var rise := Vector3(0.0, sin(clock * 2.6) * BOB, 0.0)
	var body := Transform3D.IDENTITY if close else _tip(local, LEAN, rise)
	for name: String in ["Model", "Helmet", "HardHat", "Claws", "Gun"]:
		var piece := unit.get_node_or_null(name) as Node3D
		if piece != null:
			piece.transform = body
	# The flame grows with the push, and flickers.
	var flame := 0.75 + 0.5 * push.length() + 0.08 * sin(clock * 47.0) + 0.05 * sin(clock * 71.0)
	# The body carries the jet along, so it turns only the rest.
	var jet := body.affine_inverse() * _tip(local, SWING, rise if not close else Vector3.ZERO)
	var model := unit.get_node("Model")
	_swing(model, jet, flame)
	# From inside, the head would fill the view.
	if not model.has_meta("head"):
		model.set_meta("head", HEAD.map(func(part: String) -> Node: return model.find_child(part, true, false)))
	for part: Node3D in model.get_meta("head"):
		part.visible = not close
	var glow := unit.get_node_or_null("Glow") as Node3D
	if glow != null and glow.visible:
		_swing(glow, jet, flame)
	_blow(unit, at, push.length())
	if unit is Soldier:
		(unit.get_node("Gun") as Node3D).visible = true


# Somebody in a humvee: at a seat, or in the hatch with the rifle. head is where its eyes are, in the unit's own space. The jet is off.
static func ride(unit: Node3D, head: Transform3D, armed: bool, close: bool) -> void:
	var body := head * Transform3D(Basis.from_scale(Vector3.ONE * RIDER), Vector3(0.0, -Rules.EYE_H * RIDER, 0.0))
	for name: String in ["Model", "Helmet", "HardHat", "Claws", "Gun"]:
		var piece := unit.get_node_or_null(name) as Node3D
		if piece != null:
			piece.transform = body
	unit.set_meta("hover_at", unit.global_position)
	unit.set_meta("hover_speed", Vector3.ZERO)
	var gun := unit.get_node_or_null("Gun") as Node3D
	if gun != null:
		gun.visible = armed
	var model := unit.get_node("Model")
	for part: String in JET + HEAD:
		var bit := model.find_child(part, true, false) as Node3D
		if part in HEAD:
			bit.visible = not close
		else:
			bit.scale = Vector3.ONE * 0.001
	var dust := unit.get_node_or_null("Dust") as CPUParticles3D
	if dust != null:
		dust.emitting = false


# Turned about the ball so that its top goes the way of the push and its foot the other way.
static func _tip(push: Vector3, most: float, rise: Vector3) -> Transform3D:
	var turned := Basis()
	if push.length() > 0.001:
		turned = Basis(Vector3.UP.cross(push).normalized(), most * push.length())
	return Transform3D(turned, BALL - turned * BALL + rise)


static func _swing(model: Node, jet: Transform3D, flame: float) -> void:
	if not model.has_meta("jet"):
		model.set_meta("jet", JET.map(func(part: String) -> Node: return model.find_child(part, true, false)))
		# Fire throws no shadow.
		(model.get_meta("jet")[2] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var parts: Array = model.get_meta("jet")
	(parts[0] as Node3D).transform = jet
	(parts[1] as Node3D).transform = jet
	# It grows down from the mouth of the jet.
	const MOUTH := 0.21
	(parts[2] as Node3D).transform = jet * Transform3D(Basis.from_scale(Vector3(1.0, flame, 1.0)), Vector3(0.0, MOUTH * (1.0 - flame), 0.0))


# The jet blows dust off the ground under a unit that moves. There is none over the oil.
static func _blow(unit: Node3D, at: Vector3, push: float) -> void:
	var cam := unit.get_viewport().get_camera_3d()
	var blows := push > 0.25 and cam != null and cam.global_position.distance_to(at) < DUST and absf(Rules.bank(at)) > Rules.RIVER_HX
	var dust := unit.get_node_or_null("Dust") as CPUParticles3D
	if dust == null:
		if not blows:
			return
		dust = _make_dust()
		unit.add_child(dust)
	dust.emitting = blows


static func _make_dust() -> CPUParticles3D:
	if _dust == null:
		_dust = WarView.smoke_paint()
	var puff := SphereMesh.new()
	puff.radius = 0.1
	puff.height = 0.2
	puff.radial_segments = 12
	puff.rings = 6
	puff.material = _dust
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.mesh = puff
	dust.amount = 8
	dust.lifetime = 0.7
	dust.local_coords = false
	dust.direction = Vector3.UP
	dust.spread = 80.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.5
	dust.damping_min = 1.0
	dust.damping_max = 1.5
	var grow := Curve.new()
	grow.max_value = 2.5
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.5))
	dust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.5, 0.44, 0.34, 0.45))
	fade.set_color(1, Color(0.5, 0.44, 0.34, 0.0))
	dust.color_ramp = fade
	dust.position = Vector3(0.0, 0.08, 0.0)
	return dust
