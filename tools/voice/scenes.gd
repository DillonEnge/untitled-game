extends "res://tests/bot_duel.gd"

# Plays bot against bot and writes down what the table looks like to either side, as the game tells the model. One line of JSON each:
#   SCENES=/tmp/a.jsonl godot --headless --fixed-fps 30 --script res://tools/voice/scenes.gd -- 2 1

const EVERY := 7.0


func _run() -> void:
	_collect()
	await super()


func _collect() -> void:
	var out := FileAccess.open(OS.get_environment("SCENES"), FileAccess.WRITE)
	var eyes := {}
	var next := 5.0
	while true:
		await process_frame
		var sides := Simulated.find_all(Commander)
		if sides.size() < 2 or Match.time < next:
			continue
		next = Match.time + EVERY * randf_range(0.6, 1.4)
		for me: Commander in sides:
			if not eyes.has(me.slot):
				eyes[me.slot] = [VoiceScene.new(), BotKnowledge.new()]
			var scene: VoiceScene = eyes[me.slot][0]
			var own: Array = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot == me.slot and one.hp > 0)
			# A bot has no squads. Those who stand together become one now and then.
			if randf() < 0.3 and not own.is_empty():
				var first: Soldier = own.pick_random()
				var number := randi_range(1, 4)
				for one: Soldier in own:
					if one.flat(first.position) < 25.0 and randf() < 0.8:
						Simulated.send_command(me.send_squad, [one, number])
			(eyes[me.slot][1] as BotKnowledge).look(me)
			var picked: Array = []
			if randf() < 0.3 and not own.is_empty():
				var one: Soldier = own.pick_random()
				picked = own.filter(func(other: Soldier) -> bool: return other == one or one.squad != 0 and other.squad == one.squad)
			scene.last = "" if randf() < 0.3 or scene.who.is_empty() else scene.who.keys().pick_random()
			scene.look(me, eyes[me.slot][1], picked, Vector3.ZERO)
			if not scene.who.has(scene.last):
				scene.last = ""
			var kinds := {}
			var far := []
			for name: String in scene.who:
				kinds[name] = scene._kinds(name)[0]
				if not scene.ours(scene.who[name][0].position):
					far.append(name)
			var foes := {}
			for name: String in scene.foes:
				var one: Node3D = scene.foes[name][0]
				foes[name] = "person" if one is Soldier or one is Worker else "thing"
			out.store_line(JSON.stringify({"text": scene.text(), "grammar": scene.grammar(), "who": kinds, "over": far, "places": scene.places.keys(), "foes": foes, "near": foes.keys().map(func(name: String) -> String: return scene.near(scene.foes[name][0].position)), "selected": scene._names(picked), "last": scene.last}))
			out.flush()
