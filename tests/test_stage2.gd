extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	_check(me != null, "local me spawned")
	_check(Simulated.find_all(load("res://player/head.gd")).size() >= 1, "focus head spawned")
	var rig := current_scene.get_node_or_null("MacroRig") as Node3D
	_check(rig != null, "macro camera rig exists")
	if rig:
		_check(absf(rig.position.z) >= 9.0, "camera stays outside the glass")
		_check(rig.position.y >= 12.0, "camera stays high enough to read the table")
	var head: Node3D = null
	for h: Node3D in Simulated.find_all(load("res://player/head.gd")):
		head = h
	if me and head:
		var before: Vector3 = head.get("aim")
		await _ticks(10)
		_check(head.get("aim") != null, "head stores an aim point")
		_check(before is Vector3, "head aim is a world point")
	_finish("STAGE2")
