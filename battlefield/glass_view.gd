extends Node3D

# The glass over the table and round each heart, and the liquid that heart floats in. The glass mirrors the hall and the lamp.
# The sizes follow glass.sculta and heart_box.sculta.

var _case := _glass(Vector3(-272.8, 0.0, -146.8), Vector3(272.8, 62.5, 146.8), 2.5, 0.5, 0.03)
# One for each heart, by its slot, as each has its own cracks.
var _boxes: Array[ShaderMaterial] = [_heart_glass(), _heart_glass()]


func _ready() -> void:
	_glaze(self, _case)


func _process(_delta: float) -> void:
	for heart: Heart in Simulated.find_all(Heart):
		if not heart.has_meta("glazed"):
			heart.set_meta("glazed", true)
			_glaze(heart.get_node("GlassBox"), _boxes[heart.slot])
			var fluid := ShaderMaterial.new()
			fluid.shader = preload("res://battlefield/fluid.gdshader")
			# Behind the glass, and both of them behind the clouds.
			fluid.render_priority = -1
			_glaze(heart.get_node("GlassBox/Fluid"), fluid)
			heart.set_meta("fluid", fluid)
		(heart.get_meta("fluid") as ShaderMaterial).set_shader_parameter("beat", BoardView.beat(heart))
		_crack(_boxes[heart.slot], heart)
		# Broken since the last frame. One that was broken before this player came has run dry.
		var whole := heart.glass_hp > 0
		if not whole and bool(heart.get_meta("whole", false)):
			var spill := SpillView.new()
			spill.position = heart.position
			add_child(spill)
			Fx.live.shatter(heart.position)
		heart.set_meta("whole", whole)
	var on_foot := get_viewport().get_camera_3d().global_position.y < Rules.GLASS_H
	_case.set_shader_parameter("inside", on_foot)
	# From outside the clouds are behind it, from inside they are in front of it.
	_case.render_priority = 0 if on_foot else 2
	for air: Air in Simulated.find_all(Air):
		var at := air.lamp()
		for heart: Heart in Simulated.find_all(Heart):
			(heart.get_meta("fluid") as ShaderMaterial).set_shader_parameter("day", smoothstep(-SkyView.BULB, SkyView.FULL * 0.5, at.y))
		for mat: ShaderMaterial in [_case, _boxes[0], _boxes[1]]:
			mat.set_shader_parameter("lamp", SkyView.shine(air))
			mat.set_shader_parameter("lamp_color", SkyView.shade(air))


func _heart_glass() -> ShaderMaterial:
	return _glass(Vector3(-9.5, 0.5, -13.5), Vector3(9.5, 32.5, 13.5), 1.2, 0.16, 0.1)


# The cracks start where the blows landed, and run on as the glass weakens.
func _crack(mat: ShaderMaterial, heart: Heart) -> void:
	# A new heart is always drawn: this glass may still have the cracks of the last match.
	if int(heart.get_meta("cracked", -1)) == heart.glass_hp:
		return
	heart.set_meta("cracked", heart.glass_hp)
	mat.set_shader_parameter("blows", PackedVector3Array(heart.blows))
	mat.set_shader_parameter("count", heart.blows.size())
	mat.set_shader_parameter("lost", 1.0 - float(heart.glass_hp) / Rules.GLASS_HP)


func _glass(low: Vector3, high: Vector3, pane: float, edge: float, dense: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/glass.gdshader")
	mat.set_shader_parameter("low", low)
	mat.set_shader_parameter("high", high)
	mat.set_shader_parameter("pane", pane)
	mat.set_shader_parameter("open", low.y == 0.0)
	mat.set_shader_parameter("dense", dense)
	mat.set_shader_parameter("edge", edge)
	return mat


func _glaze(node: Node, mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
		(node as MeshInstance3D).layers = MirrorView.HIDDEN
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_glaze(child, mat)
