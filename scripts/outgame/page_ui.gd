extends RefCounted

const INK := Color("#153d41")
const MUTED := Color("#496968")
const TEAL := Color("#12675f")
const PAPER := Color("#fffdf0")
const CREAM := Color("#f5f2df")
const GOLD := Color("#ffcc65")
const EDGE := Color("#c0d3bc")
const BOLD: Font = preload("res://assets/fonts/nanum_square_round/NanumSquareRoundEB.ttf")


static func box(fill: Color, radius: int, edge: Color = Color.TRANSPARENT, stroke: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(stroke)
	return style


static func padding(parent: Control, horizontal: int, vertical: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", horizontal)
	margin.add_theme_constant_override("margin_right", horizontal)
	margin.add_theme_constant_override("margin_top", vertical)
	margin.add_theme_constant_override("margin_bottom", vertical)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(margin)
	return margin


static func body(page: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := padding(scroll, 26, 24)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)
	return column


static func card(parent: Control, tint: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(tint, 20, EDGE, 2))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin := padding(panel, 20, 16)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column


static func label(parent: Control, caption: String, font_size: int = 22, ink: Color = INK) -> Label:
	var result := Label.new()
	result.text = caption
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", ink)
	parent.add_child(result)
	return result


static func heading(parent: Control, caption: String) -> Label:
	var title := label(parent, caption, 30)
	title.add_theme_font_override("font", BOLD)
	return title


static func skin_button(button: Button, primary: bool = false) -> void:
	var fill := TEAL if primary else PAPER
	var ink := Color.WHITE if primary else INK
	button.add_theme_font_override("font", BOLD)
	button.add_theme_font_size_override("font_size", 23)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_color_override("font_focus_color", ink)
	button.add_theme_color_override("font_disabled_color", Color("#63716a"))
	button.add_theme_stylebox_override("normal", box(fill, 16, TEAL if primary else EDGE, 2))
	button.add_theme_stylebox_override("hover", box(fill.lightened(0.09), 16, TEAL, 2))
	button.add_theme_stylebox_override("pressed", box(fill.darkened(0.10), 16, TEAL, 2))
	button.add_theme_stylebox_override("disabled", box(Color("#e0e4d9"), 16, EDGE, 2))
	var focus := box(Color.TRANSPARENT, 16, Color("#c48c22"), 3)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func action(parent: Control, caption: String, pressed: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 62
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_button(button, primary)
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


static func picture(parent: Control, texture: Texture2D, min_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = min_size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect
