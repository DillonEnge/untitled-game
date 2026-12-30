extends Node

# What the player hears at the table: slow music, and now and then a whisper close to one ear. On foot there is only the war.

const MUSIC := preload("res://assets/sound/hall.ogg")
const WHISPERS: Array[AudioStream] = [
	preload("res://assets/sound/whisper1.wav"), preload("res://assets/sound/whisper2.wav"),
	preload("res://assets/sound/whisper3.wav"), preload("res://assets/sound/whisper4.wav"),
]
# The seconds between two whispers, at least and at most.
const QUIET := Vector2(28.0, 75.0)
# How long the music takes to come and go, in seconds.
const FADE := 1.5

var _music := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer3D.new()
var _level := 0.0
var _wait := randf_range(QUIET.x, QUIET.y) * 0.5


func _ready() -> void:
	_music.stream = MUSIC
	(_music.stream as AudioStreamOggVorbis).loop = true
	add_child(_music)
	_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_voice.panning_strength = 1.6
	add_child(_voice)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var volume := float(get_node("/root/Prefs").get("music"))
	var at_table := cam != null and cam.global_position.y > Rules.GLASS_H
	_level = move_toward(_level, 1.0 if at_table else 0.0, delta / FADE)
	var loud := _level * volume
	if loud <= 0.0:
		_music.stop()
		_voice.stop()
		return
	if not _music.playing:
		_music.play()
	_music.volume_db = linear_to_db(loud) - 9.0
	_wait -= delta
	if _wait > 0.0 or not at_table:
		return
	_wait = randf_range(QUIET.x, QUIET.y)
	_voice.stream = WHISPERS.pick_random()
	_voice.pitch_scale = randf_range(0.82, 1.05)
	_voice.volume_db = linear_to_db(volume) - randf_range(8.0, 14.0)
	_voice.global_position = cam.global_transform * Vector3(1.5 if randf() < 0.5 else -1.5, 0.0, randf_range(-0.3, 1.0))
	_voice.play()
