class_name BoardView
extends Node3D

const GHOST := Color(1.0, 1.0, 1.0, 0.35)
const GLOW := Color(1.0, 0.95, 0.3, 0.45)
const HEART := Color(0.78, 0.13, 0.17)
# A model's part with one of these names keeps this color. The rest takes the color of what it belongs to.
# These parts are living tissue, on the hearts and the players.
const TISSUE: Array[String] = ["artery", "vein", "crimson", "coronary"]
const FLESH: Array[String] = ["skin", "lid", "lips", "nail"]
# These parts give off light of their own color, this many times over.
const HOT := {"fire": 3.0, "visor": 0.7, "core": 0.7, "fuel": 0.9, "crude": 0.25, "light": 2.5, "window": 0.7, "tally": 0.0, "screen": 0.3}
# The strokes below are drawn for a beat this long. A faster heart runs through them faster.
const BEAT_SEC := 1.1
# Beats a minute of a heart at rest, slowest and fastest. Each has its own.
const REST := Vector2(54.0, 70.0)
const PARTS := {
	"steel": Color(0.4, 0.42, 0.46),
	"plate": Color(0.62, 0.65, 0.69),
	"visor": Color(0.05, 0.85, 0.8),
	"core": Color(0.05, 0.85, 0.8),
	"jet": Color(0.2, 0.21, 0.24),
	"petal": Color(0.46, 0.41, 0.36),
	"deck": Color(0.13, 0.135, 0.15),
	"tread": Color(0.34, 0.345, 0.37),
	"iron": Color(0.2, 0.205, 0.225),
	"suit": Color(0.23, 0.25, 0.32),
	"shoe": Color(0.07, 0.06, 0.06),
	"button": Color(0.05, 0.05, 0.06),
	"tyre": Color(0.045, 0.045, 0.05),
	"hub": Color(0.3, 0.31, 0.33),
	"dark": Color(0.12, 0.12, 0.14),
	"helm": Color(0.09, 0.09, 0.1),
	"pane": Color(0.16, 0.24, 0.3),
	"clear": Color(0.1, 0.17, 0.2, 0.3),
	"window": Color(1.0, 0.55, 0.18),
	"light": Color(1.0, 0.95, 0.75),
	"fire": Color(1.0, 0.75, 0.2),
	"bark": Color(0.26, 0.18, 0.12),
	"concrete": Color(0.44, 0.43, 0.4),
	"oil": Color(0.07, 0.03, 0.09),
	"earth": Color(0.25, 0.19, 0.135),
	"plank": Color(0.36, 0.26, 0.17),
	"hair": Color(0.13, 0.115, 0.105),
	"lips": Color(0.7, 0.45, 0.38),
	"lid": Color(0.76, 0.54, 0.43),
	"nail": Color(0.9, 0.72, 0.64),
	"valve": Color(0.75, 0.12, 0.08),
	"wheel": Color(0.75, 0.12, 0.08),
	"skin": Color(0.82, 0.62, 0.48),
	"artery": Color(0.86, 0.07, 0.05),
	"vein": Color(0.2, 0.24, 0.55),
	"crimson": Color(0.62, 0.05, 0.14),
	"coronary": Color(1.0, 0.45, 0.2),
	"roof": Color(0.37, 0.17, 0.12),
	"hammer": Color(0.24, 0.25, 0.28),
	"crude": Color(0.42, 0.12, 0.6),
	"fuel": Color(1.0, 0.62, 0.08),
	"ingot": Color(0.72, 0.8, 0.92),
	"key": Color(0.55, 0.12, 0.1),
	"foam": Color(0.17, 0.17, 0.185),
	"tally": Color(0.16, 0.025, 0.02),
	"screen": Color(0.1, 0.85, 0.5),
	"brass": Color(0.8, 0.58, 0.2),
	"shirt": Color(0.92, 0.92, 0.9),
}
# How each part is finished: how much of it is bare metal, how rough it is, and what its surface is like, see grain().
# The rest is satin paint.
const FINISH := {
	"steel": [0.85, 0.34, "scratch"], "plate": [0.7, 0.36, "scratch"], "jet": [0.9, 0.42, "scratch"], "petal": [0.85, 0.5, "scratch"], "iron": [0.6, 0.5, "scratch"],
	"brass": [0.95, 0.28, "scratch"], "gun": [0.6, 0.42, "scratch"], "Gun": [0.6, 0.42, "scratch"], "deck": [0.2, 0.7, "cast"], "tread": [0.1, 0.8, "cast"], "dark": [0.1, 0.62, "cast"],
	"suit": [0.0, 0.85, "weave"], "shirt": [0.0, 0.8, "weave"], "tie": [0.0, 0.42, "weave"], "shoe": [0.0, 0.3, ""], "button": [0.0, 0.35, ""], "foam": [0.0, 1.0, "cast"], "concrete": [0.0, 0.95, "cast"], "earth": [0.0, 1.0, "cast"],
	"bark": [0.0, 1.0, "cast"], "plank": [0.0, 0.85, "cast"], "pane": [0.5, 0.06, ""], "clear": [0.5, 0.06, ""], "visor": [0.2, 0.1, ""],
	"tyre": [0.0, 0.9, "cast"], "hub": [0.7, 0.45, "scratch"], "deposit": [0.8, 0.36, "scratch"], "pickup": [0.9, 0.32, "scratch"], "ingot": [0.95, 0.28, "scratch"], "roof": [0.0, 0.85, "cast"],
	"building": [0.0, 0.95, "cast"], "rocket": [0.4, 0.35, "scratch"], "interceptor": [0.4, 0.35, "scratch"], "hammer": [0.8, 0.45, "scratch"], "fire": [0.0, 1.0, ""], "light": [0.0, 0.3, ""], "screen": [0.0, 0.1, ""],
}
# How far a deployed launcher tips its pod up.
const POD_TILT := Rules.POD_TILT
# A soldier hides its helmet while the camera is this close to its eyes, in meters.
const HELMET_CLEAR := 1.0


func _process(delta: float) -> void:
	var mine := _my_slot()
	var eye := get_viewport().get_camera_3d().global_position
	# On foot the hills, walls and fog that are drawn cover an enemy, as much of it as they reach. One line to its chest cannot tell:
	# with only the head over a rise it would be gone, and shoot from there.
	var on_foot := eye.y < Rules.GLASS_H
	_paint($BaseSlot0, team(0).darkened(0.6))
	_paint($BaseSlot1, team(1).darkened(0.6))
	for soldier: Soldier in Simulated.find_all(Soldier):
		soldier.visible = on_foot or _seen(soldier, soldier.team_slot == mine)
		_paint(soldier, team(soldier.team_slot))
		# From inside a soldier the camera sits in its helmet.
		var inside := eye.distance_to(soldier.global_position + Vector3(0.0, Rules.EYE_H, 0.0)) <= HELMET_CLEAR if soldier.ride == null else soldier.has_meta("inside")
		(soldier.get_node("Helmet") as Node3D).visible = soldier.helmet and not inside
		if soldier.ride != null:
			Damage.step(soldier, 1.0, false, inside)
		elif soldier.visible:
			Hover.step(soldier, inside, delta)
			Damage.step(soldier, float(soldier.hp) / Rules.SOLDIER_HP, false, inside)
	# Whoever joins can get a humvee before the rules.
	var found := Simulated.find_all(Rules)
	var rules: Rules = null if found.is_empty() else found[0]
	for humvee: Humvee in Simulated.find_all(Humvee):
		_paint(humvee, team(humvee.slot).darkened(0.1))
		# It leans with the hill it stands on. Feeling the ground costs time, so one that stands does it only now and then, for a bridge
		# or a ramp built under it.
		if humvee.get_meta("leant_at", Transform3D()) != humvee.global_transform or (Engine.get_process_frames() + humvee.get_index()) % 30 == 0:
			humvee.set_meta("leant_at", humvee.global_transform)
			var lean := humvee.global_basis.orthonormalized().inverse() * WarView.tip(humvee.global_position, humvee.global_basis, Vector2(0.6, 1.2), rules)
			(humvee.get_node("Model") as Node3D).basis = lean
			humvee.set_meta("lean", lean)
		_roll(humvee)
		_seat(humvee)
		if not humvee is Mlrs or (humvee as Mlrs).built():
			Damage.step(humvee, float(humvee.hp) / (Rules.MLRS_HP if humvee is Mlrs else Rules.HUMVEE_HP), true, humvee.has_meta("inside"))
	for worker: Worker in Simulated.find_all(Worker):
		worker.visible = on_foot or _seen(worker, worker.team_slot == mine)
		_paint(worker, team(worker.team_slot).darkened(0.25))
		if worker.visible and worker.ride == null:
			Hover.step(worker, false, delta)
			Damage.step(worker, float(worker.hp) / Rules.SOLDIER_HP, false, false)
	for building: Building in Simulated.find_all(Building):
		_paint(building, Color(0.5, 0.45, 0.35))
	for trench: Trench in Simulated.find_all(Trench):
		# war_view.gd paints the dug one.
		var ghost := trench.get_node("Ghost") as Node3D
		_paint(ghost, GHOST)
		if ghost.visible:
			var lies := WarView.tip(trench.position, trench.basis, Vector2(Rules.TRENCH_STEP * 0.5, 1.2))
			ghost.global_transform = Transform3D(lies, WarView.on_ground(trench.position))
	var aimed: Dictionary[int, bool] = {}
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		# The pod turns to the aim as it goes up.
		var pod := mlrs.get_node("Pod") as Node3D
		var to := mlrs.global_basis.inverse() * (mlrs.aim - mlrs.global_position)
		if not pod.has_meta("seat"):
			pod.set_meta("seat", pod.position)
		var lean: Basis = mlrs.get_meta("lean", Basis())
		var tipped := Basis.from_euler(Vector3(POD_TILT * mlrs.raised, atan2(-to.x, -to.z) * mlrs.raised if mlrs.aimed else 0.0, 0.0))
		pod.transform = Transform3D(lean * tipped, lean * (pod.get_meta("seat") as Vector3))
		_show_aim(mlrs)
		aimed[mlrs.slot] = true
	for slot in [0, 1]:
		if aimed.get(slot, false):
			continue
		var stale := get_node_or_null("Aim%d" % slot) as Node3D
		if stale != null:
			stale.visible = false
	for rocket: Rocket in Simulated.find_all(Rocket):
		_paint(rocket, Color(0.85, 0.85, 0.82))
		# Nose along the arc.
		var along := rocket.target - rocket.start
		along.y += cos(clampf(rocket.age / rocket.flight, 0.0, 1.0) * PI) * PI * Rules.ROCKET_ARC
		(rocket.get_node("Model") as Node3D).look_at(rocket.global_position + along)
	for shot: Interceptor in Simulated.find_all(Interceptor):
		_paint(shot, Color(0.95, 0.96, 1.0))
		(shot.get_node("Model") as Node3D).look_at(shot.global_position + shot.heading())
	# The sound of a beat comes with its first stroke.
	for heart: Heart in Simulated.find_all(Heart):
		_paint(heart, HEART)
		if _pump(heart, delta) and Ceremony.life(heart) > 0.0 and Fx.live != null:
			# The whole case sounds, so it comes from the nearest of its glass and drowns out the rest there. The glass dulls it,
			# until it breaks. From the seat you hear your own farther, which is in your chest.
			var own := heart.slot == mine and eye.y > Rules.GLASS_H
			var middle := heart.global_position + Vector3(0.0, Rules.HEART_HALF.y, 0.0)
			var nearest := eye.clamp(middle - Rules.HEART_HALF, middle + Rules.HEART_HALF)
			Fx.live.play("beat" if heart.glass_hp > 0 else "bare", nearest, 3.5, true, Fx.REACH * (4.0 if own else 1.0))
		if not heart.has_meta("meshes"):
			heart.set_meta("meshes", _meshes(heart.get_node("Model")))
		for mesh: MeshInstance3D in heart.get_meta("meshes"):
			(mesh.material_override as ShaderMaterial).set_shader_parameter("beat", beat(heart))
			(mesh.material_override as ShaderMaterial).set_shader_parameter("squeeze", squeeze(heart))
		# Its front is toward the enemy, and the aorta where the cable takes it over.
		HeartBody.step(heart, delta)
		var glass := heart.get_node_or_null("GlassBox") as Node3D
		if glass != null:
			glass.visible = heart.glass_hp > 0
	for machine: Machine in Simulated.find_all(Machine):
		var forge := machine.kind == 0
		(machine.get_node("Forge") as Node3D).visible = forge
		(machine.get_node("Still") as Node3D).visible = not forge
		_paint(machine, Color(0.9, 0.45, 0.12) if forge else Color(0.92, 0.82, 0.18))
	for dome: Dome in Simulated.find_all(Dome):
		_paint(dome, Color(0.65, 0.85, 0.95))
	for deposit: Deposit in Simulated.find_all(Deposit):
		_paint(deposit, Color(0.55, 0.62, 0.72) if deposit.remaining > 0 else Color(0.25, 0.26, 0.28))
	for pile: Pickup in Simulated.find_all(Pickup):
		_paint(pile, Color(0.72, 0.58, 0.28))
	for box: ArmsBox in Simulated.find_all(ArmsBox):
		_paint(box, team(box.slot))
	for bridge: Bridge in Simulated.find_all(Bridge):
		_paint(bridge, team(bridge.slot).darkened(0.15))
	for pipe: Pipe in Simulated.find_all(Pipe):
		_paint(pipe, Color(0.31, 0.16, 0.38) if pipe.flowing() else team(pipe.slot).lerp(Color(0.31, 0.16, 0.38), 0.5))
	for head: FocusHead in Simulated.find_all(FocusHead):
		_paint(head, team(head.slot))
		_show_ping(head)


# Where the eyes of one in the hatch are in the world, and how the humvee leans there.
static func in_hatch(soldier: Soldier) -> Transform3D:
	var ride := soldier.ride
	var tip := ride.global_basis.orthonormalized() * (ride.get_meta("lean", Basis()) as Basis)
	return Transform3D(tip, ride.global_position + tip * ride.hatch(soldier) + Vector3(0.0, Rules.EYE_H, 0.0))


# Puts everybody aboard where they are: those in the hatch, and the rest on the seats. The player at the wheel sees none of them.
static func _seat(humvee: Humvee) -> void:
	var up := humvee.gunners()
	var aboard: Array[Node3D] = []
	for one in humvee.sitters():
		aboard.append(one)
	for one in humvee.hands():
		aboard.append(one)
	for hatch: Node3D in humvee.find_children("clear_hatch", "Node3D", true, false):
		hatch.visible = up.is_empty()
	for unit: Node3D in aboard:
		# The cab of a launcher is closed.
		if humvee.has_meta("inside") or humvee is Mlrs:
			unit.visible = false
			continue
		var tip := humvee.global_basis.orthonormalized() * (humvee.get_meta("lean", Basis()) as Basis)
		var at := Transform3D(tip, humvee.global_position + tip * humvee.head(aboard.find(unit)))
		Hover.ride(unit, unit.global_transform.affine_inverse() * at, false, false)
	for soldier in up:
		soldier.visible = soldier.visible and not humvee.has_meta("inside")
		Hover.ride(soldier, Transform3D(Basis(), soldier.global_basis.inverse() * (in_hatch(soldier).origin - soldier.global_position)), true, soldier.has_meta("inside"))


# Turns the wheels as far as the ground went by under them.
static func _roll(humvee: Humvee) -> void:
	var at := humvee.global_position
	var gone: Vector3 = at - (humvee.get_meta("rolled_at", at) as Vector3)
	_flatten(humvee)
	humvee.set_meta("rolled_at", at)
	if gone == Vector3.ZERO or gone.length() > 3.0:
		return
	if not humvee.has_meta("wheels"):
		humvee.set_meta("wheels", humvee.find_children("tyre_*", "Node3D", true, false) + humvee.find_children("hub_*", "Node3D", true, false))
	var turn := gone.dot(humvee.global_basis.z) / (0.4 if humvee is Mlrs else 0.3)
	for wheel: Node3D in humvee.get_meta("wheels"):
		wheel.rotate_x(turn)


# A flat tyre is gone down to the rim.
static func _flatten(humvee: Humvee) -> void:
	if int(humvee.get_meta("flats", 0)) == humvee.flats:
		return
	humvee.set_meta("flats", humvee.flats)
	var names := ["front", "rear"] if humvee.axles().size() == 2 else ["front", "mid", "rear"]
	for i in names.size() * 2:
		var tyre := humvee.find_child("tyre_%s_%s" % [names[i / 2], "l" if i % 2 == 0 else "r"], true, false) as Node3D
		var turn := tyre.basis.orthonormalized()
		tyre.basis = turn.scaled_local(Vector3(1.15, 0.78, 0.78)) if humvee.flats >> i & 1 else turn


# Runs a heart on, and says whether a beat starts now. Its pace follows what its player goes through: it jumps when the case or the
# heart is hit and calms down after, stays up while they are out there in a unit, and rises as the case and the heart give way.
# It also drifts with their breath, and no two beats are quite as long.
static func _pump(heart: Heart, delta: float) -> bool:
	var pulse: Dictionary = heart.get_meta("pulse", {})
	if pulse.is_empty():
		var rest := randf_range(REST.x, REST.y)
		pulse = {"rest": rest, "pace": rest, "phase": randf(), "odd": 1.0, "fear": 0.0, "breath": randf() * TAU, "whole": heart.glass_hp + heart.hp}
		heart.set_meta("pulse", pulse)
	var whole := heart.glass_hp + heart.hp
	pulse.fear = minf(1.0, float(pulse.fear) * exp(-delta / 9.0) + 0.12 * maxf(0.0, float(pulse.whole) - whole))
	pulse.whole = whole
	var strain := 0.6 * float(pulse.fear) + 0.3 * (1.0 - float(heart.glass_hp) / Rules.GLASS_HP) + 0.3 * (1.0 - float(heart.hp) / Rules.HEART_HP)
	for player: Commander in Simulated.find_all(Commander):
		if player.slot == heart.slot and player.mode == Commander.Mode.POSSESSED:
			strain += 0.35
	# It takes a moment to speed up, and longer to settle.
	var goal := float(pulse.rest) * (1.0 + minf(strain, 1.2)) * (0.4 + 0.6 * Ceremony.life(heart))
	pulse.pace = lerpf(float(pulse.pace), goal, 1.0 - exp(-delta * (1.2 if goal > float(pulse.pace) else 0.3)))
	pulse.breath = fmod(float(pulse.breath) + delta * TAU / 4.7, TAU)
	pulse.phase = float(pulse.phase) + delta * float(pulse.pace) / 60.0 * float(pulse.odd) * (1.0 + 0.07 * sin(float(pulse.breath)))
	if float(pulse.phase) < 1.0:
		return false
	pulse.phase = fmod(float(pulse.phase), 1.0)
	pulse.odd = randf_range(0.94, 1.06)
	return true


# How far a heart is into its beat, in seconds of BEAT_SEC.
static func _since(heart: Heart) -> float:
	return float((heart.get_meta("pulse", {}) as Dictionary).get("phase", 0.5)) * BEAT_SEC


# How hard a heart glows now: two strokes and a rest. A dead one is dark.
static func beat(heart: Heart) -> float:
	var life := Ceremony.life(heart)
	if life <= 0.0:
		return 0.0
	var since := _since(heart)
	return (0.25 + exp(-since * 7.0) + 0.6 * exp(-absf(since - 0.28) * 14.0)) * life


# How far the lower and the upper chambers of a heart are pressed together now, 0 to 1. The upper ones go first and fill the lower.
static func squeeze(heart: Heart) -> Vector2:
	var life := Ceremony.life(heart)
	if life <= 0.0:
		return Vector2.ZERO
	var since := _since(heart)
	var left := BEAT_SEC - since
	return Vector2(smoothstep(0.0, 0.12, since) * (1.0 - smoothstep(0.26, 0.55, since)), smoothstep(0.3, 0.17, left) * smoothstep(0.0, 0.1, left)) * life


static func _meshes(node: Node) -> Array[Node]:
	return [node] if node is MeshInstance3D else node.find_children("*", "MeshInstance3D", true, false)


func _show_aim(mlrs: Mlrs) -> void:
	var ring := get_node_or_null("Aim%d" % mlrs.slot) as Node3D
	if ring == null:
		ring = Fx.make_ring(Rules.MLRS_SCATTER, 0.3, team(mlrs.slot))
		ring.name = "Aim%d" % mlrs.slot
		add_child(ring)
	ring.visible = mlrs.built() and mlrs.aimed
	ring.position = Vector3(mlrs.aim.x, 0.06, mlrs.aim.z)


# A post and a ring in the color of the player who pinged.
func _show_ping(head: FocusHead) -> void:
	var post := get_node_or_null("Ping%d" % head.slot) as Node3D
	if post == null:
		post = Fx.make_ring(5.0, 0.6, team(head.slot).lightened(0.3))
		post.name = "Ping%d" % head.slot
		var pole := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5, 14.0, 0.5)
		pole.mesh = box
		pole.material_override = (post as MeshInstance3D).material_override
		pole.position.y = 7.0
		post.add_child(pole)
		add_child(post)
	post.visible = head.ping_left > 0.0
	post.position = head.ping_at + Vector3(0.0, 0.08, 0.0)
	var beat := 1.0 + 0.25 * sin(head.ping_left * 10.0)
	post.scale = Vector3(beat, 1.0, beat)


# Your own units always show. From the table an enemy shows only with a clear line from this camera.
# Measuring the air on each line costs time, so each enemy is looked at on every fifth frame.
func _seen(unit: Node3D, own: bool) -> bool:
	if own:
		return true
	if unit.has_meta("seen") and (Engine.get_process_frames() + unit.get_index()) % 5 != 0:
		return unit.get_meta("seen")
	var seen := true
	for rules: Rules in Simulated.find_all(Rules):
		seen = rules.clear_line(get_viewport().get_camera_3d().global_position, ((unit as Soldier).seen_at() if unit is Soldier else unit.global_position) + Vector3(0.0, 0.6, 0.0))
	unit.set_meta("seen", seen)
	return seen


# Walking through all the parts costs time, so only a new color does it. All parts must be there when this first runs.
func _paint(node: Node, color: Color) -> void:
	if node.get_meta("paint", Color.TRANSPARENT) != color:
		node.set_meta("paint", color)
		_paint_parts(node, color)


func _paint_parts(node: Node, color: Color) -> void:
	# A part that comes more than once has its place behind the name: tyre_front.
	var part := String(node.name)
	if not PARTS.has(part):
		part = part.get_slice("_", 0)
	# glass_view.gd shades the one, and visor_view.gd the other.
	if node.name == "GlassBox" or node.name == "lens":
		return
	if color.a < 1.0:
		# A see-through plan or glow is one color, whatever its parts are.
		pass
	elif PARTS.has(part):
		color = PARTS[part]
	elif node.name == "Glow":
		color = GLOW
	elif node.name == "Ghost":
		color = GHOST
	elif node.name == "Gun":
		color = Color(0.1, 0.1, 0.12)
	elif node.name == "Helmet":
		color = Color(0.29, 0.33, 0.18)
	elif node.name == "HardHat":
		color = Color(1.0, 0.76, 0.05)
	elif node.name == "HeartCable":
		color = HEART
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		var mesh := node as GeometryInstance3D
		var in_hall := absf(mesh.global_position.z) > Rules.TABLE_HZ or owner_is_head(mesh)
		# The models in assets/human have their paint on their points.
		var has_paint := in_hall and mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh is ArrayMesh and ((mesh as MeshInstance3D).mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0
		if mesh.material_override == null and (color == HEART or String(node.name) in TISSUE or in_hall and String(node.name) in FLESH):
			mesh.material_override = flesh(in_hall, color, has_paint)
		if mesh.material_override == null and in_hall and String(node.name) in ["hair", "eyeball"]:
			var strands := ShaderMaterial.new()
			strands.shader = preload("res://battlefield/hair.gdshader") if node.name == "hair" else preload("res://battlefield/eye.gdshader")
			mesh.material_override = strands
		if mesh.material_override is ShaderMaterial:
			return
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			mat = material(part, 300.0 if in_hall else 1.0)
			# The smoke over the battlefield does not reach the players.
			mat.disable_fog = in_hall
			if has_paint:
				painted(mat)
			if HOT.has(String(node.name)) and color.a >= 1.0:
				mat.emission_enabled = true
				mat.emission = color
				mat.emission_energy_multiplier = HOT[String(node.name)]
			mesh.material_override = mat
		if mat.albedo_color != color:
			mat.albedo_color = color
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	for child in node.get_children():
		_paint_parts(child, color)


# For the models in assets/human. The cloth is woven along its cut, so that it goes with the body.
static func painted(mat: StandardMaterial3D) -> StandardMaterial3D:
	mat.vertex_color_use_as_albedo = true
	mat.uv1_triplanar = false
	mat.uv1_scale = Vector3.ONE * 16.0
	return mat


# size is how many units a human meter is here: the players are giants.
static func material(part := "", size := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var finish: Array = FINISH.get(part, [0.15, 0.44, "paint"])
	mat.metallic = finish[0]
	mat.roughness = finish[1]
	# Light along the outline lifts a unit off the ground behind it.
	mat.rim_enabled = true
	mat.rim = 0.45
	mat.rim_tint = 0.4
	if finish[2] != "":
		mat.normal_enabled = true
		mat.normal_texture = grain(finish[2])
		mat.normal_scale = {"scratch": 0.25, "cast": 0.35, "paint": 0.07, "weave": 0.5}[finish[2]]
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * {"scratch": 1.6, "cast": 1.3, "paint": 2.6, "weave": 9.0}[finish[2]] / size
	return mat


static var _grains := {}
static var _bumps := {}


# The small unevenness of a surface, as a picture that repeats: brushed metal, rough cast paint, woven cloth or turf.
static func grain(kind: String) -> Texture2D:
	if not _grains.has(kind):
		var slopes := bumps(kind).get_image()
		slopes.clear_mipmaps()
		slopes.bump_map_to_normal_map(9.0 if kind in ["cast", "paint"] else 6.0)
		slopes.generate_mipmaps()
		_grains[kind] = ImageTexture.create_from_image(slopes)
	return _grains[kind]


# How high the surface is at each point of the same picture.
static func bumps(kind: String) -> ImageTexture:
	if not _bumps.has(kind):
		var wide := 512 if kind == "turf" else 256
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.fractal_octaves = 5 if kind == "turf" else 4
		noise.frequency = 0.03
		var high := noise.get_seamless_image(wide, wide)
		if kind in ["scratch", "weave"]:
			var fine := high.duplicate() as Image
			for x in wide:
				for y in wide:
					var up := 0.0
					if kind == "weave":
						# Twill: threads that pass over two and under two, one further on in each row.
						up = 0.5 + 0.35 * sin((x + y) * TAU / 8.0) * (0.6 + 0.4 * sin((x - y) * TAU / 4.0)) + 0.15 * fine.get_pixel(x, y).r
					else:
						# Long thin lines, each at its own depth.
						up = 0.6 * fine.get_pixel(x / 16, y * 5 % wide).r + 0.4 * fine.get_pixel(x, y).r
					high.set_pixel(x, y, Color(up, up, up))
		high.generate_mipmaps()
		_bumps[kind] = ImageTexture.create_from_image(high)
	return _bumps[kind]


static func flesh(in_hall: bool, color: Color, face := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/skin.gdshader") if in_hall else preload("res://battlefield/heart.gdshader")
	mat.set_shader_parameter("paint", color)
	mat.set_shader_parameter("thin", 0.3 if in_hall and color != HEART else 0.55)
	if in_hall:
		mat.set_shader_parameter("face", 1.0 if face else 0.0)
	return mat


static func owner_is_head(mesh: Node) -> bool:
	var up := mesh.get_parent()
	while up != null and not up is FocusHead:
		up = up.get_parent()
	return up != null


static func team(slot: int) -> Color:
	return Color(0.2, 0.5, 1.0) if slot == 0 else Color(1.0, 0.5, 0.05) if Ui.orange else Color(0.95, 0.28, 0.22)


func _my_slot() -> int:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot
	return 0
