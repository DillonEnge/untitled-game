extends Node3D

# Moves the belt of a forge while a unit rides on it. Units come out of the forge there, see MatchDirector.belt_start().

const GAP := 0.6

var _run := 0.0
@onready var _tread := get_parent().find_child("tread", true, false) as Node3D


func _process(delta: float) -> void:
	var slot := 0 if global_position.x > 0.0 else 1
	for unit: Node3D in Simulated.find_all(Soldier) + Simulated.find_all(Worker) + Simulated.find_all(Humvee):
		if float(unit.get("belt")) > 0.0 and (unit.global_position.x > 0.0) == (slot == 0):
			_run = fmod(_run + delta * Rules.BELT_SPEED, GAP)
			_tread.position.z = -_run
			return
