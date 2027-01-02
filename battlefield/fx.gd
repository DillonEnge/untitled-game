class_name Fx
extends Node3D

# Sound, flashes and debris on this machine. The match says what happened, and nothing here changes it.
# Simulated code reaches it as Fx.live, inside Simulated.view().
static var live: Fx

const SOUNDS := {
	# Real rifles, up close and from far off. One of each four is picked for every shot.
	"shot": [preload("res://assets/sound/shot1.wav"), preload("res://assets/sound/shot2.wav"), preload("res://assets/sound/shot3.wav"), preload("res://assets/sound/shot4.wav")],
	"far": [preload("res://assets/sound/far1.wav"), preload("res://assets/sound/far2.wav"), preload("res://assets/sound/far3.wav"), preload("res://assets/sound/far4.wav")],
	"thud": preload("res://assets/sound/thud.wav"),
	# Recordings too, see cut_blasts.py. A round sounds by what it strikes, in the order of Soldier.On.
	"dirt": [preload("res://assets/sound/dirt1.wav"), preload("res://assets/sound/dirt2.wav"), preload("res://assets/sound/dirt3.wav")],
	"metal": [preload("res://assets/sound/metal1.wav"), preload("res://assets/sound/metal2.wav"), preload("res://assets/sound/metal3.wav"), preload("res://assets/sound/metal4.wav")],
	"wood": [preload("res://assets/sound/wood1.wav"), preload("res://assets/sound/wood2.wav"), preload("res://assets/sound/wood3.wav")],
	"stone": [preload("res://assets/sound/stone1.wav"), preload("res://assets/sound/stone2.wav"), preload("res://assets/sound/stone3.wav")],
	"glass": [preload("res://assets/sound/glass1.wav"), preload("res://assets/sound/glass2.wav")],
	"launch": [preload("res://assets/sound/launch1.wav"), preload("res://assets/sound/launch2.wav"), preload("res://assets/sound/launch3.wav"), preload("res://assets/sound/launch4.wav")],
	"whistle": preload("res://assets/sound/whistle.wav"),
	"boom": [preload("res://assets/sound/boom1.wav"), preload("res://assets/sound/boom2.wav"), preload("res://assets/sound/boom3.wav")],
	"farboom": [preload("res://assets/sound/farboom1.wav"), preload("res://assets/sound/farboom2.wav")],
	"death": preload("res://assets/sound/death.wav"),
	"hurt": preload("res://assets/sound/hurt.wav"),
	"ping": preload("res://assets/sound/ping.wav"),
	"nod": preload("res://assets/sound/nod.wav"),
	"shake": preload("res://assets/sound/shake.wav"),
	"laugh": preload("res://assets/sound/laugh.wav"),
	"order": [preload("res://assets/sound/order1.wav"), preload("res://assets/sound/order2.wav"), preload("res://assets/sound/order3.wav"), preload("res://assets/sound/order4.wav"), preload("res://assets/sound/order5.wav"), preload("res://assets/sound/order6.wav")],
	"engine": preload("res://assets/sound/engine.wav"),
	"dry": preload("res://assets/sound/dry.wav"),
	"shatter": preload("res://assets/sound/shatter.wav"),
	"splash": preload("res://assets/sound/splash.wav"),
	"beat": [preload("res://assets/sound/beat1.wav"), preload("res://assets/sound/beat2.wav"), preload("res://assets/sound/beat3.wav")],
	"bare": [preload("res://assets/sound/bare1.wav"), preload("res://assets/sound/bare2.wav"), preload("res://assets/sound/bare3.wav")],
	"strike": [preload("res://assets/sound/strike1.wav"), preload("res://assets/sound/strike2.wav"), preload("res://assets/sound/strike3.wav")],
	"fire": preload("res://assets/sound/fire.wav"),
	"dome": preload("res://assets/sound/dome.wav"),
}
# The glass of the case takes this much off every sound from inside it, for a listener outside, and all but its low notes, see muffle.sh.
const GLASS_DB := -26.0
const HELMET := preload("res://assets/sculta/helmet.glb")
# More short effects than this at once are left out.
const MOST := 80
# The whistle is this long, and ends as the rocket lands.
const WHISTLE := 1.5
# A rocket that lands this near shakes the view on foot.
const SHAKE_RANGE := 60.0
# On foot a shot from this far off, in meters, has lost its crack, and its sound takes time to come.
const FAR_SHOT := 45.0
const FAR_BLAST := 110.0
const STRUCK: Array[String] = ["dirt", "metal", "wood", "stone", "glass", "splash"]
# How loud a round strikes, and how near it is at that strength. The shot itself is at 0, so whatever it meets it sounds the same,
# and only metal answers with a plink.
const STRIKE_DB := -20.0
const STRIKE_REACH := 9.0
const PLINK_DB := -6.0
const PLINK_REACH := 22.0
const DUST: Array[Color] = [Color(0.55, 0.52, 0.45), Color(1.0, 0.8, 0.45), Color(0.6, 0.45, 0.28), Color(0.62, 0.61, 0.58), Color(0.75, 0.9, 0.95), Color(0.2, 0.18, 0.2)]
const SOUND_SPEED := 340.0
# The end of the barrel in gun.sculta.
const MUZZLE := Vector3(0.26, 0.89, -0.8)
# The heart, the forge and the dome are at full strength this near, in meters. Ten times as far off they are 20 dB down.
const REACH := 9.0
const OLIVE := Color(0.29, 0.33, 0.18)

# The light of a shot on what stands around it. Seconds, meters and strength.
const FLARE_SEC := 0.09
const FLARE_REACH := 14.0
const FLARE := 6.0
# At most this many burn at once. The renderer lets eight reach one thing, and lightning is one of them.
const FLARES := 6

# How hard the view shakes now, 0 to 1. MacroRig reads it.
var shake := 0.0
# How often each effect played. Tests read it.
var played := {}

var _flares: Array[OmniLight3D] = []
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
# Whether the last frame was heard from outside the case.
var _outside := false


func _enter_tree() -> void:
	live = self


func _ready() -> void:
	_engine = AudioStreamPlayer.new()
	_engine.stream = endless(SOUNDS["engine"])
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


# The listener is outside the case.
func outside() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and not Rules.under_glass(cam.global_position)


static func behind_glass(sound: AudioStream) -> AudioStream:
	return load(sound.resource_path.replace("/sound/", "/sound/glass/"))


# What still rings when the listener goes through the glass gets quieter or louder with it.
func _cross_glass() -> void:
	var out := outside()
	if out == _outside:
		return
	_outside = out
	for player in get_children():
		if player is AudioStreamPlayer3D:
			(player as AudioStreamPlayer3D).volume_db += GLASS_DB if out else -GLASS_DB
			(player as AudioStreamPlayer3D).max_db += GLASS_DB if out else -GLASS_DB


func _process(delta: float) -> void:
	_mend_web()
	_cross_glass()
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
	for dome: Dome in Simulated.find_all(Dome):
		run(dome, "dome", Vector3(0.0, 1.5, 0.0), -5.0)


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
	# The hit that kills it also ends the control of it.
	var died := me != null and me.mode == Commander.Mode.SPECTATING and _body_hp > 0
	if died or body != null and body == _body and body.hp < _body_hp:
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
		if rocket.high:
			# Nothing lands.
			ring.visible = false
			continue
		ring.position = Vector3(rocket.target.x, 0.1, rocket.target.z)
		var left := rocket.flight - rocket.age
		# It beats faster as the rocket gets near.
		ring.visible = left < 0.6 or fmod(left, 0.5) < 0.35
		if left < WHISTLE and not bool(ring.get_meta("whistled")):
			ring.set_meta("whistled", true)
			play("whistle", rocket.target, -6.0)
	# A charge has one too. Its lamp and its clicks get faster as the fuse runs out.
	for bomb: Charge in Simulated.find_all(Charge):
		var id := bomb.get_instance_id()
		flying[id] = true
		var ring := _rings.get(id) as Node3D
		if ring == null:
			ring = make_ring(Rules.ROCKET_RADIUS, 0.35, Color(1.0, 0.25, 0.1))
			ring.position = Vector3(bomb.position.x, 0.1, bomb.position.z)
			add_child(ring)
			_rings[id] = ring
		var beat := 0.5 if bomb.left > 1.5 else 0.2
		var lit := fmod(bomb.left, beat) < beat * 0.5
		var lamp := bomb.get_node("Lamp") as Node3D
		if lit and not lamp.visible:
			play("dry", bomb.position, 2.0)
		lamp.visible = lit
		ring.visible = lit
	for id: int in _rings.keys():
		if not flying.has(id):
			(_rings[id] as Node3D).queue_free()
			_rings.erase(id)


# Its place is over the table: the shader puts it on the hills.
static func make_ring(radius: float, thick: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thick
	torus.outer_radius = radius
	torus.rings = clampi(int(radius * 2.0), 48, 256)
	torus.ring_segments = 8
	ring.mesh = torus
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/ring.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("hill_map", WarView.hill_map)
	# Drawn after the clouds, so an order still shows under them.
	mat.render_priority = 2
	ring.material_override = mat
	# The hills lift it, and the box that decides if it is in view does not know.
	ring.extra_cull_margin = Rules.HILL_TOP
	return ring


# The color of a ring, or of a plain block.
static func tint(node: GeometryInstance3D, color: Color) -> void:
	if node.material_override is ShaderMaterial:
		(node.material_override as ShaderMaterial).set_shader_parameter("color", color)
	else:
		(node.material_override as StandardMaterial3D).albedo_color = color


# Brighter than white, so it blooms.
static func hot(color: Color, times: float) -> Color:
	return Color(color.r * times, color.g * times, color.b * times, color.a)


static func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _own(shooter: int) -> bool:
	var me := _me()
	return shooter != 0 and me != null and me.owner_id == shooter


# By path and by name: a test compiles this file before the autoload names exist.
func _hands() -> Node:
	return get_node("../MacroRig").get("hands")


# shooter is the player who fired, or 0 when the soldier fired on its own.
func shot(from: Vector3, shooter: int) -> void:
	var mine := _own(shooter)
	_bang(from, mine)
	_flare(from + Vector3(0.0, 0.25, 0.0), 1.0)
	if mine:
		_hands().call("fired")
	else:
		_flash(from, 0.2, Color(1.0, 0.85, 0.4), 0.08)


# A round from there struck here. met is a Soldier.Hit, and on is a Soldier.On.
func landed(from: Vector3, to: Vector3, met: int, shooter: int, on: int) -> void:
	var mine := _own(shooter)
	if on == Soldier.On.DIRT and absf(Rules.bank(to)) < Rules.RIVER_HX:
		on = Soldier.On.WET
	if met == Soldier.Hit.COVER or met == Soldier.Hit.HURT:
		strike(on, to)
	match met:
		Soldier.Hit.COVER:
			_burst(to, hot(DUST[on], 1.5) if on == Soldier.On.METAL else DUST[on], 6, 2.0)
		Soldier.Hit.HURT:
			_burst(to, Color(0.9, 0.3, 0.15), 10, 3.0)
			if mine:
				_hit_mark("x", Color(1.0, 0.35, 0.25))
		Soldier.Hit.DEEP:
			# The glass gives, or what was hit goes off by itself.
			strike(on, to)
			_burst(to, hot(Color(1.0, 0.95, 0.6), 2.0), 12, 4.0)
			if mine:
				_hit_mark("X", Color(1.0, 0.85, 0.3))
		Soldier.Hit.TYRE:
			strike(Soldier.On.METAL, to)
			play("splash", to, -12.0)
			_burst(to, Color(0.5, 0.48, 0.44), 14, 3.0)
			if mine:
				_hit_mark("X", Color(1.0, 0.85, 0.3))
		Soldier.Hit.HELMET:
			strike(Soldier.On.METAL, to)
			_burst(to, hot(Color(1.0, 0.95, 0.6), 2.0), 8, 4.0)
			_throw_helmet(to, from.direction_to(to))
			if mine:
				_hit_mark("O", Color(1.0, 0.9, 0.4))


func strike(on: int, at: Vector3) -> void:
	var rings := on == Soldier.On.METAL
	play(STRUCK[on], at, PLINK_DB if rings else STRIKE_DB, true, PLINK_REACH if rings else STRIKE_REACH)


func _bang(from: Vector3, mine: bool) -> void:
	if mine:
		# In your own hands it is the loudest thing there is.
		_flat("shot", 0.0)
		return
	_count("shot")
	var cam := get_viewport().get_camera_3d()
	var far := from.distance_to(cam.global_position) if cam != null else 0.0
	if outside():
		# From the seat every shot is far off.
		play("far", from, -13.0)
		return
	if far > 10.0:
		await get_tree().create_timer(far / SOUND_SPEED).timeout
	play("shot" if far < FAR_SHOT else "far", from, -2.0 if far < FAR_SHOT else 1.0, false)


# Far off a blast is only its rumble, and comes later.
func _blast(at: Vector3, db: float, counts := true) -> void:
	if counts:
		_count("boom")
	var cam := get_viewport().get_camera_3d()
	var far := at.distance_to(cam.global_position) if cam != null else 0.0
	if outside():
		play("farboom", at, db - 2.0, false)
		return
	if far > 10.0:
		await get_tree().create_timer(far / SOUND_SPEED).timeout
	play("boom" if far < FAR_BLAST else "farboom", at, db, false)


# A heart lands on its plates.
func thud(at: Vector3) -> void:
	play("thud", at, 6.0)
	play("splash", at, -2.0)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		shake = maxf(shake, 0.7 - cam.global_position.distance_to(at) / SHAKE_RANGE)


func launch(at: Vector3) -> void:
	play("launch", at)
	_flash(at, 0.9, Color(1.0, 0.8, 0.4), 0.08)


# On the ground it digs up dirt. In the air, or from a wreck, it only flashes.
func boom(at: Vector3, ground: bool) -> void:
	_blast(at, 3.0)
	if ground:
		(get_node("../WarView") as WarView).crater(at)
	_flash(at, Rules.ROCKET_RADIUS if ground else 2.5, Color(1.0, 0.6, 0.2, 0.7), 0.22)
	_flare(at + Vector3(0.0, 2.0, 0.0), 3.0)
	_burst(at, Color(0.35, 0.3, 0.25) if ground else hot(Color(1.0, 0.7, 0.3), 2.0), 26, 11.0)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		shake = maxf(shake, 1.0 - cam.global_position.distance_to(at) / SHAKE_RANGE)


# An interceptor meets its rocket: a fireball, and a puff of dark smoke that the table can see.
func airburst(at: Vector3) -> void:
	_count("airburst")
	boom(at, false)
	_flash(at, 6.0, Color(1.0, 0.35, 0.08, 0.7), 0.45)
	_burst(at, Color(0.16, 0.15, 0.14), 18, 7.0)


# A pond on the boil: steam climbs from the water to the clouds, and oil burns at its edge.
func steam(pond: Vector3, fire: Vector3) -> void:
	play("splash", pond, -14.0)
	_flash(fire + Vector3(0.0, 0.5, 0.0), 0.9, Color(1.0, 0.5, 0.12, 0.8), 0.9)
	if get_child_count() > MOST:
		return
	var puffs := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 2.6
	ball.height = 5.2
	ball.radial_segments = 20
	ball.rings = 10
	ball.material = _glow(Color(0.86, 0.9, 0.94, 0.16))
	(ball.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	puffs.mesh = ball
	puffs.amount = 12
	puffs.one_shot = true
	puffs.explosiveness = 0.1
	puffs.lifetime = 4.5
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = 7.0
	puffs.direction = Vector3.UP
	puffs.spread = 6.0
	puffs.gravity = Vector3.ZERO
	puffs.initial_velocity_min = 7.0
	puffs.initial_velocity_max = 10.0
	puffs.scale_amount_min = 0.7
	puffs.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	puffs.color_ramp = fade
	puffs.finished.connect(puffs.queue_free)
	puffs.position = Vector3(pond.x, 1.0, pond.z)
	add_child(puffs)


func wreck(at: Vector3, turn: Quaternion, big: bool, slot: int) -> void:
	boom(at, false)
	(get_node("../WarView") as WarView).wreck(at, turn, big, slot)


# The case round a heart gives way: panes fall, and the liquid with them.
func shatter(at: Vector3) -> void:
	play("shatter", at, 5.0)
	play("splash", at, 5.0)
	for high: float in [6.0, 15.0, 25.0]:
		_burst(at + Vector3(0.0, high, 0.0), Color(0.75, 0.95, 0.9), 26, 13.0)


# A trigger pulled on an empty gun.
func dry(at: Vector3) -> void:
	play("dry", at, -6.0)


# The jet of a soldier or worker blows up, and its parts stay on the field.
func death(at: Vector3, turn: Quaternion, slot: int, worker: bool, hatted: bool) -> void:
	play("death", at)
	_blast(at, -7.0, false)
	var middle := at + Vector3(0.0, 0.7, 0.0)
	_flash(middle, 1.5, Color(1.0, 0.6, 0.2, 0.8), 0.2)
	_burst(middle, hot(Color(1.0, 0.7, 0.3), 2.0), 20, 8.0)
	_burst(middle, Color(0.12, 0.11, 0.1), 12, 4.0)
	(get_node("../WarView") as WarView).fallen(at, turn, slot, worker, hatted)


func _watch_heads(me: Commander) -> void:
	for head: FocusHead in Simulated.find_all(FocusHead):
		if _started("ping%d" % head.slot, head.ping_left):
			_flat("ping")
			_burst(WarView.on_ground(head.ping_at), Color.WHITE, 8, 3.0)
		if _started("emote%d" % head.slot, head.emote_left):
			_tell(head.emote, me != null and me.slot == head.slot)
		if _started("speak%d" % head.slot, head.speak_left):
			# The other player is heard across the table, but never understood.
			_flat("order", -15.0 if me != null and me.slot == head.slot else -27.0)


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


func play(what: String, at: Vector3, db := 0.0, counts := true, reach := 0.0) -> void:
	if counts:
		_count(what)
	if get_child_count() > MOST or _volume() <= 0.0:
		return
	var player := AudioStreamPlayer3D.new()
	var out := outside()
	var sound: AudioStream = SOUNDS[what].pick_random() if SOUNDS[what] is Array else SOUNDS[what]
	player.stream = behind_glass(sound) if out else sound
	# From the seat over the table every fight is far off, so sound carries farther the higher the camera is.
	var cam := get_viewport().get_camera_3d()
	# With a reach of its own a sound stays in its place, and is only faint from the seat.
	player.unit_size = reach if reach > 0.0 else 14.0 + (maxf(0.0, cam.global_position.y) if cam != null else 0.0)
	player.volume_db = db + linear_to_db(_volume())
	# Any louder and it breaks up.
	player.max_db = 0.0
	if reach > 0.0:
		# Right beside it, it is as loud as sound gets without breaking up.
		player.max_db = minf(-3.5, player.volume_db)
	if out != _outside:
		_cross_glass()
	if out:
		player.volume_db += GLASS_DB
		player.max_db += GLASS_DB
	player.pitch_scale = randf_range(0.93, 1.07)
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = at
	player.play()


# The sound of a machine that runs, for as long as this is called each frame. It belongs to the machine, and goes with it.
func run(machine: Node3D, what: String, at: Vector3, db: float) -> void:
	var player := machine.get_node_or_null("Running") as AudioStreamPlayer3D
	if player == null:
		player = AudioStreamPlayer3D.new()
		player.name = "Running"
		player.unit_size = REACH
		player.position = at
		machine.add_child(player)
	var out := outside()
	if player.stream == null or bool(player.get_meta("outside")) != out:
		player.set_meta("outside", out)
		player.stream = endless(behind_glass(SOUNDS[what]) if out else SOUNDS[what])
	var loud := db_to_linear(db + (GLASS_DB if out else 0.0)) * _volume()
	if loud < 0.001:
		player.stop()
		return
	player.volume_db = linear_to_db(loud)
	if not player.playing:
		# Two of them side by side are not in step.
		player.play(randf() * player.stream.get_length())


static func endless(sound: AudioStreamWAV) -> AudioStreamWAV:
	var out := sound.duplicate() as AudioStreamWAV
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.loop_end = int(out.get_length() * out.mix_rate)
	return out


# A sound with no place: your own hits, pings and gestures.
func _flat(what: String, db := -4.0) -> void:
	_count(what)
	if get_child_count() > MOST or _volume() <= 0.0:
		return
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[what].pick_random() if SOUNDS[what] is Array else SOUNDS[what]
	player.volume_db = linear_to_db(_volume()) + db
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


# Lights up the ground, walls and units round it for a moment. The longest lit one gives way to the next.
func _flare(at: Vector3, times: float) -> void:
	_count("flare")
	var light: OmniLight3D = _flares.pop_front() if _flares.size() >= FLARES else OmniLight3D.new()
	_flares.append(light)
	if light.get_parent() == null:
		light.light_color = Color(1.0, 0.72, 0.36)
		light.light_specular = 0.3
		light.light_cull_mask = 1 | MirrorView.HIDDEN
		add_child(light)
	else:
		(light.get_meta("fade") as Tween).kill()
	light.global_position = at
	light.omni_range = FLARE_REACH * times
	light.light_energy = FLARE * times * (1.0 if bool(get_node("/root/Prefs").get("flashes")) else 0.3)
	light.visible = true
	var fade := light.create_tween()
	light.set_meta("fade", fade)
	fade.tween_property(light, "light_energy", 0.0, FLARE_SEC * times).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fade.tween_callback(light.hide)


func _flash(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	if get_child_count() > MOST:
		return
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	ball.mesh = sphere
	var mat := _glow(hot(color, 2.5))
	ball.material_override = mat
	add_child(ball)
	ball.global_position = at
	ball.scale = Vector3.ONE * 0.3
	var tween := ball.create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE, seconds)
	if color.a < 1.0:
		tween.parallel().tween_property(mat, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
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
	bits.amount = count if bool(get_node("/root/Prefs").call("now", "effects")) else maxi(3, count / 2)
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.lifetime = 0.7
	bits.direction = Vector3.UP
	bits.spread = 70.0
	bits.initial_velocity_min = speed * 0.5
	bits.initial_velocity_max = speed
	bits.finished.connect(bits.queue_free)
	# Before it joins the tree: the first bits fly at that moment.
	bits.position = at
	add_child(bits)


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
