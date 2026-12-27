class_name FocusHead
extends SimulatedIdentity

var slot := 0
var aim := Vector3.ZERO
var stowed := false


func _process(_delta: float) -> void:
	visible = not stowed
	if stowed:
		return
	var look := aim
	look.y = position.y
	if look.distance_to(position) > 0.05:
		look_at(look, Vector3.UP)
