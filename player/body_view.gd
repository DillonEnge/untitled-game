extends Node3D

# The body under a player's giant head, and the cable from the heart on their side of the table to their chest.
# Both models are built around the middle of the table, so the other seat is only a half turn.

const BEAT_SEC := 1.1

var _glow := StandardMaterial3D.new()


func _ready() -> void:
	_glow.roughness = 0.7
	_glow.emission_enabled = true
	_glow.emission = Color(0.95, 0.2, 0.45)
	var cable := $HeartCable
	for mesh: MeshInstance3D in ([cable] if cable is MeshInstance3D else cable.find_children("*", "MeshInstance3D", true, false)):
		mesh.material_override = _glow


func _process(_delta: float) -> void:
	var slot := (get_parent() as FocusHead).slot
	global_transform = Transform3D(Basis(Vector3.UP, PI if slot == 0 else 0.0), Vector3.ZERO)
	# The cable beats with the heart, and goes dark when the heart stops.
	var beat := 0.0
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot and heart.hp > 0:
			var since := fmod(Time.get_ticks_msec() / 1000.0, BEAT_SEC)
			beat = 0.25 + exp(-since * 7.0) + 0.6 * exp(-absf(since - 0.28) * 14.0)
	_glow.emission_energy_multiplier = beat
