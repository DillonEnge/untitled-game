extends "res://tests/harness.gd"

# The clock of a match: it waits for the second seat, and at its end the stronger heart wins, or nobody does.

var menu: Node


func _run() -> void:
	if not await _boot():
		return
	menu = current_scene.get_node("Menu")
	await _ticks(60)
	_check(is_equal_approx(director.time_left, Rules.MATCH_SEC), "alone at the table there is no clock")
	(menu.get("_bot") as Button).pressed.emit()
	await _start()
	_check(director.time_left < Rules.MATCH_SEC, "it runs once both seats are taken")
	await process_frame
	await process_frame
	_check(((current_scene.get_node("Hud").get("_sky") as Label).text).ends_with("left"), "the bar shows what is left")
	await _finish_with(-1, "Draw", MatchDirector.DRAW)
	await _finish_with(1 - me.slot, "You win. Time is up", me.owner_id)
	await _finish_with(me.slot, "You lose. Time is up", MatchDirector.BOT)
	# Giving up takes two clicks, so nobody does it by mistake.
	var resign := menu.get("_resign") as Button
	menu.call("toggle")
	await process_frame
	_check(resign.visible, "the menu has a Resign button")
	resign.pressed.emit()
	await _ticks(10)
	_check(MatchDirector.winner == 0 and "again" in resign.text, "the first click only asks")
	resign.pressed.emit()
	await _until(func() -> bool: return (menu.get("_again") as Button).visible, 8.0)
	_check(MatchDirector.winner == MatchDirector.BOT and (menu.get("_result") as Label).text == "You lose. You resigned.", "the second one ends the match: %s" % (menu.get("_result") as Label).text)
	(menu.get("_again") as Button).pressed.emit()
	await _start()
	_check(MatchDirector.winner == 0 and not MatchDirector.resigned, "the next match starts afresh")
	_finish("CLOCK")


# Hurts one heart, or none, runs the clock out, and goes on to the next match.
func _finish_with(hurt: int, text: String, winner: int) -> void:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == hurt:
			Simulated.send_command(director.debug_hurt_heart, [heart, 3])
	Simulated.send_command(director.debug_clock, [1.5])
	var deadline := Time.get_ticks_msec() + 8000
	while not (menu.get("_again") as Button).visible and Time.get_ticks_msec() < deadline:
		await process_frame
	var said := (menu.get("_result") as Label).text
	_check(MatchDirector.winner == winner and said.begins_with(text), "%s: %s" % [text, said])
	(menu.get("_again") as Button).pressed.emit()
	await _start()


func _start() -> void:
	var deadline := Time.get_ticks_msec() + 15000
	await create_timer(0.5).timeout
	while Time.get_ticks_msec() < deadline and (Match.tick < 20 or Match.tick > 3000 or Ui.me() == null or Bot.side() == null):
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	await _ticks(10)
