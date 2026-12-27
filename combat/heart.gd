class_name Heart
extends SimulatedIdentity

var slot := 0
var hp := 100


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)
