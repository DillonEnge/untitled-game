extends Node3D


func _process(_delta: float) -> void:
	var mine := _my_slot()
	_paint_node(get_node_or_null("Table"), Color(0.16, 0.17, 0.19), "TABLE", 0.4)
	_paint_base(get_node_or_null("BaseSlot0"), 0, mine)
	_paint_base(get_node_or_null("BaseSlot1"), 1, mine)
	for soldier: Soldier in Simulated.find_all(Soldier):
		_paint_node(soldier, _team(soldier.team_slot), "SOLDIER %d" % soldier.hp, 1.5)
	for heart: Heart in Simulated.find_all(Heart):
		_paint_node(heart, Color(0.95, 0.2, 0.45), "HEART %d" % heart.hp, 1.8)
	for machine: Machine in Simulated.find_all(Machine):
		var kind := "FORGE" if machine.kind == 0 else "STILL"
		var color := Color(0.9, 0.45, 0.12) if machine.kind == 0 else Color(0.92, 0.82, 0.18)
		_paint_node(machine, color, "%s %d" % [kind, machine.hp], 1.4)
	for dome: Dome in Simulated.find_all(Dome):
		_paint_node(dome, Color(0.65, 0.85, 0.95), "DOME %d" % dome.ammo, 1.2)
	for deposit: Deposit in Simulated.find_all(Deposit):
		_paint_node(deposit, Color(0.55, 0.62, 0.72), "METAL %d" % deposit.remaining, 0.9)
	for river: OilRiver in Simulated.find_all(OilRiver):
		_paint_node(river, Color(0.05, 0.04, 0.03), "OIL", 0.5)
	for head: FocusHead in Simulated.find_all(FocusHead):
		var tag := "YOU" if head.slot == mine else "THEM"
		_paint_node(head, _team(head.slot), tag, 0.7)


func _paint_base(node: Node, slot: int, mine: int) -> void:
	if node == null:
		return
	var tag := "YOUR BASE" if slot == mine else "ENEMY BASE"
	_paint_node(node, _team(slot).darkened(0.35), tag, 0.5)


func _paint_node(node: Node, color: Color, text: String, height: float) -> void:
	_paint_meshes(node, color)
	var tag := node.get_node_or_null("Tag") as Label3D
	if tag == null:
		tag = Label3D.new()
		tag.name = "Tag"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 48
		tag.outline_size = 10
		tag.no_depth_test = true
		tag.modulate = Color(1, 1, 1)
		tag.outline_modulate = Color(0, 0, 0)
		node.add_child(tag)
	tag.position = Vector3(0.0, height, 0.0)
	tag.text = text


func _paint_meshes(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			mesh.material_override = mat
		mat.albedo_color = color
		mat.roughness = 0.7
	for child in node.get_children():
		if child.name == "Tag" or child.name == "Glow":
			continue
		_paint_meshes(child, color)


func _team(slot: int) -> Color:
	return Color(0.2, 0.5, 1.0) if slot == 0 else Color(0.95, 0.28, 0.22)


func _my_slot() -> int:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot
	return 0
