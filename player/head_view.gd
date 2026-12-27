extends Node3D

# Past the tip of the nose, in meters from the middle of the head.
const CLEAR := 20.0


# Local picture of a player: a giant head that stays at its seat.
# It faces the pointer, or the soldier that player is possessing.
func _process(_delta: float) -> void:
	var head := get_parent() as FocusHead
	# At the table your camera is inside your own head. It appears once the camera has flown clear of it.
	visible = not _is_mine(head) or get_viewport().get_camera_3d().global_position.distance_to(head.global_position) > CLEAR
	if not visible:
		return
	global_position = head.global_position
	look_at(head.aim, Vector3.UP)


func _is_mine(head: FocusHead) -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot == head.slot
	return false
