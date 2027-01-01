class_name Heart
extends SimulatedAnimatableBody3D

# The first blows leave a mark each. By the time there are this many the cracks have run together. glass.gdshader has room for them.
const MARKS := 24

var slot := 0
var hp := 25
var glass_hp := 200
var bleed := 0.0
# Where each blow met the glass, seen from the heart. Its cracks start there, see glass_view.gd.
var blows: Array[Vector3] = []


func hurt(amount: int, at: Vector3) -> void:
	if glass_hp > 0:
		if blows.size() < MARKS:
			blows.append((at - position).clamp(Vector3(-Rules.HEART_HALF.x, 0.5, -Rules.HEART_HALF.z), Vector3(Rules.HEART_HALF.x, 32.5, Rules.HEART_HALF.z)))
		glass_hp = maxi(0, glass_hp - amount)
		return
	hp = maxi(0, hp - amount)
