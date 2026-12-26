extends Control

signal depart(index: int)
signal manage(index: int, rewards: bool)
signal archive_requested

const UI = preload("res://scripts/ui/expedition_style.gd")
const Catalog = preload("res://scripts/outgame/expedition_routes.gd")
var _paths: Array[String] = []
var _buttons: Array[Button] = []
var _current := 0
var _bob: Tween
var _accent := UI.MINT
var _locked := false

func _ready() -> void:
	$Frame.draw.connect(_draw_frame)
	$Shade.draw.connect(_draw_shade)
	UI.lettering($Gold, 25, UI.GOLD, 3)
	UI.lettering($Brand, 26, UI.MINT, 5)
	UI.lettering($Region, 57, UI.TEXT, 10)
	UI.lettering($Weather, 26, UI.GOLD, 4)
	UI.lettering($Subtitle, 25, UI.TEXT, 3)
	UI.lettering($Progress, 24, UI.MUTED)
	UI.lettering($Help, 20, UI.MUTED)
	UI.button($Archive, 23, false, 22)
	UI.button($StartRun, 40, true, 34)
	UI.button($Lobby, 27)
	UI.button($Rewards, 27)
	$Archive.pressed.connect(func(): archive_requested.emit())
	$StartRun.pressed.connect(_depart)
	$Lobby.pressed.connect(func(): manage.emit(_level_index(), false))
	$Rewards.pressed.connect(func(): manage.emit(_level_index(), true))
	$StartRun.pivot_offset = $StartRun.size / 2
	$StartRun.button_down.connect(_press.bind(0.97))
	$StartRun.button_up.connect(_press.bind(1.0))
	for path in Catalog.ROUTES:
		if GameSession.level_paths.has(path):
			_paths.append(path)
			_add_chapter(path, _paths.size() - 1)
	$StartRun.disabled = _paths.is_empty()
	if not _paths.is_empty():
		choose_level(GameSession.selected_level_index)
	visibility_changed.connect(_on_visibility_changed)
	_fit()
	get_viewport().size_changed.connect(_fit)


func _fit() -> void:
	# Keep the artwork and the interaction layer in the same coordinate space.
	var screen := get_viewport_rect().size
	var area := Rect2(Vector2.ZERO, screen)
	if OS.has_feature("mobile"):
		var safe: Rect2 = get_parent().get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
		if area.intersects(safe):
			area = area.intersection(safe)
	var zoom := minf(area.size.x / 720.0, area.size.y / 1280.0)
	scale = Vector2.ONE * zoom
	position = (area.get_center() - Vector2(360, 640) * zoom).round()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-1500, -1500, 3720, 4280), Color("0a1b32"))


func _add_chapter(path: String, index: int) -> void:
	var data: Dictionary = Catalog.ROUTES[path]
	var level = load(path)
	var tile := Button.new()
	tile.name = "Route" + str(index + 1)
	tile.custom_minimum_size = Vector2(140, 152)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.tooltip_text = data.title
	tile.pressed.connect(_choose.bind(index))
	$Chapters.add_child(tile)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = level.enemies[0].sprite
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2(16, 10)
	art.size = Vector2(122, 92)
	tile.add_child(art)
	var label := Label.new()
	label.text = data.short_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 108)
	label.size = Vector2(154, 34)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.lettering(label, 23, UI.TEXT)
	tile.add_child(label)
	tile.draw.connect(_draw_pearls.bind(tile, path))
	_buttons.append(tile)


func _draw_pearls(tile: Button, path: String) -> void:
	var count := int(tile.get_meta(&"pearls", 0))
	var accent: Color = Catalog.ROUTES[path].accent
	for slot in 3:
		var center := Vector2(19 + slot * 19, 18)
		var active := slot < count
		tile.draw_circle(center, 9, Color("071931"), true, -1, true)
		tile.draw_circle(center, 7, UI.GOLD if active else Color("47647b"), true, -1, true)
		tile.draw_circle(center, 5, accent if active else Color("18304a"), true, -1, true)
		if active:
			tile.draw_circle(center - Vector2(2, 2), 2, Color.WHITE, true, -1, true)


func choose_level(level_index: int) -> void:
	if _paths.is_empty():
		return
	var index := _paths.find(GameSession.level_paths[level_index])
	_choose(index if index >= 0 else _current)


func _choose(index: int) -> void:
	if _locked:
		return
	_current = index
	var path := _paths[index]
	var data: Dictionary = Catalog.ROUTES[path]
	var level = load(path)
	var history: Dictionary = GameSession.profile.snapshot().exploration
	var record: Dictionary = history.get(path, {})
	_accent = data.accent
	$Region.text = data.title
	$Weather.text = data.threat
	$Subtitle.text = data.tip
	$Gold.text = "%s G" % GameSession.get_money()
	$Backdrop.texture = level.battle_background_top
	$Boss.texture = level.enemies.back().sprite
	$Weather.add_theme_color_override("font_color", _accent)
	$Brand.add_theme_color_override("font_color", _accent)
	for i in _buttons.size():
		var tile := _buttons[i]
		tile.set_meta(&"pearls", Catalog.pearls(_paths[i], history.get(_paths[i], {})))
		tile.queue_redraw()
		var ink := Color("224864") if index == i else Color("122942")
		var rim := _accent if index == i else Color("28435d")
		tile.add_theme_stylebox_override("normal", UI.panel(ink, rim, 24, 4 if index == i else 2))
		tile.add_theme_stylebox_override("hover", UI.panel(ink.lightened(0.08), _accent, 24, 3))
		tile.add_theme_stylebox_override("pressed", UI.panel(UI.NIGHT, _accent, 24, 4))
		tile.add_theme_stylebox_override("focus", UI.panel(Color.TRANSPARENT, _accent, 24, 3))
		tile.get_child(1).add_theme_color_override("font_color", _accent if index == i else UI.MUTED)
	var count: int = level.enemies.size()
	var ready := 0
	for goal in GameSession.profile.available_goals(count):
		if GameSession.profile.goal_state(path, count, goal) == "ready":
			ready += 1
	$Rewards.text = "탐사 보상  ·  %d" % ready if ready > 0 else "탐사 보상"
	$Rewards.add_theme_color_override("font_color", UI.GOLD if ready > 0 else UI.TEXT)
	var stage_record := "첫 도전"
	$Help.text = "방울을 합쳐 공격하고 웨이브마다 증강을 고르세요"
	if record.get("won", false):
		stage_record = "진주 %d / 3" % Catalog.pearls(path, record)
		$Help.text = Catalog.next_target(path, record)
	elif int(record.get("wave", 0)) > 0:
		stage_record = "최고 %d웨이브" % int(record.wave)
	$Progress.text = "%d웨이브    ·    증강 %d회    ·    %s" % [count, count - 1, stage_record]
	if int(record.get("best_turns", 0)) > 0:
		$Progress.text = "최단 %d턴    ·    최고 %d연쇄    ·    %s" % [record.best_turns, record.get("best_combo", 0), stage_record]
	$Frame.queue_redraw()
	if _bob != null:
		_bob.kill()
	$Boss.position.y = 236.0
	$Boss.modulate.a = 0.92
	_bob = create_tween()
	_bob.tween_property($Boss, "modulate:a", 1.0, 0.18)
	_bob.parallel().tween_property($Boss, "position:y", 220, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_shade() -> void:
	var c := Color("0a1b32")
	for i in 48:
		var t := i / 47.0
		$Shade.draw_rect(Rect2(0, i * 5, 720, 5), Color(c, 0.94 * (1.0 - t)))
		$Shade.draw_rect(Rect2(0, 456 + i * 5, 720, 5), Color(c, t))
	$Shade.draw_rect(Rect2(0, 696, 720, 584), c)
	$Shade.draw_set_transform(Vector2(360, 542), 0, Vector2(1, 0.16))
	$Shade.draw_circle(Vector2.ZERO, 136, Color("07102a55"), true, -1, true)
	$Shade.draw_set_transform(Vector2.ZERO)


func _draw_frame() -> void:
	var frame: Control = $Frame
	frame.draw_style_box(UI.panel(Color("071a30df"), Color("476580"), 24), Rect2(33,33,153,55))
	frame.draw_style_box(UI.panel(Color("0e273ff7"), _accent.darkened(0.35), 30), Rect2(93,597,534,62))
	for x in [120, 600]:
		frame.draw_circle(Vector2(x,628), 5, _accent, true, -1, true)
	for side in [-1, 1]:
		frame.draw_line(Vector2(360 + side * 122,108),Vector2(360 + side * 196,108),_accent,2,true)
		frame.draw_circle(Vector2(360 + side * 112,108), 4, _accent, true, -1, true)


func _level_index() -> int:
	return GameSession.level_paths.find(_paths[_current])


func _depart() -> void:
	if _locked or _paths.is_empty():
		return
	_locked = true
	$StartRun.disabled = true
	depart.emit(_level_index())


func _on_visibility_changed() -> void:
	if visible and not _paths.is_empty():
		_choose(_current)


func unlock_after_error() -> void:
	_locked = false
	$StartRun.disabled = _paths.is_empty()
	$Help.text = "원정을 열지 못했어요. 다시 시도해 주세요."
	$StartRun.grab_focus()


func _press(zoom: float) -> void:
	create_tween().tween_property($StartRun, "scale", Vector2.ONE * zoom, 0.08)
