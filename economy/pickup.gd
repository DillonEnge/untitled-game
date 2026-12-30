class_name Pickup
extends SimulatedAnimatableBody3D

# Goods left when a carrier drops them. Either side may take them.
var metal := 0
# In liters.
var oil := 0


func empty() -> bool:
	return metal <= 0 and oil <= 0
