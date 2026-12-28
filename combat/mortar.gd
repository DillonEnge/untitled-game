class_name Mortar
extends SimulatedAnimatableBody3D

# A plan until workers carry enough metal. A built mortar fires only while its assigned soldier stands near it.
var slot := 0
var wait := 0.0
var metal := 0
var hp := 16
var crew: Soldier
var aim := Vector3.ZERO
var aimed := false

@onready var shape: CollisionShape3D = $CollisionShape3D


func built() -> bool:
	return metal >= Rules.MORTAR_COST


func add_metal(amount: int) -> void:
	metal = mini(Rules.MORTAR_COST, metal + amount)
	shape.disabled = metal < Rules.MORTAR_COST
	if built():
		hp = Rules.MORTAR_HP


func hurt(amount: int) -> void:
	if not built():
		return
	hp = maxi(0, hp - amount)


func crewed() -> bool:
	if crew == null or not is_instance_valid(crew) or crew.hp <= 0 or crew.ride != null:
		return false
	var dx := crew.position.x - position.x
	var dz := crew.position.z - position.z
	return Vector2(dx, dz).length() <= Rules.MORTAR_CREW
