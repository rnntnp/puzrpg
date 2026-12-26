extends Control
## Battle settlement stays in GameSession. The profile owns all reward transactions.

const Catalog = preload("res://scripts/outgame/catalog.gd")
const Cave = preload("res://scripts/gimmicks/configs/ice_cave_config.gd")
const Bosses = preload("res://scripts/gimmicks/configs/ice_boss_experiment_config.gd")
const Healer = preload("res://scripts/gimmicks/configs/healer_monster_slot.gd")
const Spirit = preload("res://scripts/gimmicks/configs/ice_spirit_slot.gd")
const Augments = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd")
const Pearl = preload("res://scripts/gimmicks/visuals/draft_pearl.gd")
const Routes = preload("res://scripts/outgame/expedition_routes.gd")
const CLOSED_CHEST = preload("res://assets/ui/level_select_casual/reward_chest_pond.png")
const INK := Color("102740")
const MINT := Color("85f2d8")
const GOLD := Color("ffda88")
const CORAL := Color("ffa598")

@export var reward_ready: StyleBoxFlat
@export var reward_ready_tag: StyleBoxFlat
@export var card_normal: StyleBox
@export var card_hover: StyleBoxFlat
@export var card_selected: StyleBoxFlat

@onready var frame: Control = $Frame
@onready var hero: TextureRect = $Frame/Hero
@onready var glints: Control = $Frame/Glints
@onready var stats: Panel = $Frame/Stats
@onready var trail: Control = $Frame/Stats/Trail
@onready var cards: HBoxContainer = $Frame/Stats/Cards
@onready var reason: Label = $Frame/Stats/Advice/Reason
@onready var tip: Label = $Frame/Stats/Advice/Tip
@onready var close_details: Button = $Frame/Stats/Advice/CloseDetails
@onready var rewards: Button = $Frame/Rewards

var _home: Button
var _retry: Button
var _won := false
var _total := 0
var _wave := 0
var _headline := ""
var _plan := ""
var _inspecting: Button
var _pending_claim := false
var _claim_cooldown := 0
var _chest_pulse: Tween


static func applies_to(level: LevelData) -> bool:
	return level != null and level.test_gimmick != null and level.test_gimmick.tuning is Cave


func configure(level: LevelData, portrait: Texture2D, home: Button, retry: Button, number: Callable) -> void:
	var raw: Variant = GameSession.get_meta(&"expedition_report", {})
	var report: Dictionary = raw if raw is Dictionary else {}
	var tuning := level.test_gimmick.tuning as Cave
	_won = GameSession.last_battle_won
	_total = level.enemies.size()
	_wave = clampi(GameSession.last_result_wave, 0, _total)
	_home = home
	_retry = retry
	_style_button(_home, $Frame/HomeSlot, "원정 선택", Color("efffff"))
	_style_button(_retry, $Frame/RetrySlot, "다시하기", INK)
	resized.connect(_fit)
	_fit()

	var region := _field(report, "region")
	if region.is_empty():
		region = level.level_name.get_slice(". ", 1) if ". " in level.level_name else level.level_name
		region = region.trim_suffix(" (로그라이크)")
	$Frame/Region.text = region
	$Frame/Verdict.text = "원정 성공!" if _won else "원정 종료"
	$Frame/Verdict.add_theme_color_override("font_color", GOLD if _won else CORAL)
	$Frame/Halo.self_modulate = GOLD if _won else Color("86d6fe")
	hero.texture = portrait
	# The transparent margins differ between the victory, seated and alternate hero artwork.
	if level.player_character != null:
		if portrait == level.player_character.defeat_sprite:
			hero.position.y -= 14
		elif portrait != level.player_character.victory_sprite:
			hero.position.y += 14
	glints.draw.connect(_draw_glints)
	trail.draw.connect(_draw_trail)
	_show_progress(report)
	$Frame/Stats/Damage.text = number.call(GameSession.last_result_damage_dealt)
	$Frame/Stats/Combo.text = "×%s" % number.call(GameSession.last_result_max_combo)
	var turns: Variant = report.get("turns")
	$Frame/Stats/Turns.text = number.call(turns) if turns is int and turns >= 0 else "—"
	$Frame/Stats/Gold.visible = GameSession.last_result_gold > 0
	$Frame/Stats/Gold/Value.text = "획득 골드 +%s" % number.call(GameSession.last_result_gold)

	var cause := _field(report, "cause")
	_headline = "다음 원정 목표" if _won else "다음 도전 공략"
	if not _won and not cause.is_empty():
		_headline = "패배 원인  ·  %s" % cause
	_plan = _strategy(tuning, cause)
	if report.get("save_failed", false):
		_headline = "기록을 저장하지 못했어요"
		_plan = "저장 공간과 쓰기 권한을 확인하세요.\n이번 기록과 보상은 반영되지 않았어요."
	elif _won and Routes.ROUTES.has(GameSession.last_battle_level_path):
		_show_pearls(report)
	close_details.pressed.connect(_show_plan)
	_show_plan()
	_show_build(report.get("cards"), tuning.augments)
	_show_rewards()
	_animate()


func _unhandled_input(event: InputEvent) -> void:
	if _home == null or _home.disabled or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _inspecting != null:
		_show_plan()
	else:
		_home.pressed.emit()


func _field(report: Dictionary, key: String) -> String:
	var value: Variant = report.get(key)
	return str(value).strip_edges() if value is String or value is StringName else ""


func _style_button(button: Button, slot: Panel, caption: String, ink: Color) -> void:
	button.show()
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "pressed", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, slot.get_theme_stylebox("panel"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink)


func _fit() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var safe := get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
		if area.intersects(safe):
			area = area.intersection(safe)
	var zoom := clampf(minf((area.size.x - 48.0) / frame.size.x, (area.size.y - 40.0) / frame.size.y), 0.1, 1.0)
	frame.scale = Vector2.ONE * zoom
	frame.position = (area.get_center() - frame.size * zoom * 0.5).round()
	# The legacy buttons keep their paths, focus behavior and press animation in BattleResult.
	_place_button(_home, $Frame/HomeSlot, zoom, 31)
	_place_button(_retry, $Frame/RetrySlot, zoom, 35)


func _place_button(button: Button, slot: Control, zoom: float, point_size: int) -> void:
	button.add_theme_font_size_override("font_size", maxi(1, roundi(point_size * zoom)))
	button.position = (frame.position + slot.position * zoom).round()
	button.size = (slot.size * zoom).round()


func _show_progress(report: Dictionary) -> void:
	var suffix := "돌파" if _won else "도달"
	$Frame/Stats/Wave.text = "%d / %d 웨이브 %s" % [_wave, _total, suffix]
	var previous: Variant = report.get("best_wave")
	if not previous is int or previous < 0 or previous > _total:
		return
	var record: Label = $Frame/Stats/Previous
	if previous == 0:
		record.text = "첫 원정"
	elif _wave > previous:
		record.text = "이전 최고 %d  ·  신기록!" % previous
		record.add_theme_color_override("font_color", GOLD)
	else:
		record.text = "이전 최고 %d / %d" % [previous, _total]


func _show_pearls(report: Dictionary) -> void:
	var path := GameSession.last_battle_level_path
	var record: Dictionary = GameSession.profile.snapshot().exploration.get(path, {})
	var total := Routes.pearls(path, record)
	var gained := maxi(0, total - int(report.get("pearls", total)))
	var best := int(record.get("best_turns", 0))
	_headline = "원정 진주  %d / 3" % total
	if gained > 0:
		_headline += "    +%d개 획득!" % gained
	elif best > 0 and best < int(report.get("previous_turns", 0)):
		_headline += "    최단 기록 경신!"
	var pace := int(Routes.ROUTES[path].pace)
	_plan = Routes.next_target(path, record) + "\n승리  ·  %d연쇄  ·  %d턴 이내" % [Routes.CHAIN_TARGET, pace]


func _strategy(tuning: Cave, cause: String) -> String:
	if _won:
		return "작은 방울 옆에 한 단계 큰 방울을 두고\n한 턴에 %d연쇄를 노려 보세요." % maxi(2, GameSession.last_result_max_combo + 1)
	if "위험선" in cause or "보드" in cause:
		return "높이 쌓인 쪽부터 합성하세요.\n서로 다른 방울은 낮은 곳에 모아 두세요."
	if _wave > 0 and _wave == _total:
		if tuning.heal_per_unbroken_ice > 0:
			return "못 깬 얼음마다 보스 HP가 %d 회복돼요.\n빙결 전에 연쇄 합성을 준비해 두세요." % tuning.heal_per_unbroken_ice
		if tuning.interrupt_combo > 0 and "빙결" not in cause and "폭발" not in cause:
			return "돌진을 준비할 때 한 턴에 %d연쇄를 만들면\n보스의 공격을 막을 수 있어요." % tuning.interrupt_combo
		if tuning.ice_boss_source != null and tuning.ice_boss_source.test_gimmick != null:
			var patterns := tuning.ice_boss_source.test_gimmick.tuning as Bosses
			if patterns != null and tuning.ice_boss_index < patterns.bosses.size():
				var pattern := patterns.bosses[tuning.ice_boss_index]
				if pattern.second_freeze != null:
					return "첫 종이 울리고 %d턴 뒤에 또 얼어요.\n두 번째 종 뒤에도 합성할 짝을 남겨 두세요." % pattern.turns_between_freezes
		return "어떤 방울을 합쳐도 모든 얼음이 약해져요.\n폭발 전에 깨면 보스에게 피해를 돌려줘요."
	if _wave > 0 and _wave <= tuning.waves.size():
		var healer: Healer
		for slot in tuning.waves[_wave - 1].slots:
			if slot is Spirit:
				return "냉기 쇠약에 걸리면 받는 피해가 늘어요.\n정령을 눌러 먼저 노리세요."
			if slot is Healer:
				healer = slot
		if healer != null:
			return "치유 몬스터는 동료 HP를 %d씩 회복해요.\n치유 몬스터를 눌러 먼저 노리세요." % healer.heal_amount
		if tuning.waves[_wave - 1].slots.size() > 1:
			return "다음 공격이 빠른 적을 눌러 먼저 노리세요.\n적이 줄면 한 턴에 받는 공격도 줄어요."
	return "같은 단계의 방울을 붙이면 공격해요.\n다음 방울이 떨어질 자리를 남겨 두세요."


func _show_build(raw: Variant, deck: Augments) -> void:
	var picked: Array[int] = []
	if raw is Array or raw is PackedInt32Array:
		for id in raw:
			if id is int and id >= 0 and id < Augments.NAMES.size() and not picked.has(id):
				picked.append(id)
				if picked.size() == 4:
					break
	$Frame/Stats/InspectHint.visible = not picked.is_empty()
	$Frame/Stats/NoCards.visible = picked.is_empty()
	if picked.is_empty():
		$Frame/Stats/NoCards.text = "첫 웨이브를 돌파하면\n세 가지 증강 중 하나를 선택할 수 있어요." if _wave <= 1 else "이번 원정의 증강 기록이 없어요."
		return
	for id in picked:
		var button := Button.new()
		button.name = "Augment%d" % id
		button.custom_minimum_size = Vector2(142, 114)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.toggle_mode = true
		button.add_theme_stylebox_override("normal", card_normal)
		button.add_theme_stylebox_override("hover", card_hover)
		button.add_theme_stylebox_override("pressed", card_selected)
		button.add_theme_stylebox_override("hover_pressed", card_selected)
		cards.add_child(button)
		var emblem := Pearl.new()
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		emblem.position = Vector2(34, 4)
		emblem.size = Vector2(74, 74)
		emblem.configure(id, true, Pearl.color_for(id))
		button.add_child(emblem)
		var caption := Label.new()
		caption.position = Vector2(0, 78)
		caption.size = Vector2(142, 30)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 21)
		caption.text = Augments.NAMES[id]
		button.add_child(caption)
		button.pressed.connect(_inspect.bind(button, id, deck))


func _inspect(button: Button, id: int, deck: Augments) -> void:
	if _inspecting == button:
		_show_plan()
		return
	if _inspecting != null:
		_inspecting.set_pressed_no_signal(false)
	_inspecting = button
	reason.text = Augments.NAMES[id]
	reason.add_theme_color_override("font_color", Pearl.color_for(id))
	tip.text = deck.card_description(id, 1)
	close_details.show()


func _show_plan() -> void:
	if _inspecting != null:
		_inspecting.set_pressed_no_signal(false)
		_inspecting = null
	close_details.hide()
	reason.text = _headline
	reason.add_theme_color_override("font_color", MINT if _won else CORAL)
	tip.text = _plan


func show_navigation_error() -> void:
	_show_plan()
	reason.text = "화면을 열 수 없어요"
	tip.text = "잠시 후 다시 시도해 주세요."


func collect_if_ready() -> bool:
	if Time.get_ticks_msec() < _claim_cooldown:
		return true
	if not _pending_claim:
		return false
	_claim_cooldown = Time.get_ticks_msec() + 700
	if not GameSession.profile.claim_all_ready(GameSession.last_battle_level_path, _total):
		$Frame/Rewards/Title.text = "저장 실패  ·  다시 시도하세요"
		return true
	_pending_claim = false
	$Frame/Rewards/Title.text = "탐사 보상 수령 완료!"
	$Frame/Rewards/Title.add_theme_color_override("font_color", MINT)
	$Frame/Rewards/Action.text = "보상 내역"
	var chest: TextureRect = $Frame/Rewards/Chest
	if _chest_pulse:
		_chest_pulse.kill()
	var pop := create_tween()
	pop.tween_property(chest, "scale", Vector2.ONE * 1.22, 0.14).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(chest, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


func _show_rewards() -> void:
	var pending := 0
	var gold := 0
	var essence := 0
	var next_goal := ""
	for id in GameSession.profile.available_goals(_total):
		match GameSession.profile.goal_state(GameSession.last_battle_level_path, _total, id):
			"ready":
				pending += 1
				var reward: Dictionary = Catalog.EXPLORE[id].reward
				gold += int(reward.get("gold", 0))
				essence += int(reward.get("essence", 0))
			"locked":
				if next_goal.is_empty():
					next_goal = id
	var title: Label = $Frame/Rewards/Title
	var detail: Label = $Frame/Rewards/Detail
	var action: Label = $Frame/Rewards/Action
	var chest: TextureRect = $Frame/Rewards/Chest
	if pending > 0:
		_pending_claim = true
		for state in ["normal", "pressed", "hover", "disabled"]:
			rewards.add_theme_stylebox_override(state, reward_ready)
		title.text = "탐사 보상 %d개 수령 가능" % pending
		title.add_theme_color_override("font_color", GOLD)
		detail.text = "골드 %d  ·  정수 %d" % [gold, essence]
		action.text = "모두 받기"
		action.add_theme_stylebox_override("normal", reward_ready_tag)
		chest.pivot_offset = chest.size * 0.5
		_chest_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_chest_pulse.tween_property(chest, "scale", Vector2.ONE * 1.06, 0.68)
		_chest_pulse.tween_property(chest, "scale", Vector2.ONE, 0.82)
	elif not next_goal.is_empty():
		var goal: Dictionary = Catalog.EXPLORE[next_goal]
		chest.texture = CLOSED_CHEST
		title.text = "목표  ·  %s" % goal.name
		detail.text = "달성 시 골드 %d  ·  정수 %d" % [goal.reward.gold, goal.reward.essence]
		action.text = "목표 보기"
	else:
		title.text = "탐사 보상 수령 완료"
		detail.text = "이 지역의 모든 목표를 달성했어요."
		action.text = "기록 보기"


func _draw_trail() -> void:
	var font := trail.get_theme_default_font()
	var step := (trail.size.x - 64.0) / maxi(1, _total - 1)
	var start := Vector2(32, 42)
	if _total > 1:
		trail.draw_line(start, start + Vector2.RIGHT * step * (_total - 1), Color("35526e"), 6, true)
	if _wave > 1:
		trail.draw_line(start, start + Vector2.RIGHT * step * (_wave - 1), MINT, 6, true)
	for i in range(1, _total + 1):
		var center := start + Vector2.RIGHT * step * (i - 1)
		var edge := Color("7e9bb7")
		if i <= _wave:
			edge = MINT if i < _wave else (GOLD if _won else CORAL)
		var fill := edge if i <= _wave else Color("17334e")
		var ink := INK if i <= _wave else Color("bdcfe5")
		var radius := 25.0 if i == _wave else 20.0
		if i == _wave:
			trail.draw_circle(center, radius + 6, Color(edge, 0.18), true, -1, true)
		trail.draw_circle(center, radius, fill, true, -1, true)
		trail.draw_circle(center, radius, edge, false, 2, true)
		trail.draw_arc(center, radius - 4, 3.72, 4.59, 16, Color(1, 1, 1, 0.5), 2, true)
		var baseline := center + Vector2(-20, (font.get_ascent(24) - font.get_descent(24)) * 0.5)
		trail.draw_string(font, baseline, str(i), HORIZONTAL_ALIGNMENT_CENTER, 40, 24, ink)
		if i == _total:
			var crown := PackedVector2Array()
			for point in [Vector2(-11, -11), Vector2(-6, -5), Vector2(0, -13), Vector2(6, -5), Vector2(11, -11)]:
				crown.append(center + Vector2.UP * radius + point)
			trail.draw_polyline(crown, GOLD, 3, true)


func _draw_glints() -> void:
	var light := GOLD if _won else MINT
	for p in [Vector2(99, 132), Vector2(153, 171), Vector2(168, 95), Vector2(495, 73), Vector2(556, 95), Vector2(528, 157)]:
		var radius := 5.0 + fmod(p.x, 10.0)
		glints.draw_circle(p, radius, Color("a1ecff22"), true, -1, true)
		glints.draw_circle(p, radius, Color("e7ffff77"), false, 1.6, true)
		glints.draw_arc(p, radius * 0.72, 3.48, 4.45, 12, Color("e7ffffbb"), 2, true)
	for p in [Vector2(137, 93), Vector2(183, 144), Vector2(487, 129), Vector2(567, 172)]:
		glints.draw_circle(p, 12, Color(light, 0.14), true, -1, true)
		glints.draw_line(p + Vector2.UP * 10, p + Vector2.DOWN * 10, light, 3, true)
		glints.draw_line(p + Vector2.LEFT * 7, p + Vector2.RIGHT * 7, light, 3, true)
		glints.draw_circle(p, 3.5, Color.WHITE, true, -1, true)


func _animate() -> void:
	var reveal := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	reveal.tween_property(stats, "position:y", stats.position.y, 0.35).from(stats.position.y + 14)
	reveal.tween_property(stats, "modulate:a", 1.0, 0.22).from(0.0)
	reveal.tween_property(hero, "modulate:a", 1.0, 0.2).from(0.0)
	for item in cards.get_children():
		item.modulate.a = 0.60
		reveal.tween_property(item, "modulate:a", 1.0, 0.19).set_delay(0.04 * item.get_index())
	var drift := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(hero, "position:y", hero.position.y - (10 if _won else 4), 1.1)
	drift.parallel().tween_property(glints, "position:y", glints.position.y - 12, 1.1)
	drift.tween_property(hero, "position:y", hero.position.y, 1.1)
	drift.parallel().tween_property(glints, "position:y", glints.position.y, 1.1)
