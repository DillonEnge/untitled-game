extends Node

# What the player hears at the table: the air conditioning, their own calm breath, and now and then somebody in the seats who
# whispers or moves. The battle comes up from the table only faintly: engines, and the hammer of a forge at work. Its shots and
# blasts are fx.gd's. On foot there is only the war.

const ROOM := preload("res://assets/sound/hall.ogg")
const ENGINE := preload("res://assets/sound/engine.wav")
const HAMMER := preload("res://assets/sound/metal1.wav")
const BREATHS: Array[AudioStream] = [preload("res://assets/sound/breath1.wav"), preload("res://assets/sound/breath2.wav"), preload("res://assets/sound/breath3.wav")]
const SEATS: Array[AudioStream] = [
	preload("res://assets/sound/whisper1.wav"), preload("res://assets/sound/whisper2.wav"),
	preload("res://assets/sound/whisper3.wav"), preload("res://assets/sound/whisper4.wav"),
	preload("res://assets/sound/shuffle1.wav"), preload("res://assets/sound/shuffle2.wav"),
	preload("res://assets/sound/shuffle3.wav"), preload("res://assets/sound/shuffle4.wav"),
]
# The seconds from one of these to the next, at least and at most.
const QUIET := Vector2(14.0, 45.0)
const BREATH := Vector2(4.6, 6.0)
const HAMMERS := Vector2(1.1, 1.5)
# How long the room takes to come and go, in seconds.
const FADE := 1.5
# How loud each is, in decibels.
const ROOM_DB := -17.0
const BREATH_DB := -25.0
const SEATS_DB := Vector2(-23.0, -16.0)
const ENGINE_DB := -31.0
const HAMMER_DB := -33.0

var _room := AudioStreamPlayer.new()
var _breath := AudioStreamPlayer.new()
var _seats := AudioStreamPlayer3D.new()
var _motors := AudioStreamPlayer.new()
var _hammer := AudioStreamPlayer.new()
var _level := 0.0
var _seats_wait := randf_range(QUIET.x, QUIET.y) * 0.5
var _breath_wait := 2.0
var _hammer_wait := 0.0
# How many engines are heard, eased.
var _engines := 0.0


func _ready() -> void:
	_room.stream = ROOM
	(_room.stream as AudioStreamOggVorbis).loop = true
	var hum := ENGINE.duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = int(hum.get_length() * hum.mix_rate)
	_motors.stream = hum
	_motors.pitch_scale = 0.75
	_hammer.stream = HAMMER
	_hammer.pitch_scale = 0.7
	_seats.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_seats.panning_strength = 1.6
	for player: Node in [_room, _breath, _seats, _motors, _hammer]:
		add_child(player)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var prefs := get_node("/root/Prefs")
	var at_table := cam != null and cam.global_position.y > Rules.GLASS_H
	_level = move_toward(_level, 1.0 if at_table else 0.0, delta / FADE)
	var room := _level * float(prefs.get("music"))
	if room > 0.0:
		if not _room.playing:
			_room.play()
		_room.volume_db = linear_to_db(room) + ROOM_DB
	else:
		for player: Node in [_room, _breath, _seats]:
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
			_seats.pitch_scale = randf_range(0.85, 1.08)
			_seats.volume_db = linear_to_db(room) + randf_range(SEATS_DB.x, SEATS_DB.y)
			# The seats are behind the player and to the sides.
			_seats.global_position = cam.global_transform * Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(0.5, 2.0))
			_seats.play()
	_hear_table(_level * float(prefs.get("sound")), delta)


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
	_hammer_wait -= delta
	if loud <= 0.0 or _hammer_wait > 0.0:
		return
	_hammer_wait = randf_range(HAMMERS.x, HAMMERS.y)
	for director: MatchDirector in Simulated.find_all(MatchDirector):
		for slot: int in director.gen_left:
			if float(director.gen_left[slot]) > 0.0:
				_hammer.volume_db = linear_to_db(loud) + HAMMER_DB
				_hammer.play()
				return
