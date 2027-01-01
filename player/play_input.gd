class_name PlayInput
extends SimulatedInput

var yaw := 0.0
var pitch := -0.35
var move := Vector2.ZERO
var focus := Vector3.ZERO
var hop := false
var leave := false
var gather := false
var deliver := false
var fire := false
var use := false
var squad := false
var deploy := false
var plant := false


func _init() -> void:
	Simulated.absolute(yaw)
	Simulated.absolute(pitch)
	Simulated.absolute(focus)
