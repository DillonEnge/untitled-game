class_name Bridge
extends SimulatedAnimatableBody3D

# A plan until enough metal is carried to it, then a crossing for both sides that either side can shoot down.
var slot := 0
var metal := 0
var hp := 20

@onready var shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(_delta: float) -> void:
	shape.disabled = not built()


func built() -> bool:
	return metal >= Rules.BRIDGE_COST


func add_metal(amount: int) -> void:
	metal = mini(Rules.BRIDGE_COST, metal + amount)
	shape.disabled = metal < Rules.BRIDGE_COST


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)


# The deck grows from its owner's bank in place of the see-through plan.
func _process(_delta: float) -> void:
	var done := float(metal) / Rules.BRIDGE_COST
	var deck := $Deck as Node3D
	deck.visible = metal > 0
	deck.scale.x = maxf(done, 0.01)
	var bank := Rules.BRIDGE_HX if slot == 0 else -Rules.BRIDGE_HX
	deck.position.x = bank * (1.0 - done)
	var ghost := $Ghost as Node3D
	ghost.visible = metal < Rules.BRIDGE_COST
	ghost.scale.x = maxf(1.0 - done, 0.01)
	ghost.position.x = -bank * done
