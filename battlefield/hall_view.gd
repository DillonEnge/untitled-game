class_name HallView
extends Node3D

# The quiet championship hall around the table, and its audience. Only a show, at the players' scale: 300 to one human meter.
# Its lights are down for the match, and nothing in it moves. That is the point: the war is under the glass.

const SHADE := preload("res://battlefield/hall.gdshader")
const COLORS := {
	"walnut": Color(0.42, 0.26, 0.15),
	"panel": Color(0.24, 0.14, 0.085),
	"board": Color(0.07, 0.09, 0.17),
	"brass": Color(0.78, 0.62, 0.32),
	"carpet": Color(0.36, 0.06, 0.09),
	"stage": Color(0.2, 0.15, 0.12),
	"floor": Color(0.11, 0.12, 0.17),
	"navy": Color(0.13, 0.17, 0.3),
	"ivory": Color(0.62, 0.58, 0.5),
	"gold": Color(1.0, 0.82, 0.46),
	"blue": Color(0.12, 0.3, 0.66),
	"red": Color(0.62, 0.14, 0.12),
	"paper": Color(0.9, 0.89, 0.85),
	"water": Color(0.6, 0.72, 0.78),
	"light": Color(1.0, 0.96, 0.86),
	"skin": Color(0.8, 0.62, 0.5),
	"hair": Color(0.16, 0.11, 0.08),
	"chair": Color(0.3, 0.07, 0.09),
	"suit": Color.WHITE,
}
const SUITS: Array[Color] = [Color(0.12, 0.13, 0.17), Color(0.2, 0.2, 0.23), Color(0.1, 0.14, 0.24), Color(0.25, 0.21, 0.18), Color(0.3, 0.3, 0.33)]
# Seat rows at each end of the hall, matching the steps in hall.sculta.
const ROWS := 4
const SEATS := 11
const ROW_X := 1560.0
const ROW_STEP := 260.0
const SEAT_STEP := 215.0
const FLOOR := -482.0
const RISE := 80.0
const STAGE := -302.0
# How much of the lamp's light reaches the hall.
const SPILL := 0.6

var _mats: Array[ShaderMaterial] = []


func _ready() -> void:
	var hall := (load("res://assets/sculta/hall.glb") as PackedScene).instantiate()
	add_child(hall)
	for mesh: MeshInstance3D in hall.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _shade(String(mesh.name))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seat_audience()
	for turn: float in [0.0, PI]:
		_letter("WORLD CHAMPIONSHIP", 84.0, turn, Vector3(0.0, 560.0, -940.0))
		_letter("OIL AND IRON", 48.0, turn, Vector3(0.0, 478.0, -940.0))
		_letter("SILENCE", 110.0, turn + PI * 0.5, Vector3(0.0, 620.0, -2562.0))


func _shade(part: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADE
	_mats.append(mat)
	mat.set_shader_parameter("paint", COLORS[part])
	mat.set_shader_parameter("glow", 1.0 if part == "light" else 0.0)
	mat.set_shader_parameter("stuff", 1.0 if part in ["walnut", "panel", "stage"] else 2.0 if part in ["carpet", "floor"] else 3.0 if part in ["brass", "gold"] else 0.0)
	mat.set_shader_parameter("cloth", 1.0 if part in ["blue", "red"] else 0.0)
	return mat


func _process(_delta: float) -> void:
	for air: Air in Simulated.find_all(Air):
		var from := SkyView.shine(air)
		from.w *= SPILL
		for mat in _mats:
			mat.set_shader_parameter("lamp", from)
			mat.set_shader_parameter("lamp_color", SkyView.shade(air))


# Text on a board, facing the table. at is where it hangs before it is turned round the hall.
func _letter(text: String, tall: float, turn: float, at: Vector3) -> void:
	var letters := TextMesh.new()
	letters.text = text
	letters.font_size = 64
	letters.pixel_size = tall / 64.0
	letters.depth = 5.0
	letters.curve_step = 4.0
	var sign_of := MeshInstance3D.new()
	sign_of.mesh = letters
	sign_of.material_override = _shade("gold")
	sign_of.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_of.transform = Transform3D(Basis(Vector3.UP, turn), Basis(Vector3.UP, turn) * at)
	add_child(sign_of)


func _seat_audience() -> void:
	var seats: Array[Transform3D] = []
	# Who whispers with whom, see hall.gdshader. An odd one at the end of a row has nobody.
	var ways: Array[Color] = []
	for side: float in [1.0, -1.0]:
		for row in ROWS:
			for seat in SEATS:
				# Every row sits half a seat over from the one in front, and everyone looks at the table.
				var at := Vector3(side * (ROW_X + ROW_STEP * row), FLOOR + RISE * (row + 1), (seat - (SEATS - 1) * 0.5 + 0.25 * (1 if row % 2 == 0 else -1)) * SEAT_STEP)
				seats.append(Transform3D(Basis.looking_at(Vector3(-at.x, 0.0, -at.z * 0.5)), at))
				var next := (1.0 if seat % 2 == 0 else -1.0) if seat < SEATS - 1 or SEATS % 2 == 0 else 0.0
				ways.append(Color(-side * next, randf(), fposmod((side * (row + 1) * 20.0 + seat / 2) * 0.618, 1.0)))
	# The arbiter, at the desk on the stage.
	seats.append(Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-800.0, STAGE, 0.0)))
	ways.append(Color(0.0, randf(), 0.0))
	var person := (load("res://assets/sculta/spectator.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		var crowd := MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_3D
		crowd.use_colors = true
		crowd.use_custom_data = true
		crowd.mesh = part.mesh
		crowd.instance_count = seats.size()
		for i in seats.size():
			crowd.set_instance_transform(i, seats[i])
			crowd.set_instance_custom_data(i, ways[i])
			var tone := 0.75 + 0.1 * float((i * 7) % 5)
			crowd.set_instance_color(i, SUITS[(i * 3 + i / 4) % SUITS.size()] if part.name == "suit" else Color(tone, tone, tone) if part.name == "skin" else Color.WHITE)
		var show := MultiMeshInstance3D.new()
		show.multimesh = crowd
		var mat := _shade(String(part.name))
		mat.set_shader_parameter("alive", 0.0 if part.name == "chair" else 1.0)
		show.material_override = mat
		show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(show)
	person.free()
