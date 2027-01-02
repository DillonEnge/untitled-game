class_name MonitorView
extends Node3D

# The monitor on the left rim of the table. It shows what is wrong on its player's side for as long as it is, the worst first.
# The other player's stays dark, so it gives nothing away.

const AT := Vector3(-93.0, 97.0, 158.0)
const SIZE := 0.85
const LINES := 4
const GREEN := Color(0.35, 0.95, 0.55)
const AMBER := Color(1.0, 0.72, 0.25)
const RED := Color(1.0, 0.3, 0.22)
# How often it looks, in seconds, and how long a new line blinks.
const LOOK := 0.25
const BLINK := 3.0

# What it shows, as pairs of text and color. Tests read it.
var told: Array = []

var _since := {}
var _wait := 0.0
var _rows: Array[Label3D] = []


func _ready() -> void:
	position = AT
	_face(Basis(Vector3.RIGHT, -atan2(Rules.CAM_H, Rules.CAM_OUT)).y)
	for i in LINES + 1:
		var row := Label3D.new()
		row.pixel_size = 0.05
		row.font_size = 72 if i > 0 else 44
		row.outline_size = 0
		row.shaded = false
		row.width = 640.0
		row.position = Vector3(0.0, 8.4 - i * 4.4 + (0.6 if i == 0 else 0.0), 3.1)
		add_child(row)
		_rows.append(row)


func _process(delta: float) -> void:
	var me := Ui.me()
	var own := me != null and not me.away and (get_parent().get_parent() as FocusHead).slot == me.slot
	var cam := get_viewport().get_camera_3d()
	if own and cam != null and me.mode == Commander.Mode.TABLE:
		_face((get_parent() as Node3D).global_basis.orthonormalized().inverse() * cam.global_basis.y)
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		told = needs(me) if own else []
		for line: Array in told:
			_since[line[0]] = _since.get(line[0], 0.0) + LOOK
		for text: String in _since.keys():
			if not told.any(func(line: Array) -> bool: return line[0] == text):
				_since.erase(text)
	_rows[0].text = "FIELD STATUS" if own else ""
	_rows[0].modulate = Color(GREEN, 0.6)
	for i in LINES:
		var row := _rows[i + 1]
		row.text = told[i][0] if i < told.size() else "ALL CLEAR" if own and told.is_empty() and i == 1 else ""
		row.modulate = told[i][1] if i < told.size() else GREEN
		if i < told.size() and float(_since.get(told[i][0], BLINK)) < BLINK and fmod(Time.get_ticks_msec() * 0.001, 0.4) < 0.16:
			row.modulate.a = 0.15
	# More than fits.
	if told.size() > LINES:
		_rows[LINES].text = "+%d MORE" % (told.size() - LINES + 1)
		_rows[LINES].modulate = AMBER
	var lamp := ($Model.find_child("tally", true, false) as MeshInstance3D).material_override as StandardMaterial3D
	if lamp != null:
		lamp.emission = RED
		lamp.emission_energy_multiplier = 2.5 if told.any(func(line: Array) -> bool: return line[1] == RED) and fmod(Time.get_ticks_msec() * 0.001, 1.0) < 0.5 else 0.0


# It turns on its arm to face the player's eyes, upright in their view wherever they look. A fixed one leans in all views but one.
# The body that carries it is turned to its seat already.
func _face(up: Vector3) -> void:
	basis = Basis.looking_at(Vector3(0.0, Rules.CAM_H, Rules.CAM_OUT) - AT, up, true).scaled(Vector3.ONE * SIZE)


# Everything that needs the player now.
# The player reads the same on foot, where the monitor is out of sight, see hud.gd.
static func needs(me: Commander) -> Array:
	var bad: Array = []
	var warn: Array = []
	var director: MatchDirector = null
	for found: MatchDirector in Simulated.find_all(MatchDirector):
		director = found
	if director == null:
		return []
	var slot := me.slot
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot == slot and heart.glass_hp <= 0:
			bad.append(["HEART FAILING", RED])
		elif heart.slot == slot and heart.glass_hp < Rules.GLASS_HP / 2:
			warn.append(["GLASS AT %d" % heart.glass_hp, AMBER])
	for machine: Machine in Simulated.find_all(Machine):
		if machine.slot == slot and machine.hp <= 0:
			bad.append(["FORGE DOWN" if machine.kind == 0 else "STILL DOWN", RED])
	if director.machines_up(slot) and not director.forge_works(slot):
		bad.append(["NO OPERATOR", RED])
	for dome: Dome in Simulated.find_all(Dome):
		if dome.slot == slot and dome.ammo <= 0:
			bad.append(["DOME EMPTY", RED])
	var arms := int(director.arms_bank.get(slot, 0))
	if director.arms_bank.has(slot) and arms < Rules.ARMS_KEEP:
		warn.append(["ARMS LOW: %d" % arms, AMBER])
	var queue := str(director.forge_queue.get(slot, ""))
	if queue != "" and int(director.metal_bank.get(slot, 0)) < director.unit_cost(queue[0]) and float(director.gen_left.get(slot, 0.0)) <= 0.0:
		warn.append(["NEEDS METAL", AMBER])
	for pipe: Pipe in Simulated.find_all(Pipe):
		if pipe.slot == slot and pipe.built() and not pipe.flowing():
			bad.append(["PIPE LEAK", RED])
	for mlrs: Mlrs in Simulated.find_all(Mlrs):
		if mlrs.slot == slot and mlrs.built():
			if mlrs.driver == null:
				warn.append(["MLRS: NO CREW", AMBER])
			elif mlrs.arms < Rules.ROCKET_ARMS and mlrs.left == 0:
				warn.append(["MLRS: NO ARMS", AMBER])
	var dry := 0
	for humvee: Humvee in Simulated.find_all(Humvee):
		dry += 1 if humvee.slot == slot and humvee.tank <= 0.0 else 0
	if dry > 0:
		warn.append(["OUT OF FUEL: %d" % dry, AMBER])
	var empty := 0
	for soldier: Soldier in Simulated.find_all(Soldier):
		empty += 1 if soldier.team_slot == slot and soldier.hp > 0 and soldier.rounds <= 0 else 0
	if empty > 0:
		warn.append(["NO ROUNDS: %d" % empty, AMBER])
	var idle := 0
	for worker: Worker in Simulated.find_all(Worker):
		idle += 1 if worker.team_slot == slot and worker.hp > 0 and worker.idle() else 0
	if idle > 0:
		warn.append(["IDLE WORKERS: %d" % idle, AMBER])
	return bad + warn
