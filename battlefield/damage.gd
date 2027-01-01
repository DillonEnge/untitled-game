class_name Damage

# How a hurt unit shows it: below two thirds of its health it throws sparks, and below about a third it smokes as well.
# A vehicle already smokes a little at the first of these.

const HURT := 0.7
const DIRE := 0.35


# 0 for a sound unit, 1 for a hurt one and 2 for one that is nearly gone.
static func state(left: float) -> int:
	return 2 if left <= DIRE else (1 if left <= HURT else 0)


# left is the part of its health that is left. close is true when the camera looks out of this unit's own head.
static func step(unit: Node3D, left: float, vehicle: bool, close: bool) -> void:
	var worse := state(left)
	var sparks := unit.get_node_or_null("Sparks") as CPUParticles3D
	if sparks == null:
		if worse == 0:
			return
		sparks = _make("Sparks", vehicle)
		unit.add_child(sparks)
		unit.add_child(_make("Smoke", vehicle))
	var smoke := unit.get_node("Smoke") as CPUParticles3D
	# In fits, each unit in its own time.
	var every := 1.7 if worse == 1 else 0.8
	sparks.emitting = worse > 0 and not close and fposmod(Time.get_ticks_msec() * 0.001 + float(unit.get_instance_id() % 97) * 0.37, every) < 0.3
	smoke.emitting = not close and (worse == 2 or (worse == 1 and vehicle))
	var cam := unit.get_viewport().get_camera_3d()
	# From the table a spark or a puff in its true size is too small to see.
	var big := maxf(1.0, cam.global_position.distance_to(unit.global_position) / 45.0) if cam != null else 1.0
	sparks.scale_amount_min = big * 0.6
	sparks.scale_amount_max = big
	smoke.scale_amount_min = minf(big, 2.2) * (0.6 if worse == 1 else 0.8)
	smoke.scale_amount_max = minf(big, 2.2) * (0.9 if worse == 1 else 1.4)


static func _make(kind: String, vehicle: bool) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.name = kind
	made.local_coords = false
	made.emitting = false
	made.direction = Vector3.UP
	made.position = Vector3(0.0, 1.0, -0.8) if vehicle else Vector3(0.0, 0.75, 0.0)
	var fade := Gradient.new()
	if kind == "Sparks":
		var chip := BoxMesh.new()
		chip.size = Vector3(0.035, 0.035, 0.035)
		chip.material = _bright()
		made.mesh = chip
		made.amount = 14
		made.lifetime = 0.45
		made.spread = 85.0
		made.gravity = Vector3(0.0, -9.0, 0.0)
		made.initial_velocity_min = 2.0
		made.initial_velocity_max = 5.0
		fade.set_color(0, Color(3.0, 2.4, 1.2))
		fade.set_color(1, Color(2.4, 0.6, 0.1))
	else:
		var puff := SphereMesh.new()
		puff.radius = 0.36 if vehicle else 0.2
		puff.height = puff.radius * 2.0
		puff.radial_segments = 16
		puff.rings = 8
		puff.material = WarView.smoke_paint()
		made.mesh = puff
		made.amount = 24
		made.lifetime = 2.6 if vehicle else 2.0
		made.spread = 14.0
		made.gravity = Vector3.ZERO
		made.initial_velocity_min = 0.9
		made.initial_velocity_max = 1.7
		var grow := Curve.new()
		grow.max_value = 3.0
		grow.add_point(Vector2(0.0, 0.5))
		grow.add_point(Vector2(1.0, 2.6))
		made.scale_amount_curve = grow
		fade.set_color(0, Color(0.24, 0.23, 0.22, 1.0))
		fade.set_color(1, Color(0.34, 0.33, 0.32, 0.0))
	made.color_ramp = fade
	return made


static func _bright() -> StandardMaterial3D:
	var mat := Fx._glow(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	return mat
