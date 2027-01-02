class_name Bullet
extends SimulatedIdentity

# A round on its way. It flies straight at first and drifts more and more to one side, so all it can hit from 10 m lies on a dinner
# plate, and that plate grows with the distance. Nothing else ends a shot: it goes on to the glass around the table.

var slot := 0
# The soldier who fired. The round starts inside that one, and a ray does not hit what it starts in.
var gunner: Soldier
# The player in that soldier then, or 0.
var shooter := 0
var velocity := Vector3.ZERO
var drift := Vector3.ZERO
var start := Vector3.ZERO
# From where it starts to the end of the barrel. Only the picture needs it.
var barrel := Vector3.ZERO


func _ready() -> void:
	Simulated.on(tick, _tick)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.0, 2.3, 0.8)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat


func _tick(delta: float) -> void:
	velocity += drift * delta
	var to := position + velocity * delta
	if strike(position, to):
		queue_free()
		return
	position = to
	if absf(to.x) > Rules.TABLE_HX or absf(to.z) > Rules.TABLE_HZ or to.y > Rules.GLASS_H:
		queue_free()


# The first thing on this part of its way stops it: an enemy is hurt, anything else is cover. True when something did.
func strike(from: Vector3, reach: Vector3) -> bool:
	# The world as the shooter saw it, so a moving target is hit where it was aimed at.
	var space := Simulated.rewind_3d()
	if space == null:
		return false
	var to := reach
	var query := PhysicsRayQueryParameters3D.create(from, to, 3)
	var hit := space.intersect_ray(query)
	var met := Soldier.Hit.NOTHING
	var on := Soldier.On.METAL
	if not hit.is_empty():
		to = hit.position
	# The ground has no body.
	var dug := 2.0
	for rules: Rules in Simulated.find_all(Rules):
		dug = rules.ground_hit(from, to)
	if dug <= 1.0:
		to = from.lerp(to, dug)
	# Neither has a pipe, because it lies at any angle.
	var pipe: Pipe = null
	var nearest := 1.0
	for one: Pipe in Simulated.find_all(Pipe):
		var part := one.struck(from, to)
		if part <= nearest:
			nearest = part
			pipe = one
	# Nor has whoever stands in the hatch of a humvee, a raised pod, or a charge on the ground.
	var ride: Humvee = null
	for one: Humvee in Simulated.find_all(Humvee):
		var part := one.above(from, to) if one.slot != slot and one.hp > 0 else 2.0
		if part <= nearest:
			nearest = part
			ride = one
	var bomb: Charge = null
	for one: Charge in Simulated.find_all(Charge):
		var part := Rules.passes(from, to, one.position + Vector3(0.0, 0.17, 0.0), 0.28)
		if part <= nearest:
			nearest = part
			bomb = one
	if bomb != null:
		# That sets it off.
		to = from.lerp(to, nearest)
		bomb.left = 0.0
		met = Soldier.Hit.DEEP
	elif ride != null:
		to = from.lerp(to, nearest)
		met = ride.take_shot(from, to)
	elif pipe != null:
		to = from.lerp(to, nearest)
		pipe.hurt(Rules.GUN_DAMAGE, to)
		met = Soldier.Hit.COVER if pipe.slot == slot else Soldier.Hit.HURT
		on = Soldier.On.GLASS
	elif dug <= 1.0:
		met = Soldier.Hit.COVER
		on = Soldier.On.DIRT
	elif hit.is_empty():
		return false
	else:
		met = Soldier.Hit.COVER
		var foe: Soldier = null
		var hand: Worker = null
		if hit.collider is Building or hit.collider is Deposit:
			on = Soldier.On.STONE
		elif hit.collider is BoardTree or hit.collider is Bridge or hit.collider is Pickup:
			on = Soldier.On.WOOD
		elif hit.collider is Heart:
			on = Soldier.On.GLASS
		if hit.collider is Soldier:
			if (hit.collider as Soldier).team_slot != slot:
				foe = hit.collider as Soldier
				met = foe.take_shot(to.y - foe.position.y)
		elif hit.collider is Worker:
			if (hit.collider as Worker).team_slot != slot:
				hand = hit.collider as Worker
				hand.apply_hurt(Rules.GUN_DAMAGE)
				met = Soldier.Hit.HURT
		elif hit.collider is Machine:
			if (hit.collider as Machine).slot != slot:
				(hit.collider as Machine).hurt(Rules.GUN_DAMAGE)
				met = Soldier.Hit.HURT
		elif hit.collider is Heart:
			if (hit.collider as Heart).slot != slot:
				met = Soldier.Hit.DEEP if (hit.collider as Heart).hurt(Rules.GUN_DAMAGE, to, true) > 1 else Soldier.Hit.HURT
		elif hit.collider is Humvee:
			if (hit.collider as Humvee).slot != slot:
				met = (hit.collider as Humvee).take_shot(from, to)
		elif hit.collider is Bridge:
			(hit.collider as Bridge).hurt(Rules.GUN_DAMAGE)
			if (hit.collider as Bridge).slot != slot:
				met = Soldier.Hit.HURT
		if gunner != null and is_instance_valid(gunner) and gunner.possessed_by != 0 and met != Soldier.Hit.NOTHING and met != Soldier.Hit.COVER:
			gunner.call_target(foe, hand, to)
	var came := start
	var who := shooter
	Simulated.view(func(): Fx.live.landed(came, to, met, who, on))
	return true


# The picture: a bright streak along its way, that leaves the barrel and not the eyes.
func _process(_delta: float) -> void:
	var streak := $Streak as Node3D
	var gone := start.distance_to(global_position)
	var way := velocity.normalized()
	streak.visible = gone > 0.5
	if not streak.visible:
		return
	var at := global_position + barrel * maxf(0.0, 1.0 - gone / 12.0)
	# Thicker the farther away it is, or nobody at the table could see it.
	var cam := get_viewport().get_camera_3d()
	var wide := maxf(0.5, cam.global_position.distance_to(at) * 0.035) if cam != null else 0.5
	var up := Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP
	streak.global_transform = Transform3D(Basis.looking_at(way, up) * Basis.from_scale(Vector3(wide, wide, minf(2.2, gone) * maxf(1.0, wide * 0.5))), at)
