class_name Heart
extends SimulatedAnimatableBody3D

var slot := 0
var hp := 100
var glass_hp := 24
var bleed := 0.0


func hurt(amount: int) -> void:
	if glass_hp > 0:
		glass_hp = maxi(0, glass_hp - amount)
		return
	hp = maxi(0, hp - amount)
