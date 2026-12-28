class_name Pipe
extends SimulatedAnimatableBody3D

# A plan until workers carry enough metal, then a surface run from the river to the base.
# Damage stops the flow until a worker patches it. Zero hp takes the pipe down.
var slot := 0
var metal := 0
var hp := 12
var flow_left := 4.0

@onready var shape: CollisionShape3D = $CollisionShape3D


func built() -> bool:
	return metal >= Rules.PIPE_COST


func flowing() -> bool:
	return built() and hp >= Rules.PIPE_HP


func needs() -> bool:
	return not built() or hp < Rules.PIPE_HP


func add_metal(amount: int) -> void:
	metal = mini(Rules.PIPE_COST, metal + amount)
	shape.disabled = metal < Rules.PIPE_COST
	if built():
		hp = Rules.PIPE_HP
		flow_left = Rules.PIPE_FLOW


func patch() -> void:
	if not built() or hp <= 0:
		return
	hp = Rules.PIPE_HP
	flow_left = Rules.PIPE_FLOW


func hurt(amount: int) -> void:
	if not built():
		return
	hp = maxi(0, hp - amount)


func near_point(from: Vector3) -> Vector3:
	var inner := Rules.RIVER_HX if slot == 0 else -Rules.BASE_X
	var outer := Rules.BASE_X if slot == 0 else -Rules.RIVER_HX
	return Vector3(clampf(from.x, inner, outer), 0.0, position.z)


func covers(at: Vector3, reach: float) -> bool:
	var spot := near_point(at)
	return Vector2(at.x - spot.x, at.z - spot.z).length() <= reach


# The run grows from the river bank in place of the see-through plan.
func _process(_delta: float) -> void:
	var done := float(metal) / Rules.PIPE_COST
	var run := $Run as Node3D
	run.visible = metal > 0
	run.scale.x = maxf(done, 0.01)
	var half := (Rules.BASE_X - Rules.RIVER_HX) * 0.5
	var bank := -half if slot == 0 else half
	run.position.x = bank * (1.0 - done)
	var ghost := $Ghost as Node3D
	ghost.visible = metal < Rules.PIPE_COST
	ghost.scale.x = maxf(1.0 - done, 0.01)
	ghost.position.x = -bank * done
	if built() and hp < Rules.PIPE_HP:
		run.scale.y = 0.55
	else:
		run.scale.y = 1.0
