extends Node3D

const GLASS := Color(0.75, 0.85, 0.95, 0.18)
const GLOW := Color(1.0, 0.95, 0.3, 0.45)
const GRID := 5.0
# On foot, labels farther than this only pile up on the horizon.
const READ_RANGE := 40.0

var _on_foot := false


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
	_on_foot = _is_on_foot()
	_paint(get_node_or_null("Table"), Color(0.16, 0.17, 0.19))
	_paint_base($BaseSlot0, 0, mine)
	_paint_base($BaseSlot1, 1, mine)
	for soldier: Soldier in Simulated.find_all(Soldier):
		_paint(soldier, _team(soldier.team_slot))
		_tag(soldier, "SOLDIER %d" % soldier.hp, Vector3(0.0, 1.2, 0.0), _team(soldier.team_slot).lightened(0.45))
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
	for missile: Missile in Simulated.find_all(Missile):
		_paint(missile, _team(missile.slot))
	for head: FocusHead in Simulated.find_all(FocusHead):
		_paint(head, _team(head.slot))
		_tag(head.get_node("View"), "YOU" if head.slot == mine else "THEM", Vector3(0.0, 14.0, 0.0), Color.WHITE, true)


func _paint_base(node: Node3D, slot: int, mine: int) -> void:
	_paint(node, _team(slot).darkened(0.35))
	# Past the far edge of the pad, clear of the machines and the heart.
	_tag(node, "YOUR BASE" if slot == mine else "ENEMY BASE", Vector3(0.0, 0.3, 13.0 if mine == 0 else -13.0), Color.WHITE, true)


func _tag(node: Node3D, text: String, at: Vector3, color := Color.WHITE, far := false) -> void:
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
	tag.visible = far or not _on_foot or node.global_position.distance_to(get_viewport().get_camera_3d().global_position) < READ_RANGE


func _paint(node: Node, color: Color) -> void:
	if node.name == "GlassBox":
		color = GLASS
	elif node.name == "Glow":
		color = GLOW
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


func _is_on_foot() -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.mode == 1
	return false


func _my_slot() -> int:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot
	return 0
