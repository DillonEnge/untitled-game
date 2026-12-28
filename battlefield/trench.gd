class_name Trench
extends SimulatedAnimatableBody3D

# Low cover. A plan has no collision until workers finish it. Starting trenches spawn finished.
# slot -1 is a neutral trench placed at the start.
var slot := -1
var metal := 0

@onready var shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	Simulated.on(tick, _sync)


func _sync(_delta: float) -> void:
	shape.disabled = not built()


func built() -> bool:
	return metal >= Rules.TRENCH_COST


func add_metal(amount: int) -> void:
	metal = mini(Rules.TRENCH_COST, metal + amount)
	shape.disabled = not built()
