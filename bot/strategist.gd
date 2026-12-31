class_name BotStrategist
extends RefCounted

# Picks what the bot is after. Every few seconds each posture gets a score, and the best one becomes the plan. The rest of the bot
# reads only the plan, so anything that can fill it in could take this one's place.

enum Posture { GROW, PRESS, SIEGE, RAID, DEFEND }
# Each match draws one. It shifts the scores, so matches differ.
enum Temper { BOLD, CAREFUL, GREEDY }

const EVERY := 5.0
# The plan in use gets this much on top, so the bot does not waver.
const KEEP := 0.1
# In this last part of the match, in seconds, it matters who is ahead.
const LATE := 240
# An easy bot leaves the heart alone for this long.
const EASY_PEACE := 300.0
# A slip never lands on something this pointless.
const POINTLESS := 0.25

var posture := Posture.GROW
var temper: Temper = [Temper.BOLD, Temper.CAREFUL, Temper.GREEDY].pick_random()
# How many of each it wants.
var workers := 4
var soldiers := 6
var humvees := 0
var pipe := false
var scores := {}
var _next := 0.0


func think(facts: Dictionary, skill: Dictionary) -> void:
	if Match.time < _next and not facts.alarm:
		return
	_next = Match.time + EVERY
	scores = rate(facts, skill)
	var order := scores.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b])
	# A weaker bot sometimes takes the second best, but never when all is at stake.
	var slip: bool = scores[order[0]] < 1.0 and randf() < float(skill.slips)
	var pick: int = order[1] if slip and scores[order[1]] > POINTLESS else order[0]
	if pick != posture:
		posture = pick as Posture
		# With what it knew, so a match can be read afterwards.
		print("bot %s %s" % [Posture.keys()[posture], JSON.stringify(facts)])
	workers = 5 if temper == Temper.GREEDY else 4
	# Metal it cannot use up goes into a larger army.
	soldiers = mini(12 if facts.metal > 10 else 6 if posture == Posture.GROW else 9, skill.guns)
	# Facing a larger army with metal to spare, it goes past its usual limit. The weakest does not.
	if skill.digs and facts.metal > 10:
		soldiers = maxi(soldiers, facts.foes + 2)
	# To bring the launcher arms, or metal home once what lies near is gone.
	humvees = 1 if posture == Posture.SIEGE and facts.launcher or facts.far and facts.hands >= 2 and facts.guns >= 2 else 0
	pipe = facts.hands >= 3 and facts.guns >= int(skill.pipe)


# How good each posture looks, from 0 to a little over 1.
func rate(facts: Dictionary, skill: Dictionary) -> Dictionary:
	var guns := float(facts.guns)
	var full := clampf(guns / 9.0, 0.0, 1.0)
	# Clouds are in the way of a raid, unless a launcher can open them.
	var out := {
		Posture.GROW: 0.9 - 0.3 * clampf(facts.hands / 4.0, 0.0, 1.0) - 0.45 * clampf(guns / 6.0, 0.0, 1.0),
		Posture.PRESS: 0.2 + 0.1 * full + (0.2 if facts.prey > 0 else 0.0) if facts.bridge and guns >= 3 else 0.0,
		Posture.SIEGE: 0.0,
		Posture.RAID: 0.5 * full + 0.4 * clampf(1.0 - facts.foes / maxf(guns, 1.0), 0.0, 1.0) - 0.1 * mini(facts.failed, 2) - (0.05 if facts.launcher else 0.2) * facts.fog if facts.bridge and guns >= 5 else 0.0,
		Posture.DEFEND: 0.9 * clampf(facts.near / maxf(guns, 1.0), 0.0, 1.0),
	}
	if skill.siege and guns >= 5:
		# Rockets do not mind fog, or a line of guards that beat off a raid.
		out[Posture.SIEGE] = 0.35 + 0.1 * facts.failed + 0.15 * clampf(facts.metal / 8.0, 0.0, 1.0) + 0.1 * facts.fog + (0.15 if facts.launcher else 0.0)
	if facts.enemy_launcher and guns >= 3 and facts.bridge:
		# It has to be stopped where it stands.
		out[Posture.RAID] += 0.35
	match temper:
		Temper.BOLD:
			out[Posture.RAID] += 0.1
		Temper.CAREFUL:
			out[Posture.SIEGE] += 0.1 if out[Posture.SIEGE] > 0.0 else 0.0
			out[Posture.DEFEND] += 0.05
		Temper.GREEDY:
			out[Posture.GROW] += 0.1
	if not skill.siege and Match.time < EASY_PEACE:
		out[Posture.RAID] = 0.0
	if facts.left < LATE:
		# On points the one ahead wins, and the other has to come and get it.
		out[Posture.DEFEND if facts.ahead > 0 else Posture.RAID] += 0.7
	out[posture] += KEEP
	# A broken glass on either side decides the match: hold on, or stake everything.
	if facts.enemy_glass <= 0 and facts.glass > 0:
		out[Posture.DEFEND] = 2.0
	elif facts.glass <= 0 and guns > 0 and facts.bridge:
		out[Posture.RAID] = 2.0
	return out
