class_name Tracer
extends Node3D

# A bright round flying from the muzzle to where the shot landed. Only this machine's picture of it: the match has
# already decided the hit.
const SPEED := 200.0
const LONG := 2.2

# Says where the end of the barrel is now.
var _barrel: Callable
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _drawn := false
var _way := Vector3.FORWARD
var _length := 0.0
# Starts whole, so even a slow machine draws it once.
var _gone := LONG


func show_shot(barrel: Callable, to: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.0, 2.3, 0.8)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat
	_barrel = barrel
	_to = to
	_aim()
	# The kick of the shot has still to move the rifle in this picture.
	_aim.call_deferred()


func _aim() -> void:
	_from = _barrel.call()
	_length = _from.distance_to(_to)
	if _length > 0.05:
		_way = (_to - _from) / _length
	_place()


func _process(delta: float) -> void:
	if not _drawn:
		# The first picture has it whole at the barrel.
		_drawn = true
		return
	_gone += delta * SPEED
	if _gone - LONG >= _length:
		queue_free()
		return
	_place()


# The round comes out of the muzzle and goes into what it hit, so both ends are cut to the line.
func _place() -> void:
	var back := clampf(_gone - LONG, 0.0, _length)
	var front := clampf(_gone, back + 0.05, maxf(_length, back + 0.05))
	var at := _from + _way * (back + front) * 0.5
	# Thicker the farther away it is, or nobody at the table could see it.
	var cam := get_viewport().get_camera_3d()
	var wide := maxf(0.5, cam.global_position.distance_to(at) * 0.035) if cam != null else 0.5
	var up := Vector3.RIGHT if absf(_way.y) > 0.99 else Vector3.UP
	global_transform = Transform3D(Basis.looking_at(_way, up) * Basis.from_scale(Vector3(wide, wide, (front - back) * maxf(1.0, wide * 0.5))), at)
