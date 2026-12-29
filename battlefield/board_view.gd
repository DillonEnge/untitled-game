class_name BoardView
extends Node3D

const GHOST := Color(1.0, 1.0, 1.0, 0.35)
const GLOW := Color(1.0, 0.95, 0.3, 0.45)
const HEART := Color(0.95, 0.2, 0.45)
# A model's part with one of these names keeps this color. The rest takes the color of what it belongs to.
const PARTS := {
	"steel": Color(0.4, 0.42, 0.46),
	"dark": Color(0.12, 0.12, 0.14),
	"pane": Color(0.16, 0.24, 0.3),
	"light": Color(1.0, 0.95, 0.75),
	"fire": Color(1.0, 0.75, 0.2),
	"bark": Color(0.26, 0.18, 0.12),
	"concrete": Color(0.44, 0.43, 0.4),
	"oil": Color(0.07, 0.03, 0.09),
	"earth": Color(0.25, 0.19, 0.135),
	"plank": Color(0.36, 0.26, 0.17),
	"hair": Color(0.13, 0.115, 0.105),
	"grey": Color(0.36, 0.345, 0.33),
	"lips": Color(0.47, 0.28, 0.24),
	"crease": Color(0.42, 0.27, 0.2),
	"scar": Color(0.86, 0.68, 0.6),
	"stubble": Color(0.5, 0.385, 0.32),
	"white": Color(0.94, 0.93, 0.9),
	"iris": Color(0.22, 0.38, 0.48),
	"pupil": Color(0.02, 0.02, 0.02),
	"valve": Color(0.75, 0.12, 0.08),
	"wheel": Color(0.75, 0.12, 0.08),
	"skin": Color(0.82, 0.62, 0.48),
	"shirt": Color(0.92, 0.92, 0.9),
}
# How far a deployed launcher tips its pod up.
const POD_TILT := 0.75
# A soldier hides its helmet while the camera is this close to its eyes, in meters.
const HELMET_CLEAR := 1.0


func _process(_delta: float) -> void:
	var mine := _my_slot()
	var eye := get_viewport().get_camera_3d().global_position
	_paint($BaseSlot0, _team(0).darkened(0.35))
	_paint($BaseSlot1, _team(1).darkened(0.35))
	for soldier: Soldier in Simulated.find_all(Soldier):
		var seen := _seen(soldier, soldier.team_slot == mine)
		soldier.visible = (seen or soldier.team_slot == mine) and soldier.ride == null
		_paint(soldier, _team(soldier.team_slot))
		# From inside a soldier the camera sits in its helmet.
		(soldier.get_node("Helmet") as Node3D).visible = soldier.helmet and eye.distance_to(soldier.global_position + Vector3(0.0, Rules.EYE_H, 0.0)) > HELMET_CLEAR
	for humvee: Humvee in Simulated.find_all(Humvee):
		_paint(humvee, _team(humvee.slot).darkened(0.1))
	for worker: Worker in Simulated.find_all(Worker):
		var seen := _seen(worker, worker.team_slot == mine)
		worker.visible = seen or worker.team_slot == mine
		_paint(worker, _team(worker.team_slot).darkened(0.25))
	for building: Building in Simulated.find_all(Building):
		_paint(building, Color(0.4, 0.37, 0.33))
	for trench: Trench in Simulated.find_all(Trench):
		# war_view.gd paints the dug one.
		_paint(trench.get_node("Ghost"), GHOST)
	var aimed: Dictionary[int, bool] = {}
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		# The pod turns to the aim as it goes up.
		var pod := mlrs.get_node("Pod") as Node3D
		var to := mlrs.global_basis.inverse() * (mlrs.aim - mlrs.global_position)
		pod.rotation = Vector3(POD_TILT * mlrs.raised, atan2(-to.x, -to.z) * mlrs.raised if mlrs.aimed else 0.0, 0.0)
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
	for heart: Heart in Simulated.find_all(Heart):
		_paint(heart, HEART)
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
	for bridge: Bridge in Simulated.find_all(Bridge):
		_paint(bridge, _team(bridge.slot).lerp(Color(0.75, 0.6, 0.4), 0.6))
	for pipe: Pipe in Simulated.find_all(Pipe):
		_paint(pipe, Color(0.31, 0.16, 0.38) if pipe.flowing() else _team(pipe.slot).lerp(Color(0.31, 0.16, 0.38), 0.5))
	for head: FocusHead in Simulated.find_all(FocusHead):
		_paint(head, _team(head.slot))
		_show_ping(head)


func _show_aim(mlrs: Mlrs) -> void:
	var ring := get_node_or_null("Aim%d" % mlrs.slot) as Node3D
	if ring == null:
		ring = Fx.make_ring(Rules.MLRS_SCATTER, 0.3, _team(mlrs.slot))
		ring.name = "Aim%d" % mlrs.slot
		add_child(ring)
	ring.visible = mlrs.built() and mlrs.aimed
	ring.position = Vector3(mlrs.aim.x, 0.06, mlrs.aim.z)


# A post and a ring in the color of the player who pinged.
func _show_ping(head: FocusHead) -> void:
	var post := get_node_or_null("Ping%d" % head.slot) as Node3D
	if post == null:
		post = Fx.make_ring(5.0, 0.6, _team(head.slot).lightened(0.3))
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


# Your own units stay marked. An enemy shows only with a clear line from this camera.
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
	# glass_view.gd shades it.
	if node.name == "GlassBox":
		return
	if color.a < 1.0:
		# A see-through plan or glow is one color, whatever its parts are.
		pass
	elif PARTS.has(String(node.name)):
		color = PARTS[String(node.name)]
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
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			mat = material()
			# The smoke over the battlefield does not reach the players.
			mat.disable_fog = absf(mesh.global_position.z) > Rules.TABLE_HZ
			mesh.material_override = mat
		if mat.albedo_color != color:
			mat.albedo_color = color
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	for child in node.get_children():
		_paint_parts(child, color)


static func material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.7
	return mat


func _team(slot: int) -> Color:
	return Color(0.2, 0.5, 1.0) if slot == 0 else Color(0.95, 0.28, 0.22)


func _my_slot() -> int:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot
	return 0
