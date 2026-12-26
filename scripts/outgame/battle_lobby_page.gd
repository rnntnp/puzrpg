extends Control

signal page_requested(id: String)
signal service_requested(id: String)
signal stage_chosen(index: int)
signal depart_requested

const UI = preload("res://scripts/outgame/page_ui.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")
const Extras = preload("res://scripts/outgame/lobby_extras.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")
const Challenges = preload("res://scripts/outgame/challenges_page.gd")
const Routes = preload("res://scripts/outgame/expedition_routes.gd")
const CHAPTERS_PER_PAGE := 4
const POND := preload("res://assets/ui/level_select_casual/level_select_pond_background.png")
const CHEST := preload("res://assets/ui/level_select_casual/reward_chest_pond.png")

var stage_index := 0
var _more: VBoxContainer
var _patrol: Button
var _rewards: Button
var _mail: Button
var _menu_button: Button


func _ready() -> void:
	var level := GameSession.get_level_at(stage_index)
	if level == null:
		return
	var water := UI.picture(self, POND, Vector2.ZERO)
	water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	water.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var margin := UI.padding(self, 20, 20)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var field := HBoxContainer.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation", 10)
	layout.add_child(field)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 94
	field.add_child(left)
	_menu_button = UI.action(left, "메뉴", _toggle_menu)
	_more = VBoxContainer.new()
	left.add_child(_more)
	UI.action(_more, "설정", Extras.settings.bind(self))
	_mail = UI.action(_more, "우편함", service_requested.emit.bind("mail"))
	UI.action(_more, "공지", Extras.notices.bind(self))
	_more.hide()
	UI.action(left, "가방", Extras.bag.bind(self))
	UI.action(left, "친구", Extras.friends.bind(self))

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	field.add_child(center)
	var chapter := Button.new()
	chapter.accessibility_name = "챕터 선택"
	chapter.custom_minimum_size.y = 320
	chapter.clip_contents = true
	UI.skin_button(chapter)
	chapter.pressed.connect(_open_chapters.bind(stage_index - stage_index % CHAPTERS_PER_PAGE))
	center.add_child(chapter)
	var art: Texture2D = level.battle_background_top if Routes.ROUTES.has(GameSession.level_paths[stage_index]) else level.level_select_preview
	if not art:
		art = level.battle_background_top if level.battle_background_top else level.battle_background
	var poster := UI.picture(chapter, art if art else POND, Vector2.ZERO)
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var hero: Dictionary = Catalog.HEROES[GameSession.profile.selected_hero()]
	var portrait := UI.picture(chapter, hero.icon, Vector2.ZERO)
	portrait.anchor_left = 0.25
	portrait.anchor_right = 0.75
	portrait.anchor_top = 0.15
	portrait.anchor_bottom = 0.8
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", UI.box(Color("#174947ee"), 0))
	chapter.add_child(ribbon)
	ribbon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ribbon.offset_top = -64
	var title := UI.label(ribbon, _caption(level), 24, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.action(center, "챕터 선택", _open_chapters.bind(stage_index - stage_index % CHAPTERS_PER_PAGE))
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 94
	field.add_child(right)
	UI.action(right, "임무", service_requested.emit.bind("missions"))
	UI.action(right, "이벤트", Extras.events.bind(self))

	var panel := UI.card(layout)
	UI.action(panel, "출전 대원   %s  ·  변경" % hero.name, page_requested.emit.bind("heroes"))
	var rewards := HBoxContainer.new()
	panel.add_child(rewards)
	_rewards = UI.action(rewards, "챕터 보상", service_requested.emit.bind("exploration"))
	_patrol = UI.action(rewards, "순찰", service_requested.emit.bind("patrol"))
	_rewards.icon = CHEST
	_patrol.icon = Catalog.PATROL_ICON
	for shortcut: Button in [_rewards, _patrol]:
		shortcut.expand_icon = true
		shortcut.add_theme_constant_override("icon_max_width", 46)
	var launch := HBoxContainer.new()
	layout.add_child(launch)
	UI.action(launch, "일일 도전", Challenges.show_daily.bind(self))
	var unlocked := GameSession.is_level_unlocked(stage_index)
	var start := UI.action(launch, "전투 시작" if unlocked else "잠긴 챕터", depart_requested.emit, unlocked)
	if unlocked and level.is_gimmick_test_level:
		start.text = "연습 시작"
	start.size_flags_stretch_ratio = 1.6
	start.custom_minimum_size.y = 80
	start.disabled = not unlocked
	UI.action(launch, "일일 이벤트", Extras.daily_events.bind(self))
	_update_badges()
	GameSession.profile.changed.connect(_update_badges)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_update_patrol)
	add_child(timer)
	timer.start()


func _toggle_menu() -> void:
	_more.visible = not _more.visible
	_menu_button.text = "메뉴 닫기" if _more.visible else "메뉴"


func dismiss_menu() -> bool:
	if _more == null or not _more.visible:
		return false
	_toggle_menu()
	return true


func _update_patrol() -> void:
	_patrol.text = "순찰 · 수령 가능" if GameSession.profile.patrol_reward().ticks > 0 else "순찰"


func _caption(level: LevelData) -> String:
	if level.is_gimmick_test_level:
		return "%s  ·  자유 연습" % level.level_name.get_slice(". ", 1)
	return Routes.ROUTES.get(level.resource_path, {}).get("title", level.level_name)


func _update_badges() -> void:
	var new_mail := Catalog.MAIL.keys().any(func(id): return not GameSession.profile.mail_claimed(id))
	_mail.text = "우편함 •" if new_mail else "우편함"
	var level := GameSession.get_level_at(stage_index)
	if level.is_gimmick_test_level:
		_rewards.text = "연습 · 보상 없음"
		_rewards.disabled = true
		_update_patrol()
		return
	_rewards.disabled = false
	var total := level.enemies.size()
	var ready := 0
	for id in GameSession.profile.available_goals(total):
		if GameSession.profile.goal_state(GameSession.level_paths[stage_index], total, id) == "ready":
			ready += 1
	_rewards.text = "챕터 보상 · %d개" % ready if ready else "챕터 보상"
	_update_patrol()


func _open_chapters(first: int) -> void:
	var count := GameSession.get_level_count()
	var content := Dialog.show(self, "챕터 선택")
	var end := mini(count, first + CHAPTERS_PER_PAGE)
	for index in range(first, end):
		var level := GameSession.get_level_at(index)
		if level == null:
			continue
		var unlocked := GameSession.is_level_unlocked(index)
		var caption := _caption(level)
		if index == stage_index:
			caption += " · 선택 중"
		elif not unlocked:
			caption += " · 잠김"
		var option := UI.action(content, caption, _choose.bind(index), index == stage_index)
		option.disabled = not unlocked
	var pages := HBoxContainer.new()
	content.add_child(pages)
	UI.action(pages, "이전", _open_chapters.bind(first - CHAPTERS_PER_PAGE)).disabled = first == 0
	var page_number := UI.label(pages, "%d / %d" % [ceili(float(end) / CHAPTERS_PER_PAGE), ceili(float(count) / CHAPTERS_PER_PAGE)])
	page_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.action(pages, "다음", _open_chapters.bind(end)).disabled = end == count


func _choose(index: int) -> void:
	Dialog.close(self)
	stage_chosen.emit(index)
