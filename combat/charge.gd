class_name Charge
extends SimulatedIdentity

# Explosives that a soldier put down. The fuse burns, and then they hurt all that is near, whoever it belongs to.

var left: float = Rules.CHARGE_FUSE


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(delta: float) -> void:
	left -= delta
	if left > 0.0:
		return
	var there := position
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		director.blast(there, Rules.CHARGE_HEAVY)
	Simulated.view(func(): Fx.live.boom(there, true))
	queue_free()
