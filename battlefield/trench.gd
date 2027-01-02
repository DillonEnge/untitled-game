class_name Trench
extends SimulatedAnimatableBody3D

# A trench units on foot go down into. Its body only keeps vehicles out. Nothing is dug until workers finish it.
# Several laid end to end, or across each other, make one: Rules.floor_y takes the deepest, and trench.gdshader opens the walls between them.
# Its place is on the table, at height 0, whatever the hills do: trench.gdshader lifts the model onto the ground.
var slot := -1
var metal := 0
# Planned trenches are dug in this order. find_all() keeps none.
var number := 0
# Which way it runs, as x and z on the table. The body is turned the same way when it spawns.
var facing := Vector2(1.0, 0.0)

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


# Whether a vehicle stands where it is dug. It would be stuck in the hole.
func under_wheels() -> bool:
	for humvee: Humvee in Simulated.find_all(Humvee):
		if Rules.parked_on(humvee.position, position, facing):
			return true
	return false


# A spot on the table seen from this trench: x along it, z across it.
func local(at: Vector3) -> Vector3:
	return Rules.into(Vector3(at.x - position.x, 0.0, at.z - position.z), facing)


# The nearest spot on its middle line, no farther out than where its floor ends.
func middle(at: Vector3) -> Vector3:
	var along := clampf(local(at).x, -Rules.TRENCH_STEP * 0.5, Rules.TRENCH_STEP * 0.5)
	return Vector3(position.x + facing.x * along, 0.0, position.z + facing.y * along)


func _process(_delta: float) -> void:
	($Model as Node3D).visible = built()
	($Ghost as Node3D).visible = not built()
