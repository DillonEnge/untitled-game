class_name Machine
extends SimulatedAnimatableBody3D

var slot := 0
var kind := 0
var hp := 50


func hurt(amount: int) -> void:
	hp = maxi(0, hp - amount)
