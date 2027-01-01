class_name Building
extends SimulatedAnimatableBody3D

# Hollow cover. Units walk in the door. Sight and shots pass the door and the viewports.
# Local boxes match the collision pieces. Door faces +Z. The roof is closed.


func blocks_line(from: Vector3, to: Vector3, rules: Rules) -> bool:
	# The whole house first: most lines miss it.
	if not rules.hits_box(from, to, position + Vector3(0.0, 2.25, 0.0), Vector3(4.0, 2.25, 3.0)):
		return false
	var centers: Array[Vector3] = [
		Vector3(-2.45, 2.25, 2.8),
		Vector3(2.45, 2.25, 2.8),
		Vector3(0.0, 3.45, 2.8),
		Vector3(-2.35, 2.25, -2.8),
		Vector3(2.35, 2.25, -2.8),
		Vector3(0.0, 0.525, -2.8),
		Vector3(0.0, 3.225, -2.8),
		Vector3(3.8, 2.25, -1.85),
		Vector3(3.8, 2.25, 1.85),
		Vector3(3.8, 0.525, 0.0),
		Vector3(3.8, 3.225, 0.0),
		Vector3(-3.8, 2.25, -1.85),
		Vector3(-3.8, 2.25, 1.85),
		Vector3(-3.8, 0.525, 0.0),
		Vector3(-3.8, 3.225, 0.0),
		Vector3(0.0, 4.3, 0.0),
	]
	var halves: Array[Vector3] = [
		Vector3(1.55, 2.25, 0.2),
		Vector3(1.55, 2.25, 0.2),
		Vector3(0.9, 1.05, 0.2),
		Vector3(1.65, 2.25, 0.2),
		Vector3(1.65, 2.25, 0.2),
		Vector3(0.7, 0.525, 0.2),
		Vector3(0.7, 1.275, 0.2),
		Vector3(0.2, 2.25, 1.15),
		Vector3(0.2, 2.25, 1.15),
		Vector3(0.2, 0.525, 0.7),
		Vector3(0.2, 1.275, 0.7),
		Vector3(0.2, 2.25, 1.15),
		Vector3(0.2, 2.25, 1.15),
		Vector3(0.2, 0.525, 0.7),
		Vector3(0.2, 1.275, 0.7),
		Vector3(4.0, 0.2, 3.0),
	]
	for i in range(centers.size()):
		if rules.hits_box(from, to, position + centers[i], halves[i]):
			return true
	return false
