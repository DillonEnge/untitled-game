class_name Missile
extends SimulatedIdentity

var slot := 0
var age := 0.0
var engaged := false
var velocity := Vector3.ZERO
var lock_state := 0


func _ready() -> void:
	Simulated.on(tick, _fly)


func _fly(delta: float) -> void:
	age += delta
	if age < Rules.MISSILE_ENGAGE and position.y < Rules.GLASS_H - 2.0:
		velocity = Vector3(0.0, 20.0, 0.0)
		lock_state = 1
	else:
		engaged = true
		lock_state = 2
		var target := Vector3.ZERO
		var found := false
		for heart: Heart in Simulated.find_all(Heart):
			if heart.slot == slot:
				continue
			target = heart.position
			found = true
		if found:
			var to := target - position
			if to.length() > 0.01:
				velocity = to.normalized() * 30.0
	position += velocity * delta
	if engaged:
		for dome: Dome in Simulated.find_all(Dome):
			if dome.slot == slot or dome.ammo <= 0:
				continue
			if position.distance_to(dome.position) <= Rules.DOME_RANGE and position.y > 1.0:
				dome.ammo -= 1
				dome.intercepts += 1
				queue_free()
				return
		for heart: Heart in Simulated.find_all(Heart):
			if heart.slot == slot:
				continue
			if position.distance_to(heart.position) <= 1.5:
				heart.hurt(Rules.BOW_DAMAGE)
				queue_free()
				return
	if position.y < -1.0 or position.y > 20.0:
		queue_free()
