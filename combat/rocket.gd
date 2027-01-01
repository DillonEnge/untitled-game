class_name Rocket
extends SimulatedIdentity

var slot := 0
var start := Vector3.ZERO
var target := Vector3.ZERO
var age := 0.0
var flight := 1.0
# A dome has sent an interceptor at it.
var hunted := false
# Set to go off up in the clouds. It hurts nobody.
var high := false


func _ready() -> void:
	Simulated.on(tick, _tick)


# Where it is this many seconds after it left.
func place(seconds: float) -> Vector3:
	var t := clampf(seconds / maxf(flight, 0.05), 0.0, 1.0)
	return start.lerp(target, t) + Vector3(0.0, sin(t * PI) * Rules.ROCKET_ARC, 0.0)


func _tick(delta: float) -> void:
	age += delta
	position = place(age)
	if age < flight:
		return
	var there := target
	if high:
		for air: Air in Simulated.find_all(Air):
			air.burst(target)
		Simulated.view(func(): Fx.live.airburst(there))
		queue_free()
		return
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.blast(target, Rules.ROCKET_HEAVY)
	Simulated.view(func(): Fx.live.boom(there, true))
	queue_free()
