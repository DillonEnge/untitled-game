extends Node3D

const GLASS := Color(0.75, 0.85, 0.95, 0.18)
const GHOST := Color(1.0, 1.0, 1.0, 0.35)
const GLOW := Color(1.0, 0.95, 0.3, 0.45)
const GRID := 5.0
# On foot, labels farther than this only pile up on the horizon.
const READ_RANGE := 40.0
# Each meter the camera is up adds this much, so the whole table reads from the seat and labels drop out one by one on the way down.
const READ_RISE := 2.5

var _read_range := 0.0


func _ready() -> void:
	# A floor grid, so distance and speed read from the table and on foot.
	var tile := Image.create(64, 64, false, Image.FORMAT_RGB8)
	tile.fill(Color.WHITE)
	tile.fill_rect(Rect2i(0, 0, 64, 2), Color(0.55, 0.55, 0.55))
	tile.fill_rect(Rect2i(0, 0, 2, 64), Color(0.55, 0.55, 0.55))
	tile.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	mat.albedo_texture = ImageTexture.create_from_image(tile)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / GRID
	for mesh: MeshInstance3D in $Table.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat


func _process(_delta: float) -> void:
	var mine := _my_slot()
	_read_range = READ_RANGE + get_viewport().get_camera_3d().global_position.y * READ_RISE
	_paint(get_node_or_null("Table"), Color(0.16, 0.17, 0.19))
	_paint_base($BaseSlot0, 0, mine)
	_paint_base($BaseSlot1, 1, mine)
	for soldier: Soldier in Simulated.find_all(Soldier):
		var seen := _seen(soldier, soldier.team_slot == mine)
		soldier.visible = (seen or soldier.team_slot == mine) and soldier.ride == null
		_paint(soldier, _team(soldier.team_slot))
		if soldier.ride != null:
			continue
		var mark := "SOLDIER %d" % soldier.hp
		for commander: Commander in Simulated.find_all(Commander):
			if commander.is_owner and commander.selected == soldier:
				mark = "SOLDIER %d SEL" % soldier.hp
		_tag(soldier, mark, Vector3(0.0, 1.2, 0.0), _team(soldier.team_slot).lightened(0.45), false, seen)
	for humvee: Humvee in Simulated.find_all(Humvee):
		_paint(humvee, _team(humvee.slot).darkened(0.1))
		var mark := "HUMVEE %d" % humvee.hp
		if humvee.driver != null:
			mark = "HUMVEE %d DRIVE" % humvee.hp
		for commander: Commander in Simulated.find_all(Commander):
			if commander.is_owner and commander.selected_ride == humvee:
				mark += " SEL"
		_tag(humvee, mark, Vector3(0.0, 2.0, 0.0), _team(humvee.slot).lightened(0.45))
	for worker: Worker in Simulated.find_all(Worker):
		var seen := _seen(worker, worker.team_slot == mine)
		worker.visible = seen or worker.team_slot == mine
		_paint(worker, _team(worker.team_slot).darkened(0.25))
		_tag(worker, "WORKER %d %s" % [worker.hp, Worker.Job.find_key(worker.job)], Vector3(0.0, 1.2, 0.0), _team(worker.team_slot).lightened(0.45), false, seen)
	for building: Building in Simulated.find_all(Building):
		_paint(building, Color(0.42, 0.4, 0.36))
		_tag(building, "BUILDING", Vector3(0.0, 5.0, 0.0))
	for tree: BoardTree in Simulated.find_all(BoardTree):
		_paint(tree, Color(0.22, 0.38, 0.2))
		_tag(tree, "TREE", Vector3(0.0, 5.0, 0.0))
	for trench: Trench in Simulated.find_all(Trench):
		_paint(trench, Color(0.36, 0.32, 0.24))
		var mark := "TRENCH"
		if not trench.built():
			mark = "TRENCH PLAN %d/%d METAL" % [trench.metal, Rules.TRENCH_COST]
		_tag(trench, mark, Vector3(0.0, 2.0, 0.0))
	var aimed: Dictionary[int, bool] = {}
	for mortar: Mortar in Simulated.find_all(Mortar):
		_paint(mortar, _team(mortar.slot).darkened(0.2))
		var mark := "MORTAR PLAN %d/%d METAL" % [mortar.metal, Rules.MORTAR_COST]
		if mortar.built():
			mark = "MORTAR %d" % mortar.hp if mortar.crewed() else "MORTAR %d NO CREW" % mortar.hp
		_tag(mortar, mark, Vector3(0.0, 2.8, 0.0))
		_show_aim(mortar)
		aimed[mortar.slot] = mortar.built() and (mortar.aimed or _aiming(mortar.slot))
	for slot in [0, 1]:
		if aimed.get(slot, false):
			continue
		var stale := get_node_or_null("Aim%d" % slot) as Node3D
		if stale != null:
			stale.visible = false
	for shell: Shell in Simulated.find_all(Shell):
		_paint(shell, Color(0.15, 0.15, 0.16))
	for heart: Heart in Simulated.find_all(Heart):
		_paint(heart, Color(0.95, 0.2, 0.45))
		var glass := heart.get_node_or_null("GlassBox") as Node3D
		if glass != null:
			glass.visible = heart.glass_hp > 0
		var mark := "HEART %d" % heart.hp
		if heart.glass_hp > 0:
			mark = "HEART %d GLASS %d" % [heart.hp, heart.glass_hp]
		_tag(heart, mark, Vector3(0.0, 3.6, 0.0))
	for machine: Machine in Simulated.find_all(Machine):
		var forge := machine.kind == 0
		_paint(machine, Color(0.9, 0.45, 0.12) if forge else Color(0.92, 0.82, 0.18))
		_tag(machine, "%s %d" % ["FORGE" if forge else "STILL", machine.hp], Vector3(0.0, 3.0, 0.0))
	for dome: Dome in Simulated.find_all(Dome):
		_paint(dome, Color(0.65, 0.85, 0.95))
		_tag(dome, "DOME %d" % dome.ammo, Vector3(0.0, 1.6, 0.0))
	for deposit: Deposit in Simulated.find_all(Deposit):
		_paint(deposit, Color(0.55, 0.62, 0.72) if deposit.remaining > 0 else Color(0.25, 0.26, 0.28))
		_tag(deposit, "METAL %d" % deposit.remaining, Vector3(0.0, 1.5, 0.0))
	for pile: Pickup in Simulated.find_all(Pickup):
		_paint(pile, Color(0.72, 0.58, 0.28))
		var mark := "DROP"
		if pile.metal > 0 and pile.oil > 0:
			mark = "DROP METAL %d OIL %d" % [pile.metal, pile.oil]
		elif pile.metal > 0:
			mark = "DROP METAL %d" % pile.metal
		elif pile.oil > 0:
			mark = "DROP OIL %d" % pile.oil
		_tag(pile, mark, Vector3(0.0, 0.8, 0.0))
	for river: OilRiver in Simulated.find_all(OilRiver):
		_paint(river, Color(0.45, 0.2, 0.6))
		_tag(river, "OIL", Vector3(0.0, 0.3, 0.0))
	for bridge: Bridge in Simulated.find_all(Bridge):
		_paint(bridge, _team(bridge.slot).lerp(Color(0.75, 0.6, 0.4), 0.6))
		_tag(bridge, "BRIDGE %d" % bridge.hp if bridge.built() else "BRIDGE PLAN %d/%d METAL" % [bridge.metal, Rules.BRIDGE_COST], Vector3(0.0, 0.3, 0.0), _team(bridge.slot).lightened(0.45))
	for pipe: Pipe in Simulated.find_all(Pipe):
		_paint(pipe, Color(0.45, 0.2, 0.6) if pipe.flowing() else _team(pipe.slot).lerp(Color(0.45, 0.2, 0.6), 0.5))
		var mark := "PIPE PLAN %d/%d METAL" % [pipe.metal, Rules.PIPE_COST]
		if pipe.built():
			mark = "PIPE %d" % pipe.hp if pipe.flowing() else "PIPE LEAK %d" % pipe.hp
		_tag(pipe, mark, Vector3(0.0, 0.4, 0.0), _team(pipe.slot).lightened(0.45))
	for head: FocusHead in Simulated.find_all(FocusHead):
		_paint(head, _team(head.slot))
		_tag(head.get_node("View"), "YOU" if head.slot == mine else "THEM", Vector3(0.0, 14.0, 0.0), Color.WHITE, true)


func _aiming(slot: int) -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.slot == slot and commander.aiming:
			return true
	return false


func _show_aim(mortar: Mortar) -> void:
	var mark := get_node_or_null("Aim%d" % mortar.slot) as Node3D
	var following := false
	var at := mortar.aim
	for commander: Commander in Simulated.find_all(Commander):
		if commander.slot == mortar.slot and commander.aiming:
			following = true
			at = commander.focus
	if not mortar.built() or (not mortar.aimed and not following):
		if mark != null:
			mark.visible = false
		return
	if mark == null:
		mark = _make_aim(mortar.slot)
		add_child(mark)
	mark.visible = true
	mark.position = Vector3(at.x, 0.06, at.z)
	var tag := mark.get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.visible = Prefs.labels


func _make_aim(slot: int) -> Node3D:
	var mark := Node3D.new()
	mark.name = "Aim%d" % slot
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = Rules.MORTAR_SCATTER - 0.18
	torus.outer_radius = Rules.MORTAR_SCATTER
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _team(slot)
	mat.roughness = 0.7
	ring.material_override = mat
	mark.add_child(ring)
	var pip := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	pip.mesh = ball
	pip.material_override = mat
	mark.add_child(pip)
	var tag := _new_tag()
	tag.position = Vector3(0.0, 1.2, 0.0)
	tag.text = "AIM"
	tag.modulate = _team(slot).lightened(0.45)
	mark.add_child(tag)
	return mark


func _paint_base(node: Node3D, slot: int, mine: int) -> void:
	_paint(node, _team(slot).darkened(0.35))
	# Past the far edge of the pad, clear of the machines and the heart.
	_tag(node, "YOUR BASE" if slot == mine else "ENEMY BASE", Vector3(0.0, 0.3, 13.0 if mine == 0 else -13.0), Color.WHITE, true)


func _new_tag() -> Label3D:
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size = true
	tag.pixel_size = 0.0006
	tag.font_size = 32
	tag.outline_size = 10
	# Sit above the piece on screen, so a small piece is not hidden.
	tag.offset = Vector2(0.0, 24.0)
	tag.no_depth_test = true
	tag.outline_modulate = Color(0, 0, 0)
	return tag


func _tag(node: Node3D, text: String, at: Vector3, color := Color.WHITE, far := false, seen := true) -> void:
	var tag := node.get_node_or_null("Tag") as Label3D
	if tag == null:
		tag = _new_tag()
		node.add_child(tag)
	tag.position = at
	tag.text = text
	tag.modulate = color
	tag.visible = seen and Prefs.labels and (far or node.global_position.distance_to(get_viewport().get_camera_3d().global_position) < _read_range)


# Your own units stay marked. An enemy shows only with a clear line from this camera, and in fog only within a short way.
func _seen(unit: Node3D, own: bool) -> bool:
	if own:
		return true
	var cam := get_viewport().get_camera_3d()
	var rules: Rules = null
	for r: Rules in Simulated.find_all(Rules):
		rules = r
	if rules == null:
		return true
	if rules.weather == Rules.Weather.FOG and cam.global_position.distance_to(unit.global_position) > Rules.FOG_SIGHT:
		return false
	return rules.clear_line(cam.global_position, unit.global_position + Vector3(0.0, 0.6, 0.0))


func _paint(node: Node, color: Color) -> void:
	if node.name == "GlassBox":
		color = GLASS
	elif node.name == "Glow":
		color = GLOW
	elif node.name == "Ghost":
		color = GHOST
	elif node.name == "Gun":
		color = Color(0.1, 0.1, 0.12)
	elif node.name == "Eyes":
		color = Color.WHITE
	elif node.name == "Pupils":
		color = Color.BLACK
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			mat.roughness = 0.7
			mesh.material_override = mat
		if mat.albedo_color != color:
			mat.albedo_color = color
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	for child in node.get_children():
		_paint(child, color)


func _team(slot: int) -> Color:
	return Color(0.2, 0.5, 1.0) if slot == 0 else Color(0.95, 0.28, 0.22)


func _my_slot() -> int:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot
	return 0
