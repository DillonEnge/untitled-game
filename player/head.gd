class_name FocusHead
extends SimulatedIdentity

enum Emote { NONE, NOD, SHAKE, LAUGH }

var slot := 0
var aim := Vector3.ZERO
var ping_at := Vector3.ZERO
var ping_left := 0.0
# One of Emote.
var emote := 0
var emote_left := 0.0
# Runs down while the player speaks an order into the microphone.
var speak_left := 0.0
# How loud, from 0 to LOUDEST, while they hold the key and really talk.
const LOUDEST := 5
var loud := 0


# Slot 0's base is at +X, so it sits at -Z to have that base on the left.
static func seat(of_slot: int) -> Vector3:
	return Vector3(0.0, Rules.CAM_H, -Rules.CAM_OUT if of_slot == 0 else Rules.CAM_OUT)
