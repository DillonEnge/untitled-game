extends "res://tests/harness.gd"

# The cloud shader looks for rain only in the cells that AirView marks. Checks that no rain it would draw is skipped,
# for wind of any direction.

# The most the wind carries rain on its way down, in meters.
const CARRIED := 28.0


func _run() -> void:
	if not await _boot():
		return
	var air: Air = Simulated.find_all(Air)[0]
	var view := current_scene.get_node("AirView")
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var missed := 0
	var drawn := 0
	for look in 16:
		Simulated.send_command(director.debug_set_hour, [Air.NOON + look * 21.0])
		# A heavy cloud on some looks, so there is always rain with hard edges.
		if look % 4 == 0:
			Simulated.send_command(director.debug_set_air, [Vector3(-60.0, 0.0, 20.0), 40.0, 1.4, 0.5])
		await _ticks(90)
		var fine: Image = view.call("_paint", air)
		var marks: Image = view.call("_mark", air)
		for y in fine.get_height():
			for x in fine.get_width():
				if fine.get_pixel(x, y).b < 0.02:
					continue
				drawn += 1
				var at := (Vector2(x, y) + Vector2.ONE * 0.5) / 4.0
				for way in 8:
					var cell := Vector2i((at + Vector2.from_angle(way * PI / 4.0) * CARRIED / Air.CELL).floor())
					if Rect2i(0, 0, Air.COLS, Air.ROWS).has_point(cell) and marks.get_pixelv(cell).r < 0.5:
						missed += 1
	_check(missed == 0, "no rain is skipped: %d missed" % missed)
	_check(drawn > 0, "there was rain to find")
	_finish("BUSY")
