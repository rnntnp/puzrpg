extends Button
## The entire illustrated card is one touch target, including its icon and effect text.

const GOLD := Color("ffda88")
var _tint: Color
var _press: Tween


func present(card_id: int, unique: bool, title: String, tag: String, description: String,
		tint: Color, advanced: bool, slot: int) -> void:
	set_meta(&"card_id", card_id)
	accessibility_name = "%s, %s. %s" % [title, tag, description]
	_tint = GOLD if advanced else tint
	$Pearl.configure(card_id, unique, _tint)
	$Heading.text = title
	$Tag.text = tag
	$Tag.add_theme_color_override(&"font_color", _tint)
	_set_effect(description)
	var base := Color("282a49") if advanced else Color("112740")
	add_theme_stylebox_override(&"normal", _panel(base.lerp(_tint, 0.043), 0.88 if advanced else 0.51))
	add_theme_stylebox_override(&"hover", _panel(base.lerp(_tint, 0.13), 0.97))
	add_theme_stylebox_override(&"pressed", _panel(base.lerp(_tint, 0.23), 1.0))
	var ring := _panel(Color.TRANSPARENT, 0.85)
	ring.shadow_size = 0
	ring.set_border_width_all(3)
	add_theme_stylebox_override(&"focus", ring)
	button_down.connect(_push.bind(0.974))
	button_up.connect(_push.bind(1.0))
	modulate.a = 0.0
	$Pearl.pivot_offset = $Pearl.size * 0.5
	$Pearl.scale = Vector2.ONE * 0.72
	var entry := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	entry.set_ignore_time_scale(true)
	entry.tween_property(self, "modulate:a", 1.0, 0.16).set_delay(0.05 * slot)
	entry.tween_property($Pearl, "scale", Vector2.ONE, 0.29).set_delay(0.05 * slot) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_effect(description: String) -> void:
	# Keep every number sourced from the active tuning Resource, including decimal multipliers.
	var numbers := RegEx.new()
	numbers.compile("[+]?[0-9]+(?:[.~][0-9]+)?%?")
	var body := $Effect as RichTextLabel
	var lines := _balance_lines(body, description)
	body.text = numbers.sub(lines, "[color=#%s][b]$0[/b][/color]" % _tint.to_html(false), true)
	for points in [24, 22, 20, 18]:
		body.add_theme_font_size_override(&"normal_font_size", points)
		body.add_theme_font_size_override(&"bold_font_size", points)
		if body.get_content_height() <= 87:
			break
	body.offset_top = 72.0 + maxf(0.0, (82.0 - body.get_content_height()) * 0.5)


func _balance_lines(body: RichTextLabel, text: String) -> String:
	# Korean line breaking permits a final syllable on its own. Prefer two whole phrases.
	var font := body.get_theme_font(&"bold_font")
	var points := body.get_theme_font_size(&"bold_font_size")
	var limit := body.size.x - 6.0
	if text.contains("\n") or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x <= limit:
		return text
	var result := text
	var best := INF
	var cut := text.find(" ")
	while cut > 0:
		var first := text.left(cut)
		var second := text.substr(cut + 1)
		var a := font.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var b := font.get_string_size(second, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		if maxf(a, b) <= limit:
			var cost := absf(a - b)
			if first.ends_with(" 후") or first.ends_with("마다") or first.ends_with("면") \
					or first.ends_with("부터") or first.ends_with("이") or second.begins_with("("):
				cost -= 3.0 * points
			if cost < best:
				result = first + "\n" + second
				best = cost
		cut = text.find(" ", cut + 1)
	return result


func _panel(background: Color, opacity: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = Color(_tint, opacity)
	style.set_corner_radius_all(27)
	style.set_border_width_all(2)
	style.shadow_color = Color("03092184")
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style


func _draw() -> void:
	draw_line(Vector2(144, 68), Vector2(607, 68), Color(_tint, 0.19), 1.5, true)
	draw_line(Vector2(33, 3), Vector2(111, 3), Color(_tint, 0.54), 2.0, true)
	draw_circle(Vector2(117, 4), 2.0, Color(_tint, 0.58), true, -1.0, true)


func _push(factor: float) -> void:
	if _press and _press.is_valid():
		_press.kill()
	_press = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	_press.tween_property(self, "scale", Vector2.ONE * factor, 0.07) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
