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
		var seen := _seen(soldier, mine)
		soldier.visible = seen or soldier.team_slot == mine
		_paint(soldier, _team(soldier.team_slot))
		var mark := "SOLDIER %d" % soldier.hp
		for commander: Commander in Simulated.find_all(Commander):
			if commander.is_owner and commander.selected == soldier:
				mark = "SOLDIER %d SEL" % soldier.hp
		_tag(soldier, mark, Vector3(0.0, 1.2, 0.0), _team(soldier.team_slot).lightened(0.45), false, seen)
	for worker: Worker in Simulated.find_all(Worker):
		var seen := _seen_worker(worker, mine)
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
		_tag(trench, "TRENCH", Vector3(0.0, 2.0, 0.0))
	for mortar: Mortar in Simulated.find_all(Mortar):
		_paint(mortar, _team(mortar.slot).darkened(0.2))
		var mark := "MORTAR PLAN %d/%d METAL" % [mortar.metal, Rules.MORTAR_COST]
		if mortar.built():
			mark = "MORTAR %d" % mortar.hp if mortar.crewed() else "MORTAR %d NO CREW" % mortar.hp
		_tag(mortar, mark, Vector3(0.0, 2.8, 0.0))
	for shell: Shell in Simulated.find_all(Shell):
		_paint(shell, Color(0.15, 0.15, 0.16))
	for heart: Heart in Simulated.find_all(Heart):
		_paint(heart, Color(0.95, 0.2, 0.45))
		_tag(heart, "HEART %d" % heart.hp, Vector3(0.0, 3.6, 0.0))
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


func _paint_base(node: Node3D, slot: int, mine: int) -> void:
	_paint(node, _team(slot).darkened(0.35))
	# Past the far edge of the pad, clear of the machines and the heart.
	_tag(node, "YOUR BASE" if slot == mine else "ENEMY BASE", Vector3(0.0, 0.3, 13.0 if mine == 0 else -13.0), Color.WHITE, true)


func _tag(node: Node3D, text: String, at: Vector3, color := Color.WHITE, far := false, seen := true) -> void:
	var tag := node.get_node_or_null("Tag") as Label3D
	if tag == null:
		tag = Label3D.new()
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
		node.add_child(tag)
	tag.position = at
	tag.text = text
	tag.modulate = color
	tag.visible = seen and Prefs.labels and (far or node.global_position.distance_to(get_viewport().get_camera_3d().global_position) < _read_range)


# Your own soldiers stay marked. An enemy shows only with a clear line from this camera, and in fog only within a short way.
func _seen(soldier: Soldier, mine: int) -> bool:
	if soldier.team_slot == mine:
		return true
	var cam := get_viewport().get_camera_3d()
	var rules: Rules = null
	for r: Rules in Simulated.find_all(Rules):
		rules = r
	if rules == null:
		return true
	if rules.weather == Rules.Weather.FOG and cam.global_position.distance_to(soldier.global_position) > Rules.FOG_SIGHT:
		return false
	return rules.clear_line(cam.global_position, soldier.global_position + Vector3(0.0, 0.6, 0.0))


func _seen_worker(worker: Worker, mine: int) -> bool:
	if worker.team_slot == mine:
		return true
	var cam := get_viewport().get_camera_3d()
	var rules: Rules = null
	for r: Rules in Simulated.find_all(Rules):
		rules = r
	if rules == null:
		return true
	if rules.weather == Rules.Weather.FOG and cam.global_position.distance_to(worker.global_position) > Rules.FOG_SIGHT:
		return false
	return rules.clear_line(cam.global_position, worker.global_position + Vector3(0.0, 0.6, 0.0))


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
