class_name LogoView
extends TextureRect

# The picture that shows while the game sets up. The heart in its case beats and the bubbles rise: pump.webp has that part of it once
# for each step, see build_logo.py. The last step leads into the first, so it goes round without a seam.

const PUMP := preload("res://assets/logo/pump.webp")
const STEPS := 24
const ROW := 6
# How long it takes to go round once. That is two beats.
const ROUND := 2.0
# Where that part is in the whole picture. build_logo.py prints it.
const CORNER := Vector2(531.0, 109.0)

var _began := Time.get_ticks_msec()


func _init() -> void:
	texture = preload("res://assets/logo/logo.webp")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _process(_delta: float) -> void:
	queue_redraw()


func step() -> int:
	return int((Time.get_ticks_msec() - _began) / 1000.0 / ROUND * STEPS) % STEPS


func _draw() -> void:
	var whole := texture.get_size()
	var fit := minf(size.x / whole.x, size.y / whole.y)
	var part := PUMP.get_size() / Vector2(ROW, STEPS / ROW)
	var now := step()
	draw_texture_rect_region(PUMP, Rect2((size - whole * fit) / 2.0 + CORNER * fit, part * fit), Rect2(Vector2(now % ROW, now / ROW) * part, part))
