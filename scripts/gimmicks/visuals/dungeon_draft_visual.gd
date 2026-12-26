extends Node2D

signal card_selected(card: int)

const Augments = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd")
const Config = preload("res://scripts/gimmicks/configs/dungeon_draft_config.gd")
const Card = Augments.Card
const DraftScene = preload("res://scenes/dungeon_draft.tscn")
const OptionScene = preload("res://scenes/dungeon_draft_card.tscn")
const Option = preload("res://scripts/gimmicks/visuals/draft_option.gd")
const Pearl = preload("res://scripts/gimmicks/visuals/draft_pearl.gd")
const SlotScene = preload("res://scenes/dungeon_draft_slot.tscn")
const TITLE_FONT = preload("res://assets/fonts/nanum_square_round/NanumSquareRoundEB.ttf")
const MINT := Pearl.MINT
const GOLD := Pearl.GOLD
const RELEASE_GUARD_MSEC := 180

var canvas: CanvasLayer
var root: Control
var modal: ColorRect
var build_label: Label
var effects: Array[Tween] = []
var _sheet: Control
var _progress: Control
var _options: VBoxContainer
var _strip := HBoxContainer.new()
var _slots: Dictionary[int, PanelContainer] = {}
var _available: Array[int] = []
var _cleared := 0
var _total := 1
var _guard_until := 0


func _ready() -> void:
	# Only the input gate needs to process Esc while the wave is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	canvas = DraftScene.instantiate()
	canvas.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(canvas)
	root = canvas.get_node("Root")
	modal = root.get_node("Modal")
	_sheet = modal.get_node("Sheet")
	_progress = _sheet.get_node("Progress")
	_options = _sheet.get_node("Options")
	_progress.draw.connect(_draw_progress)
	_sheet.draw.connect(_draw_ornaments)
	modal.resized.connect(_fit_sheet)
	set_process_input(false)
	# Keep equipment in world UI, below the monster detail sheet (z 300).
	# The choice overlay alone must draw over every battle control.
	_strip.name = "EquippedAugments"
	_strip.top_level = true
	_strip.z_as_relative = false
	_strip.z_index = 135
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.alignment = BoxContainer.ALIGNMENT_END
	_strip.add_theme_constant_override(&"separation", 6)
	_strip.size = Vector2(570, 38)
	add_child(_strip)
	build_label = Label.new()
	build_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_label.add_theme_font_override(&"font", TITLE_FONT)
	build_label.add_theme_font_size_override(&"font_size", 19)
	build_label.add_theme_color_override(&"font_color", GOLD)
	build_label.add_theme_constant_override(&"outline_size", 5)
	_strip.add_child(build_label)
	_strip.resized.connect(_fit_strip)
	root.resized.connect(_fit_strip)
	_fit_strip()


func _fit_strip() -> void:
	var zoom := clampf((root.size.x - 150.0) / maxf(1.0, _strip.size.x), 0.1, 1.0)
	_strip.scale = Vector2.ONE * zoom
	_strip.position = Vector2(125, 466.0 - _strip.size.y * zoom * 0.5)


func _fit_sheet() -> void:
	var space := Rect2(Vector2.ZERO, modal.size)
	if OS.has_feature("mobile"):
		var screen_safe := Rect2(DisplayServer.get_display_safe_area())
		var local_safe := modal.get_screen_transform().affine_inverse() * screen_safe
		if space.intersects(local_safe):
			space = space.intersection(local_safe)
	var zoom := clampf(minf((space.size.x - 48.0) / _sheet.size.x,
		(space.size.y - 40.0) / _sheet.size.y), 0.1, 1.0)
	_sheet.scale = Vector2.ONE * zoom
	_sheet.position = (space.get_center() - _sheet.size * zoom * 0.5).round()


func update_build(ranks: Array[int], lightning_hits: int, tuning: Resource, stacks := 0,
		resolve_active := false) -> void:
	var unique := tuning is Augments
	var descriptions := PackedStringArray()
	for card in range(ranks.size()):
		var rank := ranks[card]
		if rank <= 0:
			if _slots.has(card):
				_slots[card].queue_free()
				_slots.erase(card)
			continue
		var name_text := _name_for(card, rank, unique)
		var charged := false
		if card == (Card.LIGHTNING if unique else 2):
			name_text = "번개 %d/%d" % [lightning_hits, tuning.lightning_hit_interval]
			charged = lightning_hits + 1 >= tuning.lightning_hit_interval
		elif unique and card == Card.BUILDUP:
			name_text = "축적 %d/%d" % [stacks, tuning.max_stacks]
			charged = stacks > 0
		elif unique and card == Card.RESOLVE and resolve_active:
			name_text = "불굴 발동"
			charged = true
		descriptions.append(name_text)
		if not _slots.has(card):
			_add_slot(card, unique)
		var label := _slots[card].get_node("Row/Name") as Label
		if label.text != name_text:
			label.text = name_text
			label.add_theme_color_override(&"font_color", GOLD if charged else Color("e6f6ff"))
	build_label.visible = descriptions.is_empty() and not unique
	build_label.text = "웨이브를 클리어하고 카드를 선택하세요" if descriptions.is_empty() else " · ".join(descriptions)
	_strip.accessibility_name = build_label.text


func _add_slot(card: int, unique: bool) -> void:
	var slot := SlotScene.instantiate() as PanelContainer
	var tint := Pearl.color_for(card, unique)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0b1934eb")
	panel.border_color = Color(tint, 0.73)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(16)
	panel.content_margin_left = 6
	panel.content_margin_right = 10
	panel.anti_aliasing = true
	slot.add_theme_stylebox_override(&"panel", panel)
	slot.get_node("Row/Icon").configure(card, unique, tint)
	_slots[card] = slot
	_strip.add_child(slot)
	var pulse := slot.create_tween()
	pulse.tween_property(panel, "bg_color", tint.darkened(0.48), 0.14)
	pulse.tween_property(panel, "bg_color", Color("0b1934eb"), 0.52)


func _name_for(card: int, rank: int, unique: bool) -> String:
	if unique:
		return Augments.NAMES[card]
	return "%s %d" % [Config.CARD_NAMES[card], rank]


func _category(card: int) -> String:
	if Augments.PREREQUISITES.has(card):
		return "상위  ·  %s 연계" % Augments.NAMES[Augments.PREREQUISITES[card]]
	match card:
		Card.STONE: return "피해 감소"
		Card.HEAL: return "합성 회복"
		Card.SATELLITE: return "추가 투하"
		Card.EVOLUTION_1: return "투하 단계"
		Card.LIGHTNING: return "추가 공격"
		Card.SHOTGUN: return "처치 효과"
		Card.COMBO_2: return "연쇄 공격"
		Card.BUILDUP: return "공격 준비"
		Card.RESOLVE: return "위기 강화"
		Card.CLEANUP: return "즉시 효과"
		Card.REVENGE_1: return "반격"
	return "증강"


func show_choices(cards: Array[int], ranks: Array[int], tuning: Resource, cleared: int,
		total: int, next_hint: String = "") -> void:
	if cards.is_empty():
		return
	var unique := tuning is Augments
	_guard_until = 0
	set_process_input(true)
	_available = cards.duplicate()
	_cleared = cleared
	_total = maxi(total, 1)
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	_sheet.get_node("Wave").text = "웨이브 %d / %d 돌파" % [cleared, total]
	_sheet.get_node("Title").text = "증강 선택" if unique else "카드 선택"
	_sheet.get_node("Hint").text = next_hint if not next_hint.is_empty() else "다음 전투에 가져갈 한 장을 고르세요"
	var owned := PackedStringArray()
	for index in range(ranks.size()):
		if ranks[index] > 0:
			owned.append(_name_for(index, ranks[index], unique))
	_sheet.get_node("OwnedTitle").text = "이번 원정" if owned.is_empty() else ("보유 증강" if unique else "보유 카드")
	_sheet.get_node("Owned").text = "한 장을 고르면 이번 원정에만 적용돼요" if owned.is_empty() else "   ·   ".join(owned)
	for card in cards:
		var option := OptionScene.instantiate() as Option
		var rank := ranks[card] + 1
		var advanced := Augments.PREREQUISITES.has(card) if unique else rank > 1
		var tag := _category(card) if unique else ("강화" if advanced else "신규")
		var title: String = Augments.NAMES[card] if unique else "%s  Lv.%d" % [Config.CARD_NAMES[card], rank]
		_options.add_child(option)
		option.present(card, unique, title, tag, tuning.card_description(card, rank),
			Pearl.color_for(card, unique), advanced, option.get_index())
		option.pressed.connect(_choose.bind(card))
	for option in _options.get_children():
		var index := option.get_index()
		var before := option.get_path_to(_options.get_child(posmod(index - 1, cards.size())))
		var after := option.get_path_to(_options.get_child((index + 1) % cards.size()))
		option.focus_previous = before
		option.focus_next = after
		option.focus_neighbor_top = before
		option.focus_neighbor_bottom = after
	# A second pause owner would release the tree while cards still require it paused.
	canvas.layer = 110
	modal.show()
	_fit_sheet()
	_progress.queue_redraw()
	(_options.get_child(0) as Button).grab_focus()


func _choose(card: int) -> void:
	if not modal.visible or not _available.has(card):
		return
	# Invalidate the offer before synchronous handlers can resume battle.
	_available.clear()
	card_selected.emit(card)


func hide_choices() -> void:
	_available.clear()
	for option in _options.get_children():
		option.release_focus()
	modal.hide()
	canvas.layer = 45
	# Absorb the second tap of a double-tap after the board has resumed.
	_guard_until = Time.get_ticks_msec() + RELEASE_GUARD_MSEC
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if modal.visible:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	if Time.get_ticks_msec() >= _guard_until:
		set_process_input(false)
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()


func _draw_progress() -> void:
	var spacing := minf(53.0, 560.0 / _total)
	for index in range(_total):
		var at := Vector2(320.0 + (index - (_total - 1) * 0.5) * spacing, 20.0)
		if index + 1 < _total:
			_progress.draw_line(at + Vector2(15, 0), at + Vector2(spacing - 15, 0),
				MINT if index + 1 < _cleared else Color("45637a"), 2.5, true)
		var tint := MINT if index < _cleared else Color("829fbb")
		if index == _cleared - 1:
			tint = GOLD
			_progress.draw_circle(at, 17, Color(tint, 0.15), true, -1.0, true)
		_progress.draw_circle(at, 10, Color("152d4c"), true, -1.0, true)
		_progress.draw_circle(at, 10, tint, false, 2.0, true)
		if index < _cleared:
			_progress.draw_circle(at, 6, tint, true, -1.0, true)
			_progress.draw_circle(at - Vector2(2, 2), 2, Color.WHITE, true, -1.0, true)


func _draw_ornaments() -> void:
	for side in [-1, 1]:
		var center := Vector2(320, 130)
		_sheet.draw_line(center + Vector2(142 * side, 0), center + Vector2(246 * side, 0),
			Color(GOLD, 0.53), 2.0, true)
		_sheet.draw_circle(center + Vector2(134 * side, 0), 3, GOLD, true, -1.0, true)
		_sheet.draw_circle(center + Vector2(255 * side, 0), 5, GOLD, false, 1.5, true)
		_sheet.draw_line(Vector2(320 + side * 72, 867), Vector2(320 + side * 210, 867),
			Color(MINT, 0.23), 1.5, true)
		for bubble in [Vector3(272,54,13), Vector3(250,23,6), Vector3(291,84,4),
				Vector3(292,887,15), Vector3(270,857,7), Vector3(290,848,4)]:
			var at := Vector2(320 + side * bubble.x, bubble.y)
			_sheet.draw_circle(at, bubble.z, Color(MINT, 0.08), true, -1.0, true)
			_sheet.draw_circle(at, bubble.z, Color(MINT, 0.34), false, 1.5, true)
			_sheet.draw_arc(at, bubble.z * 0.72, 3.6, 4.7, 12, Color(MINT, 0.68), 2.0, true)

func show_hit(target: Vector2, critical: bool, lightning: int, ricochet: int, blocked: bool) -> void:
	var captions: PackedStringArray = []
	if critical:
		captions.append("CRITICAL!")
	if lightning > 0:
		captions.append("번개 +%d" % lightning)
		_line(PackedVector2Array([target + Vector2(0, -155), target + Vector2(-28, -100), target + Vector2(16, -94), target + Vector2(-15, -40), target]), Color("86ddff"))
	if ricochet > 0:
		captions.append("도탄 +%d" % ricochet)
		_line(PackedVector2Array([target, target + Vector2(70, -72), target + Vector2(95, -10), target + Vector2(20, 20), target]), Color("d1a0ff"))
	if blocked:
		captions.append("갑옷")
	if captions.is_empty():
		return
	var label := Label.new()
	label.text = "\n".join(captions)
	label.position = target + Vector2(-100, -125)
	label.size.x = 200
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color("ffe9a8"))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	root.move_child(label, modal.get_index())
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 50, 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(label.queue_free)
	_track(tween)

func _line(points: PackedVector2Array, color: Color) -> void:
	var line := Line2D.new()
	line.points = points
	line.width = 6.0
	line.default_color = color
	line.antialiased = true
	root.add_child(line)
	root.move_child(line, modal.get_index())
	var tween := root.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.35)
	tween.tween_callback(line.queue_free)
	_track(tween)

func _track(tween: Tween) -> void:
	for index in range(effects.size() - 1, -1, -1):
		if not effects[index].is_valid():
			effects.remove_at(index)
	effects.append(tween)

func _exit_tree() -> void:
	for tween in effects:
		if tween.is_valid():
			tween.kill()
	effects.clear()
