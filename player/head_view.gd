extends Node3D


# Local picture of a player: a giant head that stays at its seat.
# It faces the pointer, or the soldier that player is possessing.
func _process(_delta: float) -> void:
	var head := get_parent() as FocusHead
	# At the table your camera is inside your own head.
	visible = head.stowed or not _is_mine(head)
	if not visible:
		return
	global_position = head.global_position
	look_at(head.aim, Vector3.UP)


func _is_mine(head: FocusHead) -> bool:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander.slot == head.slot
	return false
