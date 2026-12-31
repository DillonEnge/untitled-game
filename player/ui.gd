class_name Ui

# The one look every panel, button and mark shares. Sizes are in canvas pixels: the window's content scale does the rest.
const INK := Color(0.93, 0.94, 0.95)
const MUTED := Color(0.72, 0.74, 0.78)
const PANEL := Color(0.07, 0.08, 0.1, 0.92)
const LINE := Color(1, 1, 1, 0.12)
const ACCENT := Color(0.88, 0.7, 0.42)
const GOOD := Color(0.45, 0.85, 0.5)
const BAD := Color(1.0, 0.42, 0.36)
const BLUE := Color(0.42, 0.68, 1.0)
const RED := Color(1.0, 0.45, 0.4)
const ORANGE := Color(1.0, 0.66, 0.2)
const TEXT := 15
const SMALL := 12
const EDGE := 10.0
const CARD := Vector2(66.0, 46.0)


# The second player is orange and not red. Prefs sets it.
static var orange := false


static func team(slot: int) -> Color:
	return BLUE if slot == 0 else ORANGE if orange else RED


static func theme() -> Theme:
	var look := Theme.new()
	look.default_font_size = TEXT
	look.set_color("font_color", "Label", INK)
	look.set_stylebox("panel", "PanelContainer", box(PANEL, 8, 10, 8, LINE))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill: Color = {"normal": Color(0.17, 0.18, 0.215), "hover": Color(0.25, 0.265, 0.31), "disabled": Color(0.11, 0.115, 0.135)}.get(state, Color(0.36, 0.29, 0.17))
		look.set_stylebox(state, "Button", box(fill, 6, 10, 4, ACCENT if state.ends_with("pressed") else Color.TRANSPARENT))
	look.set_stylebox("focus", "Button", box(Color.TRANSPARENT, 6, 10, 4, INK))
	look.set_color("font_color", "Button", INK)
	look.set_color("font_hover_color", "Button", Color.WHITE)
	look.set_color("font_pressed_color", "Button", Color.WHITE)
	look.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.56))
	look.set_stylebox("normal", "LineEdit", box(Color(0.04, 0.045, 0.055), 6, 8, 4, LINE))
	look.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 6, 8, 4, ACCENT))
	look.set_color("font_placeholder_color", "LineEdit", MUTED)
	look.set_stylebox("background", "ProgressBar", box(Color(0.03, 0.035, 0.045, 0.9), 4, 0, 0, LINE))
	look.set_stylebox("panel", "TooltipPanel", box(Color(0.03, 0.035, 0.045, 0.98), 6, 8, 5, LINE))
	look.set_font_size("font_size", "TooltipLabel", 13)
	for kind: String in ["HBoxContainer", "VBoxContainer"]:
		look.set_constant("separation", kind, 6)
	return look


static func box(fill: Color, corner: int, side: float, top: float, line: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(corner)
	style.content_margin_left = side
	style.content_margin_right = side
	style.content_margin_top = top
	style.content_margin_bottom = top
	if line.a > 0.0:
		style.set_border_width_all(1)
		style.border_color = line
	return style


# A panel in the "ui" group takes the fingers and clicks that land on it.
static func panel() -> PanelContainer:
	var made := PanelContainer.new()
	made.add_to_group("ui")
	return made


static func label(parent: Node, text := "", color := INK, size := TEXT) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_color_override("font_color", color)
	made.add_theme_font_size_override("font_size", size)
	parent.add_child(made)
	return made


static func button(parent: Node, text: String, pressed: Callable, tip := "") -> Button:
	var made := Button.new()
	made.text = text
	made.tooltip_text = tip
	# The keys play the game, so a clicked button must not keep them.
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size.y = 32
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made


# The pictures of the game, see assets/icons/build_icons.py.
static func icon(name: String) -> Texture2D:
	return load("res://assets/icons/%s.svg" % name)


# A picture in a row, in this color.
static func picture(parent: Node, name: String, color := INK, size := 18.0) -> TextureRect:
	var made := TextureRect.new()
	made.texture = icon(name)
	made.modulate = color
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2.ONE * size
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


# A command: its picture, a small line below it, "Sub", and in the corners its key, "Key", and what it costs, "Cost".
static func card(parent: Node, art: String, pressed: Callable, tip := "") -> Button:
	var made := button(parent, "", pressed, tip)
	made.custom_minimum_size = CARD
	made.icon = icon(art)
	made.expand_icon = true
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := made.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_bottom = 16
		style.content_margin_top = 5
		style.content_margin_left = 4
		style.content_margin_right = 4
		made.add_theme_stylebox_override(state, style)
	for corner: Array in [["Key", ACCENT, HORIZONTAL_ALIGNMENT_LEFT], ["Cost", INK, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var mark := label(made, "", corner[1], 11)
		mark.name = corner[0]
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		mark.offset_left = 4
		mark.offset_right = -4
		mark.offset_top = 1
		mark.horizontal_alignment = corner[2]
	var sub := label(made, "", MUTED, 11)
	sub.name = "Sub"
	sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_top = -17
	sub.offset_bottom = -2
	sub.clip_text = true
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return made


# How wide the player sees the table. On a narrower screen it is wider, so both bases and the monitor stay in view.
static func table_fov(view: Vector2) -> float:
	return clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(Rules.CAM_FOV * 0.5)) * 16.0 / 9.0 * view.y / maxf(view.x, 1.0))), Rules.CAM_FOV, 66.0)


static func row(parent: Node) -> HBoxContainer:
	var made := HBoxContainer.new()
	parent.add_child(made)
	return made


static func covers(tree: SceneTree, at: Vector2) -> bool:
	for node: Control in tree.get_nodes_in_group("ui"):
		if node.is_visible_in_tree() and node.get_global_rect().has_point(at):
			return true
	return false


static func me() -> Commander:
	for commander: Commander in Simulated.find_all(Commander):
		if commander.is_owner:
			return commander
	return null


# What a finished launcher is doing, in a word or two.
static func mlrs_status(mlrs: Mlrs) -> String:
	if mlrs.driver == null:
		return "No crew"
	match mlrs.state:
		Mlrs.State.DRIVING:
			return "Driving"
		Mlrs.State.DEPLOYING:
			return "Deploying %d%%" % int(mlrs.raised * 100.0)
		Mlrs.State.PACKING:
			return "Packing %d%%" % int((1.0 - mlrs.raised) * 100.0)
		Mlrs.State.DEPLOYED:
			if not mlrs.aimed:
				return "Not aimed"
			if not mlrs.in_range(mlrs.aim):
				return "Out of range"
			if mlrs.due > 0 and mlrs.left > 0:
				return "Firing"
			if mlrs.left > 0:
				return "Ready %d/%d" % [mlrs.left, Rules.SALVO]
			return "Loading" if mlrs.arms >= Rules.ROCKET_ARMS else "No arms on board"
	return "Parked"
