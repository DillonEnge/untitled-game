class_name WarView
extends Node3D

# The ground under the glass: trampled grass, scrub, wire, graves, burning wrecks, a shelled street along the edge, and smoke.
# It starts green. Every rocket that lands leaves a crater, burns the grass round it, and splits the trees it fells.
# Only a show. Nothing here stops a walker, a shot or sight, so what stands in the open is low or thin,
# and what is tall stands in the last few meters by the glass.

const GROUND := preload("res://battlefield/ground.gdshader")
const COLORS := {
	"char": Color(0.09, 0.08, 0.08),
	"earth": Color(0.23, 0.175, 0.13),
	"rust": Color(0.34, 0.2, 0.13),
	"stone": Color(0.33, 0.31, 0.29),
	"bone": Color(0.72, 0.68, 0.58),
	"ember": Color(0.9, 0.3, 0.08),
	"bush": Color(0.2, 0.27, 0.12),
	"grass": Color.WHITE,
	# Each tree has its own green.
	"tree": Color.WHITE,
	"bark": Color(0.26, 0.18, 0.12),
}
# Pairs of each on the table, one for each side of the river.
const PAIRS := {"bush": 90, "wire": 22, "grave": 24, "bones": 26}
const FIRES := 24
# Tufts of grass on the whole table, drawn in squares this wide and only near the camera: from the table they are too small to see.
const TUFTS := 26000
const PATCH := 36.0
const TUFT_SIGHT := 85.0
# The ground map: one point every GRAIN meters. Red is how green the ground is, green is how burned.
const GRAIN := 2.0
# The most craters and stumps kept. After that the oldest one goes.
const SCARS := 256
# The haze on foot. Thin enough that a soldier at full gun range still stands out.
const HAZE := 0.0022
# Fire and wrecks in the river make room for a bridge this near.
const BRIDGE_ROOM := 8.0

var _fires: Array[Node3D] = []
var _in_river: Array[Node3D] = []
var _smokes: Array[CPUParticles3D] = []
# The ground map, and its picture for the ground's shader.
var _map := Image.create(int(Rules.TABLE_HX * 2.0 / GRAIN), int(Rules.TABLE_HZ * 2.0 / GRAIN), false, Image.FORMAT_RGB8)
var _picture: ImageTexture
var _mud := ShaderMaterial.new()
# The tufts of each square of grass, by square: where each one stands.
var _grass := {}
# Craters and stumps, each as the MultiMeshes of its parts. How many of each were made.
var _scars := {}
var made := {"crater": 0, "stump": 0}
# Where trees stand. A blast is told after its trees are gone.
var _trees := {}
var _last := 0.0
# The MultiMeshes of the trees, and where the drawn ones stand.
var _wood: Array[MultiMesh] = []
var _standing: Array[Vector3] = []
# The trenches cut into the ground, and the scrub, wire and bones that lie about, as their MultiMeshes with their places.
# Each trench is its middle and which way it runs, as x and z.
var _dug := PackedVector4Array()
# The paint of dug trenches, by part.
var _walls: Dictionary[String, ShaderMaterial] = {}
var _litter: Array[Array] = []
var _embers := CPUParticles3D.new()
var _age := 0.0
@onready var _air := (get_node("../WorldEnvironment") as WorldEnvironment).environment


func _ready() -> void:
	_air.fog_light_color = Color(0.3, 0.21, 0.16)
	_air.fog_density = HAZE
	var wrecks: Array[Transform3D] = []
	var ruins: Array[Transform3D] = []
	var traps: Array[Transform3D] = []
	var edge := Rules.TABLE_HX - 1.6
	var side := Rules.TABLE_HZ - 1.6
	# Turned half round, one half of the table is the other, so neither side has the better ground.
	for turn: float in [0.0, PI]:
		var half := Basis(Vector3.UP, turn)
		# The front of a ruin faces +Z. The cable crosses the edge near x 157.
		for x: float in [-243.0, -206.0, -186.0, -122.0, -92.0, -74.0, -36.0, 28.0, 46.0, 98.0, 128.0, 192.0, 226.0, 244.0]:
			ruins.append(Transform3D(half, half * Vector3(x, 0.0, -side)))
		for z: float in [-104.0, -78.0, -34.0, 48.0, 66.0, 112.0]:
			ruins.append(Transform3D(half * Basis(Vector3.UP, PI * 0.5), half * Vector3(-edge, 0.0, z)))
		for spot: Vector3 in [Vector3(-222.0, 0.7, -138.0), Vector3(-54.0, 2.1, -138.5), Vector3(76.0, -0.6, -138.0), Vector3(210.0, 2.6, -138.5), Vector3(-264.0, 0.3, 6.0)]:
			wrecks.append(Transform3D(half * Basis(Vector3.UP, spot.y), half * Vector3(spot.x, 0.0, spot.z)))
			_burn(half * Vector3(spot.x, 1.2, spot.z), 2.6, true)
		for spot: Vector3 in [Vector3(-16.0, 0.3, -140.0), Vector3(-20.0, 1.2, -139.5), Vector3(-2.0, 2.0, -140.0), Vector3(110.0, 0.8, -139.0), Vector3(-265.0, 0.5, -58.0), Vector3(-265.0, 1.7, 88.0)]:
			traps.append(Transform3D(half * Basis(Vector3.UP, spot.y), half * Vector3(spot.x, 0.0, spot.z)))
		# Sunk in the oil, which burns in places.
		for spot: Vector3 in [Vector3(0.6, 0.5, -112.0), Vector3(-0.8, 2.2, -58.0)]:
			var hulk := (load("res://assets/sculta/wreck.glb") as PackedScene).instantiate() as Node3D
			hulk.transform = Transform3D(half * Basis.from_euler(Vector3(0.16, spot.y, 0.12)), half * Vector3(Rules.river_x(spot.z) + spot.x, -1.7, spot.z))
			for mesh: MeshInstance3D in hulk.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = _color(String(mesh.name))
			add_child(hulk)
			_in_river.append(hulk)
		for spot: Vector3 in [Vector3(1.4, 0.1, -126.0), Vector3(-1.6, 0.1, -88.0), Vector3(1.8, 0.1, -62.0), Vector3(0.4, 0.1, -31.0)]:
			_in_river.append(_burn(half * (spot + Vector3(Rules.river_x(spot.z), -0.85, 0.0)), 1.7, false))
		# Low fires in the open.
		for spot: Vector3 in [Vector3(38.0, 0.05, -8.0), Vector3(104.0, 0.05, 66.0), Vector3(98.0, 0.05, -84.0)]:
			_burn(half * spot, 0.9, false)
	_lay("wreck", wrecks)
	_lay("ruin", ruins)
	_lay("hedgehog", traps)
	_mud.shader = GROUND
	_mud.set_shader_parameter("bends", Rules.RIVER_BENDS)
	_mud.set_shader_parameter("river", Rules.RIVER_HX)
	var hot := PackedVector2Array()
	for fire in _fires:
		hot.append(Vector2(fire.position.x, fire.position.z))
	while hot.size() < FIRES:
		hot.append(Vector2(9999.0, 9999.0))
	_mud.set_shader_parameter("fires", hot)
	_grow()
	_picture = ImageTexture.create_from_image(_map)
	_mud.set_shader_parameter("ground_map", _picture)
	for kind: String in made:
		_scars[kind] = _lay(kind, [], SCARS)
	_wood = _lay("tree", [], Rules.TREES * 2)
	for pad: String in ["../BaseSlot0", "../BaseSlot1"]:
		for mesh: MeshInstance3D in get_node(pad).find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh: MeshInstance3D in get_node("../Table").find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _mud
		# Nothing lies under the ground, and a plane this wide would shade itself in stripes.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scatter()
	_float_embers()


# The same places on every machine and in every match. Half is drawn, and the other half is that half turned round.
func _scatter() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1916
	for kind: String in PAIRS:
		var spots: Array[Transform3D] = []
		while spots.size() < int(PAIRS[kind]) * 2:
			var at := Vector3(dice.randf_range(12.0, Rules.TABLE_HX - 12.0), 0.0, dice.randf_range(-Rules.TABLE_HZ + 10.0, Rules.TABLE_HZ - 10.0))
			if not open(at) or absf(Rules.bank(at)) < 11.0:
				continue
			var turned := Basis(Vector3.UP, dice.randf_range(0.0, TAU))
			if kind == "bush":
				turned = turned.scaled(Vector3.ONE * dice.randf_range(0.7, 1.3))
			spots.append(Transform3D(turned, at))
			spots.append(Transform3D(Basis(Vector3.UP, PI) * turned, -at))
		for many in _lay(kind, spots):
			_litter.append([many, spots])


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
		show.material_override = _color(String(part.name))
		add_child(show)
		parts.append(many)
	scene.free()
	return parts


# Colors the ground map and plants the grass. The same on every machine.
func _grow() -> void:
	var wide := FastNoiseLite.new()
	wide.seed = 1916
	wide.frequency = 0.017
	for x in _map.get_width():
		for y in _map.get_height():
			var at := Vector3((x + 0.5) * GRAIN - Rules.TABLE_HX, 0.0, (y + 0.5) * GRAIN - Rules.TABLE_HZ)
			# Turned halves again, and bare mud along the oil.
			var side := 1.0 if at.x >= 0.0 else -1.0
			var green := smoothstep(-0.32, 0.05, wide.get_noise_2d(at.x * side, at.z * side)) * smoothstep(5.0, 13.0, absf(Rules.bank(at)))
			_map.set_pixel(x, y, Color(green, 0.0, 0.0))
	for fire in _fires:
		_scorch(fire.position, 5.0 if absf(Rules.bank(fire.position)) > Rules.RIVER_HX else 0.0)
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
		(squares[square] as Array).append(at)
	var scene := (load("res://assets/sculta/grass.glb") as PackedScene).instantiate()
	var tuft := ((scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D).mesh
	scene.free()
	var mat := _color("grass")
	mat.vertex_color_use_as_albedo = true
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
	for spot: Vector3 in _trees.keys():
		if spot.distance_to(at) <= Rules.ROCKET_RADIUS + 2.0:
			_trees.erase(spot)
			_scar("stump", Transform3D(Basis(Vector3.UP, spot.x + spot.z), spot))
	for pit in _dug:
		var off := _inside(pit, at)
		if off.x < Rules.TRENCH_HALF.x + 3.5 and off.z < Rules.TRENCH_HALF.z + 3.5:
			return
	# Nothing to dig in the oil, a pond, or on top of a heart.
	if at.y > 1.0 or absf(Rules.bank(at)) < Rules.RIVER_HX + 1.0:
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
			if (spots[i] as Vector3).distance_to(Vector3(at.x, 0.0, at.z)) < reach:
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
	_scar("crater", Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size * (0.85 + 0.3 * fposmod(turn * 7.0, 1.0)), size, size)), Vector3(at.x, high, at.z)))


func _scar(kind: String, spot: Transform3D) -> void:
	for many: MultiMesh in _scars[kind]:
		many.set_instance_transform(int(made[kind]) % SCARS, spot)
		many.visible_instance_count = mini(int(made[kind]) + 1, SCARS)
	made[kind] = int(made[kind]) + 1


# Draws the trees that stand now.
func _plant() -> void:
	var now: Array[Vector3] = []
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
				many.set_instance_color(i, Color(0.06, 0.2, 0.13).lerp(Color(0.13, 0.3, 0.11), odd))


# A new match on this machine starts on whole ground.
func _heal() -> void:
	_trees.clear()
	for kind: String in made:
		made[kind] = 0
		for many: MultiMesh in _scars[kind]:
			many.visible_instance_count = 0
	for square: Vector2i in _grass:
		(_grass[square]["show"] as Node).queue_free()
	_grass.clear()
	_dug.clear()
	for lot in _litter:
		for i in (lot[1] as Array).size():
			(lot[0] as MultiMesh).set_instance_transform(i, lot[1][i])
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


func _paint_walls(trench: Trench) -> void:
	for mesh: MeshInstance3D in trench.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		if not _walls.has(part):
			_walls[part] = ShaderMaterial.new()
			_walls[part].shader = preload("res://battlefield/trench.gdshader")
			_walls[part].set_shader_parameter("color", BoardView.PARTS.get(part, Color(0.44, 0.38, 0.27)))
			_tell_pits(_walls[part])
		mesh.material_override = _walls[part]


func _color(part: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	mat.albedo_color = COLORS[part]
	mat.vertex_color_use_as_albedo = part == "tree"
	mat.vertex_color_is_srgb = part == "tree"
	return mat


func _burn(at: Vector3, tall: float, smoke: bool) -> Node3D:
	var fire := (load("res://assets/sculta/flame.glb") as PackedScene).instantiate() as Node3D
	for mesh: MeshInstance3D in fire.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = Fx._glow(Color(1.0, 0.8, 0.3) if mesh.name == "fire" else Color(0.95, 0.33, 0.08))
		# Fire throws no shadow.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = at
	fire.set_meta("tall", tall)
	add_child(fire)
	_fires.append(fire)
	if smoke:
		_smoke(at)
	return fire


func _smoke(at: Vector3) -> void:
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 6
	puff.rings = 3
	var mat := Fx._glow(Color(1.0, 1.0, 1.0, 0.5))
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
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
	add_child(smoke)
	_smokes.append(smoke)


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
	tones.set_color(0, Color(1.0, 0.55, 0.12))
	tones.set_color(1, Color(0.32, 0.29, 0.27))
	tones.add_point(0.55, Color(1.0, 0.36, 0.08))
	_embers.color_initial_ramp = tones
	add_child(_embers)


func _process(delta: float) -> void:
	_age += delta
	if Match.time < _last - 1.0:
		_heal()
	_last = Match.time
	_plant()
	# The haze belongs to the battlefield. From the table the air is clean.
	var eye := get_viewport().get_camera_3d().global_position
	_air.fog_enabled = eye.y < Rules.GLASS_H
	_embers.visible = _air.fog_enabled
	_embers.position = Vector3(eye.x, 2.5, eye.z)
	for air: Air in Simulated.find_all(Air):
		_mud.set_shader_parameter("night", 1.0 - smoothstep(-SkyView.FULL * 0.5, SkyView.FULL * 0.5, air.lamp().y))
		_mud.set_shader_parameter("lamp", air.lamp() if air.lamp().y > 0.0 else Vector3(90.0, 300.0, 160.0))
		_mud.set_shader_parameter("cloud_shade", 0.55 * smoothstep(0.0, SkyView.FULL * 0.5, air.lamp().y))
		for smoke in _smokes:
			smoke.gravity = _lean(air, smoke.position) * 0.22
		_embers.gravity = _lean(air, eye) * 0.3
	for square: Vector2i in _grass:
		var show: MultiMeshInstance3D = _grass[square]["show"]
		show.visible = _embers.visible and Vector2(show.position.x - eye.x, show.position.z - eye.z).length() < TUFT_SIGHT
	for i in _fires.size():
		var tall := float(_fires[i].get_meta("tall"))
		var lick := 1.0 + 0.22 * sin(_age * 9.0 + i * 2.1) + 0.13 * sin(_age * 23.0 + i * 5.3)
		_fires[i].scale = Vector3(tall * 0.8, tall * lick, tall * 0.8)
		_fires[i].rotation.y = _age * 0.7 + i
	_dig()
	var bridges := Simulated.find_all(Bridge)
	for thing in _in_river:
		thing.visible = bridges.all(func(bridge: Bridge) -> bool: return absf(bridge.position.z - thing.position.z) > BRIDGE_ROOM)
