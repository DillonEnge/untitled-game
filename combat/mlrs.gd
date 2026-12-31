class_name Mlrs
extends Humvee

# A rocket launcher truck. A plan until workers carry enough metal, then a vehicle with one seat.
# It drives only packed and fires only deployed, and changing over takes time. Both need a soldier in the seat.
# PARKED and DRIVING are packed. DEPLOYING raises the pod, PACKING lowers it, and either can be turned around halfway.
enum State { PARKED, DRIVING, DEPLOYING, DEPLOYED, PACKING }

# Its slot, set by whoever spawns it: the build refuses to set an inherited field there.
var side := 0
var state: State = State.PARKED
# How far up the pod is, 0 to 1.
var raised := 0.0
# Until the next rocket can leave.
var wait := 0.0
# Rockets in its tubes. An empty tube fills from the rack, one after the other, and this is how long the next has been on its way.
var left := 0
var load := 0.0
# Rockets it was told to fire and has not fired yet.
var due := 0
var metal := 0
var aim := Vector3.ZERO
var aimed := false
# Whether its rockets go off in the clouds over the spot, and not on it.
var high := false
# Whether it has got its first salvo, which the workers bring along.
var stocked := false

@onready var shape: CollisionShape3D = $CollisionShape3D


# The tick that Humvee registers holds here too.
func _ready() -> void:
	Simulated.on(early_spawned, _begin)


func _begin() -> void:
	slot = side
	hp = Rules.MLRS_HP


func built() -> bool:
	return metal >= Rules.MLRS_COST


func add_metal(amount: int) -> void:
	metal = mini(Rules.MLRS_COST, metal + amount)


func hurt(amount: int) -> void:
	if built():
		super(amount)


func boardable() -> bool:
	return built() and hp > 0 and driver == null


func seats() -> int:
	return 1


func hold() -> int:
	return Rules.MLRS_ARMS


func top_speed() -> float:
	return Rules.MLRS_SPEED


func eye() -> Vector3:
	return Vector3(-0.4, 1.72, -1.3)


func cab() -> float:
	return 0.95


func rooted() -> bool:
	return state == State.DEPLOYING or state == State.DEPLOYED or state == State.PACKING


func in_range(at: Vector3) -> bool:
	return flat(at) <= Rules.MLRS_RANGE


func can_fire() -> bool:
	return state == State.DEPLOYED and driver != null and aimed and in_range(aim)


# One rocket, or all that are in the tubes. With none in there it fires the next one that is. A packed one deploys first.
func fire(all: bool) -> void:
	if aimed:
		due = Rules.SALVO if all else mini(due + 1, Rules.SALVO)
		deploy()


func deploy() -> void:
	duty = Duty.HOLD
	if state != State.DEPLOYED:
		state = State.DEPLOYING


func pack() -> void:
	duty = Duty.HOLD
	due = 0
	if state == State.DEPLOYING or state == State.DEPLOYED:
		state = State.PACKING


func toggle() -> void:
	if state == State.DEPLOYING or state == State.DEPLOYED:
		pack()
	else:
		deploy()


# A deployed one packs up first and then goes. An order to stay where it is does not pack it.
func order_drive(at: Vector3) -> void:
	if flat(at) <= 1.6:
		duty = Duty.HOLD
		return
	pack()
	super(at)


func prepare(delta: float) -> bool:
	if not built():
		return false
	shape.disabled = false
	if driver != null:
		work(delta)
	return true


func work(delta: float) -> void:
	match state:
		State.DEPLOYING:
			raised = minf(1.0, raised + delta / Rules.MLRS_DEPLOY)
			if raised >= 1.0:
				state = State.DEPLOYED
		State.PACKING:
			raised = maxf(0.0, raised - delta / Rules.MLRS_PACK)
			if raised <= 0.0:
				state = State.PARKED
		State.DEPLOYED:
			pass
		_:
			state = State.DRIVING if Vector2(velocity.x, velocity.z).length() > 0.2 else State.PARKED
