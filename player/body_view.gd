extends Node3D

# The body under a player's giant head, and the cable from the heart on their side of the table to their chest.
# Both models are built around the middle of the table, so the other seat is only a half turn.

var _glow := BoardView.flesh(true, BoardView.HEART)


func _ready() -> void:
	var cable := $HeartCable
	for mesh: MeshInstance3D in ([cable] if cable is MeshInstance3D else cable.find_children("*", "MeshInstance3D", true, false)):
		mesh.material_override = _glow


func _process(_delta: float) -> void:
	var slot := (get_parent() as FocusHead).slot
	global_transform = Transform3D(Basis(Vector3.UP, PI if slot == 0 else 0.0), Vector3.ZERO)
	# The cable beats with the heart, and goes dark when the heart stops.
	var beat := 0.0
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot:
			beat = BoardView.beat(heart)
			# Its end goes where the heart goes.
			_glow.set_shader_parameter("pull", global_basis.inverse() * (heart.get_meta("pull", Vector3.ZERO) as Vector3))
	_glow.set_shader_parameter("beat", beat)
