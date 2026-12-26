extends RefCounted

const FONT = preload("res://assets/fonts/nanum_square_round/NanumSquareRoundEB.ttf")
const TEXT := Color("f4fbff")
const MINT := Color("82f4dd")
const GOLD := Color("ffe394")
const NIGHT := Color("0a2037")
const MUTED := Color("a8c8dd")

static func panel(bg: Color, line: Color, radius: int, width := 2, shade := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.anti_aliasing = true
	if shade:
		style.shadow_color = Color(0.01, 0.04, 0.11, 0.58)
		style.shadow_size = shade
		style.shadow_offset = Vector2(0, shade * 0.6)
	return style

static func lettering(node: Control, size: int, color: Color, outline := 0) -> void:
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_outline_color", Color("09192fe3"))
	node.add_theme_constant_override("outline_size", outline)

static func button(node: Button, size: int, highlight := false, radius := 24) -> void:
	var ink := NIGHT if highlight else TEXT
	var body := MINT if highlight else Color("163653fa")
	var rim := Color("d0fff5") if highlight else Color("45708a")
	lettering(node, size, ink)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		node.add_theme_color_override("font_" + state + "_color", ink)
	node.add_theme_stylebox_override("normal", panel(body, rim, radius, 2, 6))
	node.add_theme_stylebox_override("hover", panel(body.lightened(0.08), TEXT, radius, 2, 6))
	node.add_theme_stylebox_override("pressed", panel(body.darkened(0.15), rim, radius, 2))
	node.add_theme_stylebox_override("focus", panel(Color.TRANSPARENT, GOLD, radius, 3))
