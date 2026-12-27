class_name PlayInput
extends SimulatedInput

var yaw := 0.0
var pitch := -0.35
var move := Vector2.ZERO
var focus := Vector3.ZERO
var pan := Vector2.ZERO


func _init() -> void:
	Simulated.absolute(yaw)
	Simulated.absolute(pitch)
	Simulated.absolute(focus)
