extends Node

# Writes what happens in this match to files for the page at /sims/: what is now, a few times a second, and all of it for a
# replay. See tools/sims.sh.

const EVERY_MS := 100
# Seconds of the match between two frames of a replay, and between two looks at the weather in it.
const FRAME := 0.5
const SKY := 4.0
const HILLS := Vector2i(60, 32)

# Without its ending. The hills and all else that stays go to a second file, named .map.json.
var path := ""
var bots: Array = []
# Who won, once that is known: blue, red or none.
var result := ""
var _next := 0
var _began := Time.get_ticks_msec()
var _id := "%d-%d" % [OS.get_process_id(), int(Time.get_unix_time_from_system())]
var _mapped := false
var _replay: FileAccess
var _frame_at := 0.0
var _sky_at := 0.0
var _last := {}
# Short names for units, by instance.
var _names := {}


func _process(_delta: float) -> void:
	if Simulated.find_all(MatchDirector).is_empty() or Simulated.find_all(Air).is_empty():
		return
	if not _mapped:
		_mapped = true
		var map := _map()
		_write(".map.json", map)
		if OS.get_environment("SIM_REPLAY") != "":
			_replay = FileAccess.open(OS.get_environment("SIM_REPLAY"), FileAccess.WRITE)
			if _replay != null:
				_replay.store_line(JSON.stringify(map))
	if Match.time >= _frame_at:
		_frame_at = Match.time + FRAME
		_record(_now())
	if Time.get_ticks_msec() >= _next:
		_next = Time.get_ticks_msec() + EVERY_MS
		_write(".json", _now())


func finish(who: String) -> void:
	result = who
	_write(".json", _now())
	_record(_now())
	if _replay != null:
		_replay.close()


# A line with what is new since the last one.
func _record(now: Dictionary) -> void:
	if _replay == null:
		return
	now.erase("speed")
	if Match.time < _sky_at:
		for key: String in ["cloud", "rain", "wind", "water"]:
			now.erase(key)
	else:
		_sky_at = Match.time + SKY
	var news := {}
	for key: String in now:
		if not _last.has(key) or _last[key] != now[key]:
			news[key] = now[key]
			_last[key] = now[key]
	_replay.store_line(JSON.stringify(news))


# In one step, so nobody reads half a file.
func _write(ending: String, what: Dictionary) -> void:
	var file := FileAccess.open(path + ending + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(what))
	file.close()
	DirAccess.rename_absolute(path + ending + ".new", path + ending)


func _map() -> Dictionary:
	var rules: Rules = Simulated.find_all(Rules)[0]
	var hills := []
	for row in HILLS.y:
		for col in HILLS.x:
			var x := ((col + 0.5) / HILLS.x * 2.0 - 1.0) * Rules.TABLE_HX
			var z := ((row + 0.5) / HILLS.y * 2.0 - 1.0) * Rules.TABLE_HZ
			hills.append(snappedf(rules.ground(Vector3(x, 0.0, z)), 0.1))
	var river := []
	for i in 49:
		var z := (i / 24.0 - 1.0) * Rules.TABLE_HZ
		river.append([snappedf(Rules.river_x(z), 0.1), z])
	var ponds := []
	for spot in Air.pond_spots():
		for side: float in [1.0, -1.0]:
			var edge := []
			for i in 24:
				var out := spot.y * Air.shore(TAU * i / 24.0, spot)
				edge.append([snappedf((spot.x + cos(TAU * i / 24.0) * out) * side, 0.1), snappedf(spot.z + sin(TAU * i / 24.0) * out, 0.1)])
			ponds.append({"at": [spot.x * side, spot.z], "edge": edge})
	return {"id": _id, "table": [Rules.TABLE_HX, Rules.TABLE_HZ], "base": Rules.BASE_X, "hills": [HILLS.x, HILLS.y, hills], "river": river, "ponds": ponds, "air": [Air.COLS, Air.ROWS], "full": [Rules.HEART_HP, Rules.GLASS_HP]}


func _now() -> Dictionary:
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var air: Air = Simulated.find_all(Air)[0]
	var out := {"id": _id, "number": int(OS.get_environment("SIM_NUMBER")), "time": snappedf(Match.time, 0.1), "left": int(director.time_left), "speed": snappedf(Match.time * 1000.0 / maxf(1.0, Time.get_ticks_msec() - _began), 0.1), "result": result, "seats": [{}, {}]}
	for bot: Bot in bots:
		var side := Bot.side(bot.seat)
		if side == null:
			continue
		var heart := BotArmy.heart(bot.seat)
		var body: Variant = side.possessed if side.mode != Commander.Mode.TABLE else null
		out.seats[bot.seat] = {
			"level": Bot.LEVELS[Bot.level if bot.skill < 0 else bot.skill].name, "temper": BotStrategist.Temper.keys()[bot.strategist.temper],
			"plan": BotStrategist.Posture.keys()[bot.strategist.posture], "army": BotArmy.State.keys()[bot.army.state],
			"heart": heart.hp if heart != null else 0, "glass": heart.glass_hp if heart != null else 0,
			"metal": int(director.metal_bank.get(bot.seat, 0)), "oil": int(director.oil_bank.get(bot.seat, 0)), "arms": int(director.arms_bank.get(bot.seat, 0)),
			"soldiers": bot.soldiers(side).size(), "workers": bot.workers(side).size(),
			"inside": _spot(body.position) if is_instance_valid(body) else [],
		}
	var units := []
	for kind: Script in [Worker, Soldier, Humvee]:
		for unit: Node3D in Simulated.find_all(kind):
			if int(unit.get("hp")) > 0 and unit.get("ride") == null and not (unit is Mlrs and not (unit as Mlrs).built()):
				units.append(["w" if unit is Worker else "s" if unit is Soldier else "m" if unit is Mlrs else "h", int(unit.get("slot") if unit is Humvee else unit.get("team_slot"))] + _spot(unit.position) + [_name_of(unit)])
	out["units"] = units
	out["metal"] = Simulated.find_all(Deposit).filter(func(one: Deposit) -> bool: return one.remaining > 0).map(func(one: Deposit) -> Array: return _spot(one.position))
	out["trees"] = Simulated.find_all(BoardTree).map(func(one: BoardTree) -> Array: return _spot(one.position))
	out["houses"] = Simulated.find_all(Building).map(func(one: Building) -> Array: return _spot(one.position))
	out["bridges"] = Simulated.find_all(Bridge).map(func(one: Bridge) -> Array: return [one.slot, one.built()] + _spot(one.position))
	out["trenches"] = Simulated.find_all(Trench).map(func(one: Trench) -> Array: return [one.slot, one.built()] + _spot(one.position) + [snappedf(one.global_rotation.y, 0.01)])
	out["pipes"] = Simulated.find_all(Pipe).map(func(one: Pipe) -> Array: return [one.slot, one.built(), Array(one.line).map(_spot)])
	out["rockets"] = Simulated.find_all(Rocket).map(func(one: Rocket) -> Array: return [one.slot, one.high] + _spot(one.position) + _spot(one.target) + [_name_of(one)])
	out["water"] = range(Air.POND_COUNT).map(func(i: int) -> float: return snappedf(air.brim(i), 0.01))
	# One digit a cell: how much sight is lost there, 9 for all of it, and how hard it rains.
	var cloud := ""
	var rain := ""
	for i in air.cloud.size():
		cloud += str(clampi(int(air.cover(i) / Air.HIDES * 9.0), 0, 9))
		rain += str(clampi(int(air.pour[i] * 9.0), 0, 9))
	out["cloud"] = cloud
	out["rain"] = rain
	var wind := []
	for i in 18:
		var at := Vector3((i % 6 - 2.5) / 3.0 * Rules.TABLE_HX, 0.0, (i / 6 - 1) * 0.6 * Rules.TABLE_HZ)
		var push := air.wind(at)
		wind.append(_spot(at) + [snappedf(push.x, 0.1), snappedf(push.y, 0.1)])
	out["wind"] = wind
	return out


func _name_of(unit: Node) -> int:
	return _names.get_or_add(unit.get_instance_id(), _names.size())


func _spot(at: Vector3) -> Array:
	return [snappedf(at.x, 0.1), snappedf(at.z, 0.1)]
