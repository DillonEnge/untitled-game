extends "res://tests/harness.gd"

# Storm clouds strike. It is overwhelming under the glass and faint from the seat.


func _run() -> void:
	if not await _boot():
		return
	var storm := current_scene.get_node("Storm") as Storm
	var prefs := root.get_node("Prefs")
	var seat := FocusHead.seat(me.slot)
	var air: Air = Simulated.find_all(Air)[0]
	var spot := Vector3(130.0, 0.0, 60.0)
	# A cloud too thin to rain, then a light rain. Neither ever builds up a charge.
	for cloud: float in [0.8, 1.0]:
		for i in 6:
			await _clear_sky()
			Simulated.send_command(director.debug_set_air, [spot, 25.0, cloud, 0.0])
			await _ticks(120)
	_check(air.bolts == 0 and storm.strikes == 0, "neither a dry cloud nor a light rain strikes")
	var soonest := 0
	for i in 60:
		Simulated.send_command(director.debug_set_air, [spot, 30.0, 2.0, 0.0])
		await _ticks(30)
		if air.bolts > 0:
			soonest = i
			break
	_check(air.bolts > 0 and soonest >= 4, "a downpour strikes, but only once it has built up")
	var cell := air.cell_at(air.bolt_at())
	_check(air.pour[cell] > Air.STORM_POUR and Vector2(air.bolt_at().x - spot.x, air.bolt_at().z - spot.z).length() < 45.0, "the bolt comes out of the heavy rain")
	await process_frame
	await process_frame
	_check(storm.strikes == 1 and storm._at == air.bolt_at(), "the bolt is shown where it struck")
	await _clear_sky()
	await _ticks(400)
	_check(storm.strikes <= 2, "it stops with the rain")
	storm.strike(spot)
	await process_frame
	await process_frame
	var out := storm.glare
	_check(out > 0.02 and out < 0.15 and storm._white.color.a == 0.0, "from the seat a flash is faint and never whitens the screen")
	# It fades by the frame, and a busy machine draws few frames in many ticks.
	var waited := 0.0
	while waited < 5.0 and not (storm.glare == 0.0 and storm._coming.is_empty()):
		await process_frame
		waited += root.get_process_delta_time()
	_check(storm.glare == 0.0 and not storm._bolt.visible and storm._coming.is_empty(), "a flash fades and its thunder is played")
	var own := _own_soldier()
	await _teleport(own, Vector3(120.0, 0.05, 40.0))
	await _possess(own)
	# On a busy machine the flight in starts late.
	await _until(func() -> bool: return me.mode == Commander.Mode.POSSESSED, 10.0)
	await _land()
	await _clear_sky()
	storm.strike(spot)
	await process_frame
	await process_frame
	_check(storm.glare > 0.7 and storm._white.color.a > 0.6 and storm._bolt.visible, "in the box it whitens the screen")
	var shook := 0.0
	for i in 60:
		await process_frame
		shook = maxf(shook, (current_scene.get_node("Fx") as Fx).shake)
	_check(shook > 0.7, "in the box thunder shakes the view")
	# The storm may have struck again meanwhile, somewhere else.
	storm._at = spot
	storm._force = 1.0
	var here := storm.loudness(own.position)
	var there := storm.loudness(seat)
	print("in the box %.1f dB, from the seat %.1f dB" % [here, there])
	_check(here - there > 25.0, "thunder is far quieter from the seat")
	await _ticks(200)
	prefs.set("flashes", false)
	storm.strike(spot)
	await process_frame
	await process_frame
	_check(storm.glare > 0.0 and storm.glare < 0.15 and storm._white.color.a == 0.0, "the setting keeps lightning dim in the box too")
	prefs.set("flashes", true)
	_finish("STORM")


func _clear_sky() -> void:
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(2)
