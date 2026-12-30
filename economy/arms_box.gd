class_name ArmsBox
extends SimulatedIdentity

# A box of arms on its way out of the forge. At the end of the belt it stands for a moment, and then MatchDirector puts it into the stock of its side.
const STANDS := 1.5

var slot := 0
# Seconds left on the belt, see Rules.belt_spot(). Below zero it stands on the ground.
var belt: float = Rules.BELT_SEC


func _ready() -> void:
	Simulated.on(tick, _tick)


func _tick(delta: float) -> void:
	var rode := belt > 0.0
	belt -= delta
	for rules: Rules in Simulated.find_all(Rules):
		position = rules.belt_spot(slot, maxf(belt, 0.0))
	if rode and belt <= 0.0:
		var at := position
		Simulated.view(func(): Fx.live.play("thud", at, -12.0))
