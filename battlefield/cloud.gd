class_name Cloud
extends SimulatedIdentity

# Half the cloud's size on the table, in meters. Rain clouds drift. Fog clouds sit on the ground.
var half := Vector3(14.0, 1.2, 10.0)
var drift := 3.0
# Fog clouds sit low. Rain clouds hang under the lid. Each kind only counts in its own weather.
var low := false


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(delta: float) -> void:
	if drift == 0.0:
		return
	position.x += drift * delta
	var edge := Rules.TABLE_HX + half.x
	if position.x > edge:
		position.x -= edge * 2.0
	elif position.x < -edge:
		position.x += edge * 2.0
