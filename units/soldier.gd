class_name Soldier
extends SimulatedCharacterBody3D

var glowing := false
var possessed_by := 0
var grounded := false
var hp := 3
var team_slot := 0


func _ready() -> void:
	Simulated.on(tick, _step)
	Simulated.command(hurt).with_sender()


func hurt(_sender: int, amount: int) -> void:
	apply_hurt(amount)


func apply_hurt(amount: int) -> void:
	if amount <= 0:
		return
	hp = maxi(0, hp - amount)


func _step(delta: float, input: PlayInput) -> void:
	if hp <= 0:
		return
	if owner_id == 0:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity += get_gravity() * delta
		move_and_slide()
		grounded = is_on_floor()
		return
	var speed := Rules.SOLDIER_SPEED
	for rules: Rules in Simulated.find_all(Rules):
		if rules.weather == 1:
			speed *= Rules.RAIN_SLOW
	var facing := Quaternion(Vector3.UP, input.yaw)
	var fwd := facing * Vector3(0.0, 0.0, -1.0)
	var right := facing * Vector3(1.0, 0.0, 0.0)
	var wish := right * input.move.x + fwd * -input.move.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	# The casing walls: nothing walks off the table.
	position.x = clampf(position.x, -Rules.TABLE_HX + 0.3, Rules.TABLE_HX - 0.3)
	position.z = clampf(position.z, -Rules.TABLE_HZ + 0.3, Rules.TABLE_HZ - 0.3)
	grounded = is_on_floor()
	quaternion = facing


func _process(_delta: float) -> void:
	var glow := get_node_or_null("Glow") as Node3D
	if glow:
		glow.visible = glowing
