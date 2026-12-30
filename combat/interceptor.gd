class_name Interceptor
extends SimulatedIdentity

# A dome's rocket. The path of its prey is known, so the dome sends it to a point where both arrive at once.
var dome: Dome
var prey: Rocket
var start := Vector3.ZERO
# It leaves the tube toward here, and bends to the meeting point.
var bend := Vector3.ZERO
var meet := Vector3.ZERO
var age := 0.0
var flight := 1.0


func _ready() -> void:
	Simulated.on(tick, _tick)


func done() -> float:
	return clampf(age / maxf(flight, 0.05), 0.0, 1.0)


# Which way it flies now.
func heading() -> Vector3:
	return (bend - start).lerp(meet - bend, done())


func _tick(delta: float) -> void:
	age += delta
	var t := done()
	position = start.lerp(bend, t).lerp(bend.lerp(meet, t), t)
	if t < 1.0:
		return
	if is_instance_valid(prey):
		prey.queue_free()
		dome.intercepts += 1
	var there := meet
	Simulated.view(func(): Fx.live.airburst(there))
	queue_free()
