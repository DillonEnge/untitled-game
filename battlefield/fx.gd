class_name Fx
extends Node3D

# Sound, flashes and debris on this machine. The match says what happened, and nothing here changes it.
# Simulated code reaches it as Fx.live, inside Simulated.view().
static var live: Fx

const SOUNDS := {
	"shot": preload("res://assets/sound/shot.wav"),
	"hit": preload("res://assets/sound/hit.wav"),
	"clank": preload("res://assets/sound/clank.wav"),
	"dirt": preload("res://assets/sound/dirt.wav"),
	"launch": preload("res://assets/sound/launch.wav"),
	"whistle": preload("res://assets/sound/whistle.wav"),
	"boom": preload("res://assets/sound/boom.wav"),
	"death": preload("res://assets/sound/death.wav"),
	"hurt": preload("res://assets/sound/hurt.wav"),
	"ping": preload("res://assets/sound/ping.wav"),
	"nod": preload("res://assets/sound/nod.wav"),
	"shake": preload("res://assets/sound/shake.wav"),
	"laugh": preload("res://assets/sound/laugh.wav"),
	"engine": preload("res://assets/sound/engine.wav"),
}
const HELMET := preload("res://assets/sculta/helmet.glb")
# More short effects than this at once are left out.
const MOST := 80
# The whistle is this long, and ends as the rocket lands.
const WHISTLE := 1.5
# A rocket that lands this near shakes the view on foot.
const SHAKE_RANGE := 60.0
const OLIVE := Color(0.29, 0.33, 0.18)

# How hard the view shakes now, 0 to 1. MacroRig reads it.
var shake := 0.0
# How often each effect played. Tests read it.
var played := {}

var _rings := {}
# What each head's ping and gesture clocks last read.
var _clocks := {}
var _engine: AudioStreamPlayer
var _red: ColorRect
var _mark: Label
var _notice: Label
var _mark_left := 0.0
var _notice_left := 0.0
var _body: Soldier
var _body_hp := 0
var _mended := false


func _enter_tree() -> void:
	live = self


func _ready() -> void:
	var hum := (SOUNDS["engine"] as AudioStreamWAV).duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = int(hum.get_length() * hum.mix_rate)
	_engine = AudioStreamPlayer.new()
	_engine.stream = hum
	add_child(_engine)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_red = ColorRect.new()
	_red.color = Color(0.8, 0.05, 0.02, 0.0)
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_red)
	_mark = _text(layer, 34)
	_notice = _text(layer, 30)


func _text(layer: CanvasLayer, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	layer.add_child(label)
	return label


func _process(delta: float) -> void:
	_mend_web()
	shake = maxf(0.0, shake - delta * 1.6)
	_red.color.a = maxf(0.0, _red.color.a - delta * 1.2)
	_mark_left -= delta
	_notice_left -= delta
	var view := get_viewport().get_visible_rect().size
	_mark.visible = _mark_left > 0.0
	_mark.size = Vector2(120, 60)
	_mark.position = view * 0.5 - _mark.size * 0.5
	_notice.visible = _notice_left > 0.0
	_notice.size = Vector2(view.x, 40)
	_notice.position = Vector2(0.0, view.y * 0.24)
	var me := _me()
	_watch_body(me)
	_hum(me)
	_show_landings()
	_watch_heads(me)


# ponytail: works around Cheetah 0.52.0. A web release leaves out the dev() commands, but is packed with the debug build's
# schema, so every Simulated.view() event has the wrong number and is dropped: no shots, blasts or deaths.
# Reading the schema from the running program puts the numbers right. Remove when the export packs its own.
func _mend_web() -> void:
	if _mended or not OS.has_feature("web"):
		return
	var program := get_node("/root/Purr").get("simulation") as Object
	# Empty until the page's program has started.
	_mended = program != null and str(program.call("_text_of", "work.schema()")) != ""
	if _mended:
		program.call("schema")


# Your own soldier: a red flash when it is hurt.
func _watch_body(me: Commander) -> void:
	var body: Soldier = null
	if me != null and me.mode == Commander.Mode.POSSESSED and is_instance_valid(me.possessed):
		body = me.possessed
	if body != null and body == _body and body.hp < _body_hp:
		_red.color.a = 0.45
		_flat("hurt")
	_body = body
	_body_hp = body.hp if body != null else 0


func _hum(me: Commander) -> void:
	var ride: Humvee = null
	if me != null and me.mode == Commander.Mode.POSSESSED and is_instance_valid(me.possessed):
		ride = me.possessed.ride
	if ride == null:
		_engine.stop()
		return
	if not _engine.playing:
		_engine.play()
	var speed := absf(ride.speed) / Rules.HUMVEE_SPEED
	_engine.pitch_scale = 0.8 + speed
	_engine.volume_db = linear_to_db(maxf(_volume(), 0.001)) - 16.0 + 6.0 * speed


# A ring on the ground where each flying rocket comes down, for both sides, and a whistle as it falls.
func _show_landings() -> void:
	var flying := {}
	for rocket: Rocket in Simulated.find_all(Rocket):
		var id := rocket.get_instance_id()
		flying[id] = true
		var ring := _rings.get(id) as Node3D
		if ring == null:
			ring = make_ring(Rules.ROCKET_RADIUS, 0.35, Color(1.0, 0.25, 0.1))
			ring.set_meta("whistled", false)
			add_child(ring)
			_rings[id] = ring
			_count("landing")
		ring.position = rocket.target - Vector3(0.0, 0.3, 0.0)
		var left := rocket.flight - rocket.age
		# It beats faster as the rocket gets near.
		ring.visible = left < 0.6 or fmod(left, 0.5) < 0.35
		if left < WHISTLE and not bool(ring.get_meta("whistled")):
			ring.set_meta("whistled", true)
			play("whistle", rocket.target, -6.0)
	for id: int in _rings.keys():
		if not flying.has(id):
			(_rings[id] as Node3D).queue_free()
			_rings.erase(id)


static func make_ring(radius: float, thick: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thick
	torus.outer_radius = radius
	ring.mesh = torus
	# Drawn after the clouds, so an order still shows under them.
	var mat := _glow(color)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 2
	ring.material_override = mat
	return ring


static func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


# met is a Soldier.Hit. shooter is the player who fired, or 0 when the soldier fired on its own.
func shot(from: Vector3, to: Vector3, met: int, shooter: int) -> void:
	play("shot", from, -4.0)
	_flash(from, 0.2, Color(1.0, 0.85, 0.4), 0.08)
	var me := _me()
	var mine := shooter != 0 and me != null and me.owner_id == shooter
	# The round has to get there first.
	await get_tree().create_timer(from.distance_to(to) / Tracer.SPEED).timeout
	match met:
		Soldier.Hit.COVER:
			play("dirt", to)
			_burst(to, Color(0.55, 0.52, 0.45), 6, 2.0)
		Soldier.Hit.HURT:
			_burst(to, Color(0.9, 0.3, 0.15), 10, 3.0)
			if mine:
				_hit_mark("x", Color(1.0, 0.35, 0.25))
				_flat("hit")
		Soldier.Hit.HELMET:
			play("clank", to)
			_burst(to, Color(1.0, 0.95, 0.6), 8, 4.0)
			_throw_helmet(to, from.direction_to(to))
			if mine:
				_hit_mark("O", Color(1.0, 0.9, 0.4))


func launch(at: Vector3) -> void:
	play("launch", at)
	_flash(at, 0.9, Color(1.0, 0.8, 0.4), 0.08)


# On the ground it digs up dirt. A rocket shot down in the air, or a wreck, only flashes.
func boom(at: Vector3, ground: bool) -> void:
	play("boom", at, 3.0)
	if ground:
		(get_node("../WarView") as WarView).crater(at)
	_flash(at, Rules.ROCKET_RADIUS if ground else 2.5, Color(1.0, 0.6, 0.2, 0.7), 0.22)
	_burst(at, Color(0.35, 0.3, 0.25) if ground else Color(1.0, 0.7, 0.3), 26, 11.0)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		shake = maxf(shake, 1.0 - cam.global_position.distance_to(at) / SHAKE_RANGE)


func death(at: Vector3, slot: int) -> void:
	play("death", at)
	_burst(at + Vector3(0.0, 0.7, 0.0), Color(0.2, 0.5, 1.0) if slot == 0 else Color(0.95, 0.28, 0.22), 18, 4.0)


func _watch_heads(me: Commander) -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if _started("ping%d" % head.slot, head.ping_left):
			_flat("ping")
			_burst(head.ping_at, Color.WHITE, 8, 3.0)
		if _started("emote%d" % head.slot, head.emote_left):
			_tell(head.emote, me != null and me.slot == head.slot)


# The clocks only run down, so one that rises has started over. It can rise over several drawn frames and counts once.
func _started(clock: String, left: float) -> bool:
	var last := _clocks.get(clock, Vector2.ZERO) as Vector2
	var rising := left > last.x
	_clocks[clock] = Vector2(left, 1.0 if rising else 0.0)
	return rising and last.y == 0.0


func _tell(kind: int, mine: bool) -> void:
	var name_of: String = ["", "nod", "shake", "laugh"][kind]
	_flat(name_of)
	var told: String = ["", "NOD", "SHAKE YOUR HEAD", "LAUGH"][kind] if mine else ["", "NODS", "SHAKES THEIR HEAD", "LAUGHS AT YOU"][kind]
	_notice.text = ("YOU " if mine else "ENEMY ") + told
	_notice_left = 1.8


func play(what: String, at: Vector3, db := 0.0) -> void:
	_count(what)
	if get_child_count() > MOST or _volume() <= 0.0:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = SOUNDS[what]
	# From the seat over the table every fight is far off, so sound carries farther the higher the camera is.
	var cam := get_viewport().get_camera_3d()
	player.unit_size = 14.0 + (maxf(0.0, cam.global_position.y) if cam != null else 0.0)
	player.volume_db = db + linear_to_db(_volume())
	player.pitch_scale = randf_range(0.93, 1.07)
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = at
	player.play()


# A sound with no place: your own hits, pings and gestures.
func _flat(what: String) -> void:
	_count(what)
	if get_child_count() > MOST or _volume() <= 0.0:
		return
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[what]
	player.volume_db = linear_to_db(_volume()) - 4.0
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


# By path: a test script compiles this file before the autoload names exist.
func _volume() -> float:
	return float(get_node("/root/Prefs").get("sound"))


func _count(what: String) -> void:
	played[what] = int(played.get(what, 0)) + 1


func _hit_mark(text: String, color: Color) -> void:
	_count("mark")
	_mark.text = text
	_mark.add_theme_color_override("font_color", color)
	_mark_left = 0.16


func _flash(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	if get_child_count() > MOST:
		return
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	ball.mesh = sphere
	ball.material_override = _glow(color)
	add_child(ball)
	ball.global_position = at
	ball.scale = Vector3.ONE * 0.3
	var tween := ball.create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE, seconds)
	tween.tween_callback(ball.queue_free)


func _burst(at: Vector3, color: Color, count: int, speed: float) -> void:
	if get_child_count() > MOST:
		return
	var bits := CPUParticles3D.new()
	var box := BoxMesh.new()
	# Bits grow with distance, or nobody at the table could see them.
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(at) if cam != null else 0.0
	box.size = Vector3.ONE * maxf(0.07, far * 0.0035)
	box.material = _glow(color)
	bits.mesh = box
	bits.amount = count
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.lifetime = 0.7
	bits.direction = Vector3.UP
	bits.spread = 70.0
	bits.initial_velocity_min = speed * 0.5
	bits.initial_velocity_max = speed
	bits.finished.connect(bits.queue_free)
	add_child(bits)
	bits.global_position = at
	bits.emitting = true


func _throw_helmet(at: Vector3, way: Vector3) -> void:
	if get_child_count() > MOST:
		return
	var lost := HELMET.instantiate() as Node3D
	for mesh: MeshInstance3D in ([lost] if lost is MeshInstance3D else lost.find_children("*", "MeshInstance3D", true, false)):
		mesh.material_override = _glow(OLIVE)
	add_child(lost)
	# The model's middle is about 1.2 above its own origin.
	lost.global_position = Vector3(at.x, at.y - 1.2, at.z)
	var land := lost.global_position + Vector3(way.x, 0.0, way.z) * 2.5
	var tween := lost.create_tween()
	tween.tween_property(lost, "global_position", Vector3(land.x, lost.global_position.y + 0.9, land.z), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(lost, "rotation", Vector3(1.4, 2.0, 0.6), 0.35)
	tween.tween_property(lost, "global_position", Vector3(land.x + way.x, -1.0, land.z + way.z), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(1.5)
	tween.tween_callback(lost.queue_free)


func _me() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null
