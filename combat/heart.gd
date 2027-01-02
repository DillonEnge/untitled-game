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
# How often each of those spots was hit.
var depths: Array[int] = []


# Returns how many times harder than on whole glass it hit. A round is sharp, and drives a crack it meets deeper. A blast pushes on the
# whole pane.
func hurt(amount: int, at: Vector3, sharp := false) -> int:
	if glass_hp <= 0:
		hp = maxi(0, hp - amount)
		return 1
	var spot := (at - position).clamp(Vector3(-Rules.HEART_HALF.x, 0.5, -Rules.HEART_HALF.z), Vector3(Rules.HEART_HALF.x, 32.5, Rules.HEART_HALF.z))
	var crack := -1
	var near := Rules.CRACK_REACH
	for i in range(blows.size()):
		if sharp and spot.distance_to(blows[i]) < near:
			near = spot.distance_to(blows[i])
			crack = i
	var times := 1
	if crack >= 0:
		depths[crack] += 1
		times = mini(depths[crack], Rules.CRACK_MOST)
	elif blows.size() < MARKS:
		blows.append(spot)
		depths.append(1)
	glass_hp = maxi(0, glass_hp - amount * times)
	return times
