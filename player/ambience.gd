extends Node

# What the player hears at the table: the air conditioning, their own calm breath, and now and then somebody in the seats who
# whispers or moves. The battle comes up from the table only
# faintly. Its engines are here, and all else in it is fx.gd's. On foot there is the war, and the wildlife: birds while the lamp
# is up, crickets and frogs under the moon. Neither sings in the rain.

const ROOM := preload("res://assets/sound/hall.ogg")
const BIRDS := preload("res://assets/sound/birds.ogg")
const CRICKETS := preload("res://assets/sound/crickets.ogg")
const ENGINE := preload("res://assets/sound/engine.wav")
const BREATHS: Array[AudioStream] = [preload("res://assets/sound/breath1.wav"), preload("res://assets/sound/breath2.wav"), preload("res://assets/sound/breath3.wav")]
# Two voices that say nothing, 40 s long. Any few seconds of it make one whisper, so none is heard twice.
const MURMUR := preload("res://assets/sound/murmur.ogg")
const SEATS: Array[AudioStream] = [
	preload("res://assets/sound/shuffle1.wav"), preload("res://assets/sound/shuffle2.wav"),
	preload("res://assets/sound/shuffle3.wav"), preload("res://assets/sound/shuffle4.wav"),
]
# The seconds from one of these to the next, at least and at most.
const QUIET := Vector2(14.0, 45.0)
const WHISPER := Vector2(6.0, 40.0)
const BREATH := Vector2(4.6, 6.0)
# How long the room takes to come and go, in seconds.
const FADE := 1.5
# How loud each is, in decibels.
const ROOM_DB := -17.0
const BREATH_DB := -25.0
const SEATS_DB := Vector2(-23.0, -16.0)
# Whispers have to come through the air conditioning, which is noise like they are.
const WHISPER_DB := Vector2(-18.0, -10.0)
const ENGINE_DB := -12.0 + Fx.GLASS_DB
# The wildlife on foot. From the seat the glass is between, as with every sound of the table.
const WILD_DB := -27.0

var _room := AudioStreamPlayer.new()
var _breath := AudioStreamPlayer.new()
var _seats := AudioStreamPlayer3D.new()
var _whisper := AudioStreamPlayer3D.new()
var _motors := AudioStreamPlayer.new()
var _birds := AudioStreamPlayer.new()
var _crickets := AudioStreamPlayer.new()
# How much of the wildlife sings, eased: a cloudburst silences it.
var _calm := 1.0
var _level := 0.0
var _seats_wait := randf_range(QUIET.x, QUIET.y) * 0.5
var _breath_wait := 2.0
var _whisper_wait := randf_range(WHISPER.x, WHISPER.y) * 0.5
# How much of the whisper is left, its whole length, and how loud it is.
var _whisper_left := 0.0
var _whisper_long := 1.0
var _whisper_db := 0.0
# How many engines are heard, eased.
var _engines := 0.0


func _ready() -> void:
	_room.stream = ROOM
	(_room.stream as AudioStreamOggVorbis).loop = true
	add_child(_birds)
	add_child(_crickets)
	_motors.stream = Fx.endless(Fx.behind_glass(ENGINE))
	_motors.pitch_scale = 0.75
	_whisper.stream = MURMUR
	for behind: AudioStreamPlayer3D in [_seats, _whisper]:
		behind.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		behind.panning_strength = 1.6
	for player: Node in [_room, _breath, _seats, _whisper, _motors]:
		add_child(player)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var prefs := get_node("/root/Prefs")
	var at_table := cam != null and not Rules.under_glass(cam.global_position)
	_level = move_toward(_level, 1.0 if at_table else 0.0, delta / FADE)
	var room := _level * float(prefs.get("music"))
	if room > 0.0:
		if not _room.playing:
			_room.play()
		_room.volume_db = linear_to_db(room) + ROOM_DB
	else:
		for player: Node in [_room, _breath, _seats, _whisper]:
			player.call("stop")
	if at_table and room > 0.0:
		_breath_wait -= delta
		if _breath_wait <= 0.0:
			_breath_wait = randf_range(BREATH.x, BREATH.y)
			_breath.stream = BREATHS.pick_random()
			_breath.volume_db = linear_to_db(room) + BREATH_DB
			_breath.play()
		_seats_wait -= delta
		if _seats_wait <= 0.0:
			_seats_wait = randf_range(QUIET.x, QUIET.y)
			_seats.stream = SEATS.pick_random()
			_seats.pitch_scale = randf_range(0.92, 1.08)
			_seats.volume_db = linear_to_db(room) + randf_range(SEATS_DB.x, SEATS_DB.y)
			# The seats are behind the player and to the sides.
			_seats.global_position = cam.global_transform * Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(0.5, 2.0))
			_seats.play()
		_hear_whisper(cam, room, delta)
	_hear_table(_level * float(prefs.get("sound")), delta)
	_hear_wild(cam, float(prefs.get("sound")), delta)


# Somebody whispers, at any time, for any while and from anywhere behind. It swells and dies away, so it never starts on a word.
func _hear_whisper(cam: Camera3D, room: float, delta: float) -> void:
	if _whisper_left > 0.0:
		_whisper_left -= delta
		if _whisper_left <= 0.0:
			_whisper.stop()
			return
		var swell := sin(PI * _whisper_left / _whisper_long)
		_whisper.volume_db = linear_to_db(room * maxf(0.001, sqrt(swell))) + _whisper_db
		return
	_whisper_wait -= delta
	if _whisper_wait <= 0.0:
		_whisper_wait = randf_range(WHISPER.x, WHISPER.y)
		_whisper_long = randf_range(1.2, 5.0)
		_whisper_left = _whisper_long
		_whisper_db = randf_range(WHISPER_DB.x, WHISPER_DB.y)
		_whisper.pitch_scale = randf_range(0.86, 1.14)
		_whisper.volume_db = -60.0
		_whisper.global_position = cam.global_transform * Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(0.5, 2.0))
		_whisper.play(randf_range(0.0, 33.0))


func _hear_table(loud: float, delta: float) -> void:
	var moving := 0
	for humvee: Humvee in Simulated.find_all(Humvee):
		if humvee.driver != null and (humvee.duty == Humvee.Duty.MOVE or absf(humvee.speed) > 1.0):
			moving += 1
	_engines = lerpf(_engines, minf(1.0, moving * 0.4), minf(1.0, delta * 2.0))
	if loud * _engines < 0.01:
		_motors.stop()
	else:
		if not _motors.playing:
			_motors.play()
		_motors.volume_db = linear_to_db(loud * _engines) + ENGINE_DB


func _hear_wild(cam: Camera3D, loud: float, delta: float) -> void:
	for air: Air in Simulated.find_all(Air):
		if cam == null or air.warm.is_empty():
			return
		_calm = move_toward(_calm, 1.0 - 0.9 * smoothstep(0.05, 0.4, air.downpour(cam.global_position)), delta / 4.0)
		var up := air.lamp().y / Air.LAMP_R
		for wild: AudioStreamPlayer in [_birds, _crickets]:
			# They hand over while the lamp is near the edge of the table.
			var part := smoothstep(-0.12, 0.2, up if wild == _birds else -up) * _calm * loud
			if part < 0.01:
				wild.stop()
				continue
			var out := not Rules.under_glass(cam.global_position)
			var sound: AudioStream = BIRDS if wild == _birds else CRICKETS
			if out:
				sound = Fx.behind_glass(sound)
			if wild.stream != sound:
				(sound as AudioStreamOggVorbis).loop = true
				wild.stream = sound
			wild.volume_db = linear_to_db(part) + WILD_DB + (Fx.GLASS_DB if out else 0.0)
			if not wild.playing:
				wild.play(randf() * wild.stream.get_length())
