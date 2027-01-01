class_name WarView
extends Node3D

# The ground under the glass: hills, grass, scrub and trees. A match starts on clean ground, and the war marks it.
# A rocket leaves a crater, burns the grass round it, splits the trees it fells and brings down houses. Vehicles burn out where they
# were hit, the fallen get a cross, and boots wear the grass away. Smoke, embers and haze come with the damage.
# Only a show. Nothing here stops a walker, a shot or sight, so what it leaves in the open is low or thin.
# The hills are the match's own: Rules.hill() has them, and this draws them.

const GROUND := preload("res://battlefield/ground.gdshader")
const COLORS := {
	"char": Color(0.09, 0.08, 0.08),
	"earth": Color(0.23, 0.175, 0.13),
	"rust": Color(0.34, 0.2, 0.13),
	"stone": Color(0.33, 0.31, 0.29),
	"ember": Color(0.2, 0.09, 0.05),
	"bush": Color(0.2, 0.27, 0.12),
	"grass": Color.WHITE,
	# Each tree has its own green.
	"tree": Color.WHITE,
	"bark": Color(0.26, 0.18, 0.12),
}
# What bends in the wind: how high and wide it is, and how far its top swings, in meters. See sway.gdshader.
const LEAVES := {"grass": [Vector2(0.5, 0.3), 0.3], "bush": [Vector2(0.7, 0.8), 0.14], "tree": [Vector2(8.3, 2.7), 0.45]}
# A wind this strong bends them all the way, in meters a second.
const GALE := 4.0
# Pairs of bushes, one for each side of the river.
const BUSHES := 90
# The most fires, wrecks and pillars of smoke at once. The oldest makes room.
const FIRES := 24
const WRECKS := 16
const SMOKES := 10
# How long something burns, in seconds.
const BURN_SHELL := 14.0
const BURN_WRECK := 75.0
# Tufts of grass on the whole table, drawn in squares this wide and only near the camera: from the table they are too small to see.
const TUFTS := 64000
const PATCH := 36.0
const TUFT_SIGHT: Array[float] = [45.0, 85.0, 140.0]
# The ground map: one point every GRAIN meters. Red is how green the ground is, green is how burned.
const GRAIN := 2.0
# The most craters and stumps kept. After that the oldest one goes.
const SCARS := 256
# The haze on foot. Thin enough that a soldier at full gun range still stands out.
const HAZE := 0.0022
const CLEAR_HAZE := 0.0009
# This much damage is a battlefield at its worst. A crater counts 1.
const RUINED := 45.0
# How often boots and wheels wear the grass, in seconds, and how much.
const TREAD_SEC := 0.5
const TREAD := 0.05

# The heights at the corners of the hills' net, their picture for the shaders, and the one for the small map.
static var hills := PackedFloat32Array()
static var hill_map := ImageTexture.create_from_image(Image.create(Rules.HILL_COLS + 1, Rules.HILL_ROWS + 1, false, Image.FORMAT_RF))
static var relief := ImageTexture.create_from_image(Image.create(Rules.HILL_COLS + 1, Rules.HILL_ROWS + 1, false, Image.FORMAT_RGBA8))

# How much the war has marked the table, 0 to 1.
var worn := 0.0
var _seed := -1
var _ground := MeshInstance3D.new()
var _damage := 0.0
var _tread := 0.0
var _leaves: Array[ShaderMaterial] = []
var _fires: Array[Node3D] = []
var _wrecks: Array[Node3D] = []
var debris := Debris.new()
var _houses := {}
var _smokes: Array[CPUParticles3D] = []
# The ground map, and its picture for the ground's shader.
var _map := Image.create(int(Rules.TABLE_HX * 2.0 / GRAIN), int(Rules.TABLE_HZ * 2.0 / GRAIN), false, Image.FORMAT_RGB8)
var _picture: ImageTexture
var _mud := ShaderMaterial.new()
# The tufts of each square of grass, by square: where each one stands.
var _grass := {}
# Craters and stumps, each as the MultiMeshes of its parts. How many of each were made.
var _scars := {}
var made := {"crater": 0, "stump": 0, "rubble": 0}
# Where trees stand. A blast is told after its trees are gone.
var _trees := {}
var _last := 0.0
# The MultiMeshes of the trees, and where the drawn ones stand.
var _wood: Array[MultiMesh] = []
var _standing: Array[Vector3] = []
# The trenches cut into the ground, and the scrub, as its MultiMeshes with their places.
# Each trench is its middle and which way it runs, as x and z.
var _dug := PackedVector4Array()
# The paint of dug trenches, by part.
var _walls: Dictionary[String, ShaderMaterial] = {}
var _fine: Dictionary[String, Mesh] = {}
var _litter: Array[Array] = []
var _embers := CPUParticles3D.new()
var _age := 0.0
@onready var _air := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	_mud.shader = GROUND
	_mud.set_shader_parameter("ponds", PackedVector3Array(Air.pond_spots()))
	_mud.set_shader_parameter("bends", Rules.RIVER_BENDS)
	_mud.set_shader_parameter("river", Rules.RIVER_HX)
	_mud.set_shader_parameter("hill_map", hill_map)
	_mud.set_shader_parameter("fine", BoardView.bumps("turf"))
	_mud.set_shader_parameter("slopes", BoardView.grain("turf"))
	_tell_fires()
	_picture = ImageTexture.create_from_image(_map)
	_mud.set_shader_parameter("ground_map", _picture)
	for kind: String in made:
		_scars[kind] = _lay(kind, [], SCARS)
	_wood = _lay("tree", [], Rules.TREES * 2)
	for pad: String in ["../BaseSlot0", "../BaseSlot1"]:
		for mesh: MeshInstance3D in get_node(pad).find_children("*", "MeshInstance3D", true, false):
			mesh.layers = MirrorView.HIDDEN
			# Only the claws and the masts stand up from it.
			if mesh.get_aabb().end.y < 1.0:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The hills cover the table's flat top.
	(get_node("../Table") as Node3D).visible = false
	_ground.name = "Ground"
	_ground.layers = MirrorView.HIDDEN
	_ground.material_override = _mud
	# Its slopes shade themselves. Shadows of the ground on the ground come out as stripes under so low a lamp.
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	add_child(debris)
	_float_embers()


# Bushes, in new places every match. Half is drawn, and the other half is that half turned round.
func _scatter() -> void:
	for lot in _litter:
		(lot[2] as Node).queue_free()
	_litter.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = _seed
	var spots: Array[Transform3D] = []
	while spots.size() < BUSHES * 2:
		var at := Vector3(dice.randf_range(12.0, Rules.TABLE_HX - 12.0), 0.0, dice.randf_range(-Rules.TABLE_HZ + 10.0, Rules.TABLE_HZ - 10.0))
		if not open(at) or absf(Rules.bank(at)) < 11.0:
			continue
		# None on metal, on either half.
		if Simulated.find_all(Deposit).any(func(metal: Deposit) -> bool: return minf(Vector2(metal.position.x - at.x, metal.position.z - at.z).length(), Vector2(metal.position.x + at.x, metal.position.z + at.z).length()) < 3.0):
			continue
		var turned := Basis(Vector3.UP, dice.randf_range(0.0, TAU)).scaled(Vector3.ONE * dice.randf_range(0.7, 1.3))
		at = on_ground(at)
		spots.append(Transform3D(turned, at))
		spots.append(Transform3D(Basis(Vector3.UP, PI) * turned, Vector3(-at.x, at.y, -at.z)))
	var from := get_child_count()
	for many in _lay("bush", spots):
		_litter.append([many, spots, get_child(from + _litter.size())])


# The net of the hills: the heights at its corners, their picture for the shaders, and the ground drawn over them.
func _shape() -> void:
	var cols := Rules.HILL_COLS + 1
	var rows := Rules.HILL_ROWS + 1
	var tall := Image.create(cols, rows, false, Image.FORMAT_RF)
	var tones := Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	hills.resize(cols * rows)
	for row in rows:
		for col in cols:
			var high := Rules.hill(col * Rules.HILL_CELL - Rules.TABLE_HX, row * Rules.HILL_CELL - Rules.TABLE_HZ, _seed)
			hills[row * cols + col] = high
			tall.set_pixel(col, row, Color(high, 0.0, 0.0))
			tones.set_pixel(col, row, Color(0.75, 0.7, 0.5, 0.34 * high / Rules.HILL_TOP))
	hill_map.update(tall)
	relief.update(tones)
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	for row in Rules.HILL_ROWS:
		for col in Rules.HILL_COLS:
			var a := _corner(col, row)
			var b := _corner(col + 1, row)
			var c := _corner(col, row + 1)
			var d := _corner(col + 1, row + 1)
			for tri: Array in [[a, b, d], [a, d, c]]:
				for at: Vector3 in tri:
					points.append(at)
					# The slope between the neighbors, so that light runs smoothly over the hills.
					var east := ground(at + Vector3(Rules.HILL_CELL, 0.0, 0.0)) - ground(at - Vector3(Rules.HILL_CELL, 0.0, 0.0))
					var south := ground(at + Vector3(0.0, 0.0, Rules.HILL_CELL)) - ground(at - Vector3(0.0, 0.0, Rules.HILL_CELL))
					ups.append(Vector3(-east, 2.0 * Rules.HILL_CELL, -south).normalized())
	# The cut sides of the ground, seen through the glass.
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var long := Rules.HILL_COLS if side.x == 0.0 else Rules.HILL_ROWS
		for i in long:
			var ends: Array[Vector3] = []
			for k: int in [i, i + 1]:
				ends.append(_corner(k, 0 if side.z < 0.0 else Rules.HILL_ROWS) if side.x == 0.0 else _corner(0 if side.x < 0.0 else Rules.HILL_COLS, k))
			var low: Array[Vector3] = [Vector3(ends[0].x, -1.0, ends[0].z), Vector3(ends[1].x, -1.0, ends[1].z)]
			var faces: Array[Vector3] = [ends[0], ends[1], low[1], ends[0], low[1], low[0]]
			if (faces[2] - faces[0]).cross(faces[1] - faces[0]).dot(side) < 0.0:
				faces = [ends[0], low[1], ends[1], ends[0], low[0], low[1]]
			for at in faces:
				points.append(at)
				ups.append(side)
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = ups
	var made_of := ArrayMesh.new()
	made_of.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_ground.mesh = made_of


func _corner(col: int, row: int) -> Vector3:
	return Vector3(col * Rules.HILL_CELL - Rules.TABLE_HX, hills[row * (Rules.HILL_COLS + 1) + col], row * Rules.HILL_CELL - Rules.TABLE_HZ)


# Rules.ground() from the drawn net, which is much quicker to ask.
static func ground(at: Vector3) -> float:
	if hills.is_empty():
		return 0.0
	var x := clampf((at.x + Rules.TABLE_HX) / Rules.HILL_CELL, 0.0, Rules.HILL_COLS - 0.001)
	var z := clampf((at.z + Rules.TABLE_HZ) / Rules.HILL_CELL, 0.0, Rules.HILL_ROWS - 0.001)
	var i := int(z) * (Rules.HILL_COLS + 1) + int(x)
	var far := hills[i + Rules.HILL_COLS + 2]
	var dx := fmod(x, 1.0)
	var dz := fmod(z, 1.0)
	if dx > dz:
		return hills[i] + (hills[i + 1] - hills[i]) * dx + (far - hills[i + 1]) * dz
	var side := hills[i + Rules.HILL_COLS + 1]
	return hills[i] + (side - hills[i]) * dz + (far - side) * dx


# Where a look from there in that direction meets the ground.
static func land(from: Vector3, dir: Vector3) -> Vector3:
	# Level or upward looks never meet the table: aim far ahead instead.
	if dir.y > -0.02:
		return Vector3(from.x + dir.x * 100.0, 0.0, from.z + dir.z * 100.0)
	# From the height of the hilltops down to the table, until the ray is under the ground.
	var near := maxf(0.0, (Rules.HILL_TOP - from.y) / dir.y)
	var last := -from.y / dir.y
	var steps := clampi(ceili((last - near) / 2.0), 1, 200)
	for i in steps:
		var next := near + (last - near) / (steps - i)
		var spot := from + dir * next
		if spot.y < ground(spot):
			for turn in 6:
				var half := (near + next) * 0.5
				spot = from + dir * half
				if spot.y < ground(spot):
					next = half
				else:
					near = half
			return from + dir * next
		near = next
	return from + dir * last


static func on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, ground(at), at.z)


# How the ground tips here, for something this long and wide that lies on it and faces this way.
# With the rules, ramps and bridges count too.
static func tip(at: Vector3, turn: Basis, half: Vector2, rules: Rules = null) -> Basis:
	var ahead := turn * Vector3(0.0, 0.0, half.y)
	var aside := turn * Vector3(half.x, 0.0, 0.0)
	var along := on_ground(at + ahead) - on_ground(at - ahead)
	var across := on_ground(at + aside) - on_ground(at - aside)
	if rules != null:
		along.y += rules.climb(at + ahead) - rules.climb(at - ahead)
		across.y += rules.climb(at + aside) - rules.climb(at - aside)
	return Basis(across.normalized(), along.cross(across).normalized(), along.normalized()).orthonormalized()


# Clear of the base pad, the ponds and the oil.
static func open(at: Vector3) -> bool:
	if absf(Rules.bank(at)) < Rules.RIVER_HX + 1.6:
		return false
	if absf(absf(at.x) - Rules.BASE_X) < Rules.PAD.x + 8.0 and absf(at.z) < Rules.PAD.z + 8.0:
		return false
	for pond in Air.pond_spots():
		if Vector2(absf(at.x) - pond.x, at.z - pond.z).length() < pond.y + 7.0:
			return false
	return true


# With room, the places are filled in later.
func _lay(model: String, spots: Array[Transform3D], room := 0) -> Array[MultiMesh]:
	var parts: Array[MultiMesh] = []
	var scene := (load("res://assets/sculta/%s.glb" % model) as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = part.name == "tree"
		many.mesh = part.mesh
		many.instance_count = maxi(spots.size(), room)
		if room > 0:
			many.visible_instance_count = 0
		for i in spots.size():
			many.set_instance_transform(i, spots[i])
		var show := MultiMeshInstance3D.new()
		show.multimesh = many
		# Tests read these. A run without a screen keeps nothing in the MultiMesh.
		show.set_meta("spots", spots)
		if model == "crater":
			many.mesh = finer(part.mesh, 1.0)
			show.material_override = lying(COLORS[String(part.name)])
		else:
			show.material_override = _color(String(part.name))
		add_child(show)
		parts.append(many)
	scene.free()
	return parts


# The same mesh with no edge longer than this, so it can follow the hills.
static func finer(from: Mesh, most: float) -> ArrayMesh:
	var todo := from.get_faces()
	var done := PackedVector3Array()
	while not todo.is_empty():
		var a := todo[-3]
		var b := todo[-2]
		var c := todo[-1]
		todo.resize(todo.size() - 3)
		# The longest edge is halved. The triangle on its other side halves it too, so no gap opens.
		if b.distance_to(c) >= a.distance_to(b) and b.distance_to(c) >= c.distance_to(a):
			var turn := a
			a = b
			b = c
			c = turn
		elif c.distance_to(a) > a.distance_to(b):
			var turn := c
			c = b
			b = a
			a = turn
		if a.distance_to(b) <= most:
			done.append_array([a, b, c])
		else:
			var middle := (a + b) * 0.5
			todo.append_array([a, middle, c, middle, b, c])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for at in done:
		tool.add_vertex(at)
	tool.generate_normals()
	return tool.commit()


# Paint for something flat that lies on the hills.
static func lying(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/lying.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("hill_map", hill_map)
	return mat


# Colors the ground map and plants the grass. The same on every machine.
func _grow() -> void:
	var wide := FastNoiseLite.new()
	wide.seed = 1916 + _seed
	wide.frequency = 0.017
	for x in _map.get_width():
		for y in _map.get_height():
			var at := Vector3((x + 0.5) * GRAIN - Rules.TABLE_HX, 0.0, (y + 0.5) * GRAIN - Rules.TABLE_HZ)
			# Turned halves again, and bare mud along the oil.
			var side := 1.0 if at.x >= 0.0 else -1.0
			var green := smoothstep(-0.5, -0.1, wide.get_noise_2d(at.x * side, at.z * side)) * smoothstep(5.0, 13.0, absf(Rules.bank(at)))
			_map.set_pixel(x, y, Color(green, 0.0, 0.0))
	var dice := RandomNumberGenerator.new()
	dice.seed = 1917
	var squares := {}
	for i in TUFTS:
		var at := Vector3(dice.randf_range(-Rules.TABLE_HX + 1.0, Rules.TABLE_HX - 1.0), 0.0, dice.randf_range(-Rules.TABLE_HZ + 1.0, Rules.TABLE_HZ - 1.0))
		var ground := _map.get_pixelv(_point(at))
		if ground.r * (1.0 - ground.g) < dice.randf_range(0.25, 0.9) or not open(at):
			continue
		var square := Vector2i((Vector2(at.x, at.z) / PATCH).floor())
		if not squares.has(square):
			squares[square] = []
		(squares[square] as Array).append(on_ground(at))
	var scene := (load("res://assets/sculta/grass.glb") as PackedScene).instantiate()
	var tuft := ((scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D).mesh
	scene.free()
	var mat := _color("grass")
	for square: Vector2i in squares:
		var spots: Array = squares[square]
		var middle := Vector3((square.x + 0.5) * PATCH, 0.0, (square.y + 0.5) * PATCH)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = tuft
		many.instance_count = spots.size()
		for i in spots.size():
			var size := dice.randf_range(0.7, 1.5)
			var turned := Basis(Vector3.UP, dice.randf_range(0.0, TAU)).scaled(Vector3(size * 1.3, size * 0.75, size * 1.3))
			many.set_instance_transform(i, Transform3D(turned, spots[i] - middle))
			many.set_instance_color(i, Color(0.17, 0.25, 0.09).lerp(Color(0.38, 0.38, 0.17), dice.randf()))
		var show := MultiMeshInstance3D.new()
		show.multimesh = many
		show.material_override = mat
		show.position = middle
		show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(show)
		_grass[square] = {"show": show, "spots": spots}


func _point(at: Vector3) -> Vector2i:
	return Vector2i(clampi(int((at.x + Rules.TABLE_HX) / GRAIN), 0, _map.get_width() - 1), clampi(int((at.z + Rules.TABLE_HZ) / GRAIN), 0, _map.get_height() - 1))


# Burns the ground map black at the middle and less toward the edge.
func _scorch(at: Vector3, radius: float) -> void:
	var from := _point(at - Vector3(radius, 0.0, radius))
	var to := _point(at + Vector3(radius, 0.0, radius))
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var off := Vector2((x + 0.5) * GRAIN - Rules.TABLE_HX - at.x, (y + 0.5) * GRAIN - Rules.TABLE_HZ - at.z).length()
			var was := _map.get_pixel(x, y)
			_map.set_pixel(x, y, Color(was.r, maxf(was.g, 1.0 - smoothstep(radius * 0.35, radius, off)), was.b))


# A rocket came down here. The hole is only for show, like the rest.
# ponytail: each machine draws the blasts it saw, so a player who joins late starts with whole ground. Sync the list if that matters.
func crater(at: Vector3) -> void:
	_damage += 1.0
	for spot: Vector3 in _houses.keys():
		if spot.distance_to(at) <= Rules.ROCKET_RADIUS + 4.0:
			_houses.erase(spot)
			_scar("rubble", Transform3D(Basis(Vector3.UP, PI if spot.x < 0.0 else 0.0), spot))
			_burn(spot + Vector3(1.5, 0.3, 0.5), 2.2, BURN_WRECK, true)
			_damage += 5.0
	for spot: Vector3 in _trees.keys():
		if spot.distance_to(at) <= Rules.ROCKET_RADIUS + 2.0:
			_trees.erase(spot)
			_scar("stump", Transform3D(Basis(Vector3.UP, spot.x + spot.z), spot))
	for pit in _dug:
		var off := _inside(pit, at)
		if off.x < Rules.TRENCH_HALF.x + 3.5 and off.z < Rules.TRENCH_HALF.z + 3.5:
			return
	# Nothing to dig in the oil, a pond, or on top of a heart.
	if at.y > ground(at) + 1.0 or absf(Rules.bank(at)) < Rules.RIVER_HX + 1.0:
		return
	_scorch(at, Rules.ROCKET_RADIUS * 1.7)
	_picture.update(_map)
	var reach := Rules.ROCKET_RADIUS
	for square: Vector2i in _grass:
		var spots: Array = _grass[square]["spots"]
		var show: MultiMeshInstance3D = _grass[square]["show"]
		if Vector2(show.position.x - at.x, show.position.z - at.z).length() > PATCH + reach:
			continue
		for i in spots.size():
			if (spots[i] as Vector3).distance_to(on_ground(at)) < reach:
				show.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
	for pond in Air.pond_spots():
		if Vector2(absf(at.x) - pond.x, at.z - pond.z).length() < pond.y:
			return
	var side := Vector2(absf(absf(at.x) - Rules.BASE_X), absf(at.z))
	# On the pad it lies on the pad. The plinth under the heart is too high to show it.
	if side.x < Rules.HEART_HALF.x + 1.0 and side.y < Rules.HEART_HALF.z + 1.0:
		return
	var turn := at.x * 3.1 + at.z * 1.7
	var size := 2.7 + 0.8 * fposmod(turn, 1.0)
	# Each a hair higher than the last, so holes that overlap do not flicker.
	var high := 0.004 * (int(made["crater"]) % 16) + (0.12 if side.x < Rules.PAD.x and side.y < Rules.PAD.z else 0.0)
	_burn(on_ground(at), 1.1, BURN_SHELL, true)
	_scar("crater", Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size * (0.85 + 0.3 * fposmod(turn * 7.0, 1.0)), size, size)), Vector3(at.x, high, at.z)))


# A vehicle burns out where it was hit.
func wreck(at: Vector3, turn: Quaternion, big: bool, slot: int) -> void:
	_damage += 3.0
	var hulk := (load("res://assets/sculta/%s.glb" % ("mlrs" if big else "humvee")) as PackedScene).instantiate() as Node3D
	for mesh: MeshInstance3D in hulk.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _color("rust")
		# The rest of it flies off.
		mesh.visible = mesh.name in ["humvee", "mlrs"]
	debris.burst(Debris.MLRS if big else Debris.HUMVEE, at, turn, BoardView.team(slot).darkened(0.1), 21.0 if big else 14.0, "mlrs" if big else "humvee")
	# It settles on its belly, nose down.
	var lies := tip(at, Basis(turn), Vector2(0.6, 1.2)) * Basis.from_euler(Vector3(-0.05, 0.0, 0.07))
	hulk.transform = Transform3D(lies, on_ground(at) + Vector3(0.0, -0.3, 0.0))
	add_child(hulk)
	_wrecks.append(hulk)
	if _wrecks.size() > WRECKS:
		(_wrecks.pop_front() as Node).queue_free()
	_scorch(at, 5.0)
	_picture.update(_map)
	_burn(on_ground(at) + Vector3(0.0, 0.7, 0.0), 1.3, BURN_WRECK, true)


# A soldier or worker blew up here.
func fallen(at: Vector3, turn: Quaternion, slot: int, worker: bool, hatted: bool) -> void:
	_damage += 0.5
	debris.burst(Debris.WORKER if worker else (Debris.SOLDIER if hatted else Debris.BAREHEAD), at, turn, BoardView.team(slot).darkened(0.25 if worker else 0.0), 8.0)
	if open(at):
		_scorch(at, 1.6)
		_picture.update(_map)


func _scar(kind: String, spot: Transform3D) -> void:
	for many: MultiMesh in _scars[kind]:
		many.set_instance_transform(int(made[kind]) % SCARS, spot)
		many.visible_instance_count = mini(int(made[kind]) + 1, SCARS)
	made[kind] = int(made[kind]) + 1


# Draws the trees that stand now.
func _plant() -> void:
	var now: Array[Vector3] = []
	for building: Building in Simulated.find_all(Building):
		_houses[building.position] = true
	for tree: BoardTree in Simulated.find_all(BoardTree):
		now.append(tree.position)
		_trees[tree.position] = true
	if now == _standing:
		return
	_standing = now
	for many in _wood:
		many.visible_instance_count = mini(now.size(), many.instance_count)
		for i in many.visible_instance_count:
			# Each one its own size, turn and green.
			var odd := fposmod(now[i].x * 0.37 + now[i].z * 0.61, 1.0)
			many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, odd * TAU).scaled(Vector3(1.0, 0.9 + 0.3 * odd, 1.0)), now[i]))
			if many.use_colors:
				many.set_instance_color(i, Color(0.13, 0.31, 0.19).lerp(Color(0.25, 0.4, 0.17), odd).srgb_to_linear())


# A new match on this machine starts on whole ground, with hills of its own.
func _heal() -> void:
	_trees.clear()
	_houses.clear()
	_damage = 0.0
	for thing in _fires + _wrecks:
		thing.queue_free()
	for smoke in _smokes:
		smoke.queue_free()
	_fires.clear()
	_wrecks.clear()
	_smokes.clear()
	_tell_fires()
	_standing.clear()
	for kind: String in made:
		made[kind] = 0
		for many: MultiMesh in _scars[kind]:
			many.visible_instance_count = 0
	for square: Vector2i in _grass:
		(_grass[square]["show"] as Node).queue_free()
	_grass.clear()
	_dug.clear()
	_shape()
	debris.lay_again()
	_scatter()
	_grow()
	_picture.update(_map)


# How far a spot is from the middle of a trench, along it and across it.
func _inside(pit: Vector4, at: Vector3) -> Vector3:
	return Rules.into(at - Vector3(pit.x, 0.0, pit.y), Vector2(pit.z, pit.w)).abs()


# Cuts a finished trench into the ground, and clears what grew and lay there.
func _dig() -> void:
	var pits := PackedVector4Array()
	for trench: Trench in Simulated.find_all(Trench):
		if trench.built():
			pits.append(Vector4(trench.position.x, trench.position.z, trench.facing.x, trench.facing.y))
			if not trench.has_meta("painted"):
				trench.set_meta("painted", true)
				_paint_walls(trench)
	if pits == _dug:
		return
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, -0.5, 0.0))
	for pit in pits:
		if _dug.has(pit):
			continue
		for square: Vector2i in _grass:
			var spots: Array = _grass[square]["spots"]
			var show: MultiMeshInstance3D = _grass[square]["show"]
			if Vector2(show.position.x, show.position.z).distance_to(Vector2(pit.x, pit.y)) > PATCH + 6.0:
				continue
			for i in spots.size():
				var off := _inside(pit, spots[i])
				if off.x < 6.0 and off.z < 2.4:
					show.multimesh.set_instance_transform(i, gone)
		for lot in _litter:
			for i in (lot[1] as Array).size():
				var off := _inside(pit, (lot[1][i] as Transform3D).origin)
				if off.x < 7.5 and off.z < 3.9:
					(lot[0] as MultiMesh).set_instance_transform(i, gone)
		# Trodden earth around it.
		for x in range(-9, 10):
			for z in range(-9, 10):
				var at := Vector3(pit.x + x, 0.0, pit.y + z)
				var off := _inside(pit, at)
				if off.x <= 7.5 and off.z <= 4.0:
					_map.set_pixelv(_point(at), Color(0.0, _map.get_pixelv(_point(at)).g, 1.0))
	_picture.update(_map)
	_dug = pits
	_tell_pits(_mud)
	for part in _walls:
		_tell_pits(_walls[part])


func _tell_pits(mat: ShaderMaterial) -> void:
	var pits := _dug.duplicate()
	pits.resize(Rules.TRENCH_MOST)
	mat.set_shader_parameter("pits", pits)
	mat.set_shader_parameter("pit_count", mini(_dug.size(), Rules.TRENCH_MOST))


static func wall_paint() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://battlefield/trench.gdshader")
	mat.set_shader_parameter("hill_map", hill_map)
	return mat


func _paint_walls(trench: Trench) -> void:
	for mesh: MeshInstance3D in trench.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		if not _walls.has(part):
			_walls[part] = wall_paint()
			_walls[part].set_shader_parameter("color", BoardView.PARTS.get(part, Color(0.44, 0.38, 0.27)))
			_tell_pits(_walls[part])
		mesh.material_override = _walls[part]
		if not _fine.has(part):
			_fine[part] = finer(mesh.mesh, 2.0)
		mesh.mesh = _fine[part]
		# The hills move it, and the box that decides if it is in view does not know.
		mesh.extra_cull_margin = Rules.HILL_TOP
		mesh.layers = MirrorView.HIDDEN


func _color(part: String) -> Material:
	if LEAVES.has(part):
		var leaf := ShaderMaterial.new()
		leaf.shader = preload("res://battlefield/sway.gdshader")
		leaf.set_shader_parameter("paint", COLORS[part])
		leaf.set_shader_parameter("size", LEAVES[part][0])
		leaf.set_shader_parameter("give", LEAVES[part][1])
		_leaves.append(leaf)
		return leaf
	var mat := BoardView.material("earth")
	mat.albedo_color = COLORS[part]
	mat.roughness = 1.0
	return mat


# Fire at this height above its own foot, for this many seconds.
func _burn(at: Vector3, tall: float, seconds: float, smoke: bool) -> void:
	var fire := (load("res://assets/sculta/flame.glb") as PackedScene).instantiate() as Node3D
	for mesh: MeshInstance3D in fire.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = Fx._glow(Fx.hot(Color(1.0, 0.8, 0.3) if mesh.name == "fire" else Color(0.95, 0.33, 0.08), 1.8))
		# Fire throws no shadow.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = at
	fire.set_meta("tall", tall)
	fire.set_meta("left", seconds)
	add_child(fire)
	_fires.append(fire)
	if _fires.size() > FIRES:
		(_fires.pop_front() as Node).queue_free()
	_tell_fires()
	if smoke:
		_smoke(at, seconds)


# Where it burns, for the glow on the ground.
func _tell_fires() -> void:
	var hot := PackedVector2Array()
	for fire in _fires:
		hot.append(Vector2(fire.position.x, fire.position.z))
	while hot.size() < FIRES:
		hot.append(Vector2(9999.0, 9999.0))
	_mud.set_shader_parameter("fires", hot)


static func smoke_paint() -> StandardMaterial3D:
	var mat := Fx._glow(Color(1.0, 1.0, 1.0, 0.5))
	mat.vertex_color_use_as_albedo = true
	return mat


func _smoke(at: Vector3, seconds: float) -> void:
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 16
	puff.rings = 8
	puff.material = smoke_paint()
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.direction = Vector3.UP
	smoke.spread = 9.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 3.0
	smoke.initial_velocity_max = 4.2
	smoke.scale_amount_min = 1.6
	smoke.scale_amount_max = 3.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.3, 0.14, 0.08, 1.0))
	fade.set_color(1, Color(0.3, 0.25, 0.22, 0.0))
	fade.add_point(0.2, Color(0.2, 0.165, 0.145, 0.95))
	smoke.color_ramp = fade
	smoke.position = at + Vector3(0.0, 1.5, 0.0)
	# It goes on a while after the flames.
	smoke.set_meta("left", seconds * 1.4)
	add_child(smoke)
	_smokes.append(smoke)
	if _smokes.size() > SMOKES:
		(_smokes.pop_front() as Node).queue_free()


# The wind that bends smoke and drives embers.
func _lean(air: Air, at: Vector3) -> Vector3:
	var wind := air.wind(at)
	return Vector3(wind.x, 0.0, wind.y)


# Sparks and ash on the wind round whoever stands on the ground.
func _float_embers() -> void:
	var spark := BoxMesh.new()
	spark.size = Vector3(0.035, 0.035, 0.035)
	var mat := Fx._glow(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	spark.material = mat
	_embers.mesh = spark
	_embers.amount = 90
	_embers.lifetime = 5.0
	_embers.preprocess = 5.0
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(14.0, 3.0, 14.0)
	_embers.direction = Vector3(1.0, 0.35, 0.4)
	_embers.spread = 25.0
	_embers.gravity = Vector3.ZERO
	_embers.initial_velocity_min = 0.6
	_embers.initial_velocity_max = 2.0
	var tones := Gradient.new()
	tones.set_color(0, Color(2.6, 1.4, 0.3))
	tones.set_color(1, Color(0.32, 0.29, 0.27))
	tones.add_point(0.55, Color(2.2, 0.8, 0.17))
	_embers.color_initial_ramp = tones
	add_child(_embers)


# What burned out goes. A pillar of smoke first drifts off.
func _burn_down(delta: float) -> void:
	for fire: Node3D in _fires.duplicate():
		fire.set_meta("left", float(fire.get_meta("left")) - delta)
		if float(fire.get_meta("left")) <= 0.0:
			_fires.erase(fire)
			fire.queue_free()
			_tell_fires()
	for smoke: CPUParticles3D in _smokes.duplicate():
		smoke.set_meta("left", float(smoke.get_meta("left")) - delta)
		smoke.emitting = float(smoke.get_meta("left")) > 0.0
		if float(smoke.get_meta("left")) < -smoke.lifetime:
			_smokes.erase(smoke)
			smoke.queue_free()


# Whoever moves wears the grass down to mud, so the ways the armies take show.
func _wear(delta: float) -> void:
	_tread -= delta
	if _tread > 0.0:
		return
	_tread = TREAD_SEC
	var trod := false
	for kind: Script in [Soldier, Worker, Humvee]:
		for unit: Node3D in Simulated.find_all(kind):
			var spot := _point(unit.position)
			if unit.has_meta("trod") and unit.get_meta("trod") != spot:
				var was := _map.get_pixelv(spot)
				_map.set_pixelv(spot, Color(maxf(0.0, was.r - TREAD * (4.0 if unit is Humvee else 1.0)), was.g, was.b))
				trod = true
			unit.set_meta("trod", spot)
	if trod:
		_picture.update(_map)


func _process(delta: float) -> void:
	_age += delta
	for rules: Rules in Simulated.find_all(Rules):
		if rules.setup_done and (rules.ground_seed != _seed or Match.time < _last - 1.0):
			_seed = rules.ground_seed
			_heal()
	_last = Match.time
	_burn_down(delta)
	_wear(delta)
	worn = minf(1.0, _damage / RUINED)
	_plant()
	# The haze belongs to the battlefield. From the table the air is clean.
	var eye := get_viewport().get_camera_3d().global_position
	_air.fog_enabled = eye.y < Rules.GLASS_H
	_air.fog_density = lerpf(CLEAR_HAZE, HAZE, worn)
	_air.fog_light_color = Color(0.3, 0.33, 0.36).lerp(Color(0.3, 0.21, 0.16), minf(1.0, worn * 2.0))
	var prefs := get_node("/root/Prefs")
	var all := bool(prefs.call("now", "effects"))
	_embers.visible = _air.fog_enabled and all and worn > 0.1
	for i in _smokes.size():
		_smokes[i].visible = all or i % 2 == 0
	var sight := TUFT_SIGHT[int(prefs.call("now", "grass"))]
	_embers.position = Vector3(eye.x, ground(eye) + 2.5, eye.z)
	for air: Air in Simulated.find_all(Air):
		_mud.set_shader_parameter("night", 1.0 - smoothstep(-SkyView.FULL * 0.5, SkyView.FULL * 0.5, air.lamp().y))
		_mud.set_shader_parameter("lamp", air.shine())
		_mud.set_shader_parameter("cloud_shade", 0.55 * smoothstep(0.0, SkyView.FULL * 0.5, air.lamp().y))
		for smoke in _smokes:
			smoke.gravity = _lean(air, smoke.position) * 0.22
		_embers.gravity = _lean(air, eye) * 0.3
		for leaf in _leaves:
			leaf.set_shader_parameter("wind", (air.wind(eye) / GALE).limit_length(1.0))
	for square: Vector2i in _grass:
		var show: MultiMeshInstance3D = _grass[square]["show"]
		show.visible = _air.fog_enabled and Vector2(show.position.x - eye.x, show.position.z - eye.z).length() < sight
	for i in _fires.size():
		var tall := float(_fires[i].get_meta("tall"))
		# The last seconds die down.
		tall *= clampf(float(_fires[i].get_meta("left")) / 5.0, 0.05, 1.0)
		var lick := 1.0 + 0.22 * sin(_age * 9.0 + i * 2.1) + 0.13 * sin(_age * 23.0 + i * 5.3)
		_fires[i].scale = Vector3(tall * 0.8, tall * lick, tall * 0.8)
		_fires[i].rotation.y = _age * 0.7 + i
	_dig()
