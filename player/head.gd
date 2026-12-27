class_name FocusHead
extends SimulatedIdentity

var slot := 0
var aim := Vector3.ZERO
var stowed := false


# Slot 0's base is at +X, so it sits at -Z to have that base on the left.
static func seat(of_slot: int) -> Vector3:
	return Vector3(0.0, Rules.CAM_H, -Rules.CAM_OUT if of_slot == 0 else Rules.CAM_OUT)
