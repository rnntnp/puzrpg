extends Control

signal page_requested(page_id: String)

const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")

const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")

var stage_index := 0
var _page_id := ""
var _hero_id := ""
var _slot_id := ""
var _notice := ""
var _rows: VBoxContainer
var _refresh_pending := false
var _profile


func setup(page_id: String, item := "") -> void:
	_page_id = page_id
	_profile = GameSession.profile
	_hero_id = _profile.selected_hero()
	_slot_id = ""
	if Catalog.HEROES.has(item):
		_hero_id = item
	elif Catalog.GEAR.has(item):
		_slot_id = str(Catalog.GEAR[item].slot)
	_notice = ""
	if _rows == null:
		_rows = UI.body(self)
	if not _profile.changed.is_connected(_request_refresh):
		_profile.changed.connect(_request_refresh)
	_draw_page()
	if page_id == "gear" and Catalog.GEAR.has(item):
		_show_gear(item)


func _request_refresh() -> void:
	if not _refresh_pending:
		_refresh_pending = true
		_draw_page.call_deferred()


func _draw_page() -> void:
	_refresh_pending = false
	if is_queued_for_deletion() or not is_instance_valid(_rows):
		return
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	match _page_id:
		"training":
			_draw_training()
		"heroes":
			_draw_hero()
		"gear":
			_draw_gear()
	if not _notice.is_empty():
		UI.label(_rows, _notice, 21, UI.TEAL)


func _draw_training() -> void:
	UI.heading(_rows, "대원 강화")
	for id: String in Catalog.HEROES:
		var hero: Dictionary = Catalog.HEROES[id]
		var level: int = _profile.hero_level(id)
		var tile := UI.card(_rows)
		var row := HBoxContainer.new()
		tile.add_child(row)
		UI.picture(row, hero.icon, Vector2(72, 72))
		UI.heading(row, hero.name)
		if level == 0:
			UI.label(tile, "대원 획득 후 강화 가능", 21, UI.MUTED)
			continue
		var current: Dictionary = _profile.hero_bonus(id, level)
		if level >= Catalog.MAX_HERO_LEVEL:
			UI.label(tile, "Lv.%d · 최고 레벨   %s" % [level, _stat_line(current)])
			continue
		var after: Dictionary = _profile.hero_bonus(id, level + 1)
		UI.label(tile, "Lv.%d → %d   체력 +%d → +%d   공격 +%d → +%d" % [
			level, level + 1, current.hp, after.hp, current.attack, after.attack])
		var price: int = _profile.upgrade_cost(id).gold
		var available: bool = _profile.can_upgrade(id)
		var caption := "%d 골드 · 강화" % price if available else "%d 골드 필요 · 골드 부족" % price
		var action := UI.action(tile, caption, _train.bind(id), available)
		action.disabled = not available


func _train(id: String) -> void:
	var ok: bool = _profile.upgrade_hero(id)
	_run_action(ok, "%s Lv.%d" % [Catalog.HEROES[id].name, _profile.hero_level(id)])


func _draw_hero() -> void:
	var hero: Dictionary = Catalog.HEROES[_hero_id]
	var owned: bool = _profile.owns_hero(_hero_id)
	var current: bool = _profile.selected_hero() == _hero_id
	var level: int = _profile.hero_level(_hero_id)
	var hero_card := UI.card(_rows)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	hero_card.add_child(header)
	var portrait := UI.action(header, "", _show_hero_ability)
	portrait.icon = hero.icon
	portrait.expand_icon = true
	portrait.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait.custom_minimum_size = Vector2(145, 145)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	portrait.accessibility_name = "%s 능력 상세" % hero.name
	var identity := VBoxContainer.new()
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(identity)
	var status := "미영입"
	if owned:
		status = "출전 중" if current else "대기 중"
	UI.label(identity, status, 20, UI.TEAL)
	UI.heading(identity, hero.name)
	if owned:
		UI.label(identity, "Lv. %d" % level, 25, UI.INK)
	UI.label(hero_card, hero.description, 21, UI.MUTED)
	var info_buttons := _grid(hero_card, 3)
	UI.action(info_buttons, "능력 상세", _show_hero_ability)
	UI.action(info_buttons, "승급", _show_promotion)
	UI.action(info_buttons, "외형", _show_costume)
	var bonus: Dictionary = _profile.hero_bonus(_hero_id, maxi(1, level))
	UI.label(hero_card, "대원 보너스   %s" % _stat_line(bonus), 22)
	if not owned:
		_add_source_button(hero_card, "hero", _hero_id)
	elif current:
		UI.action(hero_card, "캐릭터 강화", _open_page.bind("training"), true)
	else:
		UI.action(hero_card, "출전 대원으로 선택", _select_hero, true)
	UI.heading(_rows, "원정대원")
	var roster := _grid(_rows, 2)
	for id: String in Catalog.HEROES:
		var entry: Dictionary = Catalog.HEROES[id]
		var level_text := "미영입"
		if _profile.owns_hero(id):
			level_text = "Lv. %d" % _profile.hero_level(id)
			if id == _profile.selected_hero():
				level_text += " · 출전 중"
		_choice(roster, "%s\n%s" % [entry.name, level_text], entry.icon, _inspect_hero.bind(id), id == _hero_id)


func _show_hero_ability() -> void:
	var hero: Dictionary = Catalog.HEROES[_hero_id]
	var body := Dialog.show(self, "%s · 능력" % hero.name)
	var level: int = maxi(1, _profile.hero_level(_hero_id))
	UI.heading(body, "Lv.%d 성장 보너스" % level)
	UI.label(body, _stat_line(_profile.hero_bonus(_hero_id, level)))
	if level < Catalog.MAX_HERO_LEVEL:
		UI.label(body, "다음 레벨   %s" % _stat_line(_profile.hero_bonus(_hero_id, level + 1)), 20, UI.MUTED)
	var stage = GameSession.get_level_at(stage_index)
	if stage == null or stage.player_character == null:
		return
	var fighter := Catalog.battle_character(_hero_id, stage.player_character)
	var skill := fighter.player_skill as PlayerSkillData
	UI.heading(body, "이번 스테이지 전투 스킬")
	if skill == null:
		UI.label(body, "이 스테이지에서 사용할 대원 스킬이 없습니다.", 21, UI.MUTED)
	else:
		if skill.icon:
			UI.picture(body, skill.icon, Vector2(70, 70))
		UI.label(body, "%s   ·   필요 게이지 %d" % [skill.display_name, skill.gauge_max])


func _show_promotion() -> void:
	var body := Dialog.show(self, "%s · 승급" % Catalog.HEROES[_hero_id].name)
	UI.heading(body, "1성 → 2성 · 구성 예시")
	var recipe := UI.card(body, UI.CREAM)
	UI.label(recipe, "필요 재료", 20, UI.MUTED)
	UI.heading(recipe, "대원 조각")
	UI.label(recipe, "다음 별 효과   대원의 고유 능력 강화", 21)
	UI.label(body, "승급 조건과 효과는 임시 표기입니다.", 20, UI.MUTED)


func _show_costume() -> void:
	var hero: Dictionary = Catalog.HEROES[_hero_id]
	var body := Dialog.show(self, "%s · 외형" % hero.name)
	UI.picture(body, hero.icon, Vector2(170, 170))
	UI.heading(body, "기본 외형")
	var outfits := UI.card(body, UI.CREAM)
	UI.label(outfits, "추가 의상 · 미리보기", 20, UI.MUTED)
	UI.heading(outfits, "탐사 우비")
	UI.label(outfits, "의상 이미지와 획득 경로는 준비 중입니다.", 20, UI.MUTED)


func _draw_gear() -> void:
	var totals: Dictionary = _profile.loadout_bonus()
	var summary := UI.card(_rows)
	var hero: Dictionary = Catalog.HEROES[_profile.selected_hero()]
	var header := HBoxContainer.new()
	summary.add_child(header)
	UI.picture(header, hero.icon, Vector2(90, 96))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	UI.heading(info, "%s · 출전 장비" % hero.name)
	UI.label(info, "합산 보너스   %s" % _stat_line(totals), 21, UI.TEAL)
	var slots := _grid(summary, Catalog.SLOTS.size())
	for id: String in Catalog.SLOTS:
		var item_id: String = _profile.equipped_gear(id)
		var equipped: Dictionary = Catalog.GEAR.get(item_id, {})
		var caption := "%s\n%s" % [Catalog.SLOTS[id], equipped.get("name", "빈 슬롯")]
		_choice(slots, caption, equipped.get("icon"), _inspect_slot.bind(id), id == _slot_id)
	var inventory_heading := HBoxContainer.new()
	_rows.add_child(inventory_heading)
	UI.heading(inventory_heading, "장비 가방" if _slot_id.is_empty() else "%s 장비" % Catalog.SLOTS[_slot_id])
	if not _slot_id.is_empty():
		UI.action(inventory_heading, "전체 보기", _inspect_slot.bind(""))
	var fusion := UI.action(inventory_heading, "합성", _open_page.bind("gear_fusion"), Catalog.GEAR.keys().any(_has_fusion_recipe))
	fusion.custom_minimum_size.x = 130
	fusion.size_flags_horizontal = Control.SIZE_SHRINK_END
	var inventory := _grid(_rows, 2)
	for id: String in Catalog.GEAR:
		var item: Dictionary = Catalog.GEAR[id]
		if not _slot_id.is_empty() and item.slot != _slot_id:
			continue
		var tier: int = _profile.gear_tier(id)
		var state := "미보유"
		var equipped: bool = _profile.equipped_gear(item.slot) == id
		if tier > 0:
			state = Catalog.GEAR_TIERS[tier - 1]
			if equipped:
				state += " · 장착 중"
			if _has_fusion_recipe(id):
				state += " · 합성 가능"
		_choice(inventory, "%s\n%s" % [item.name, state], item.icon, _show_gear.bind(id), equipped)


func _show_gear(id: String) -> void:
	var item: Dictionary = Catalog.GEAR[id]
	var tier: int = _profile.gear_tier(id)
	var stats := Catalog.gear_stats(id, maxi(1, tier))
	var equipped: String = _profile.equipped_gear(item.slot)
	var body := Dialog.show(self, item.name)
	UI.picture(body, item.icon, Vector2(116, 116))
	var grade: String = Catalog.GEAR_TIERS[maxi(1, tier) - 1]
	UI.heading(body, "%s · %s" % [grade, Catalog.SLOTS[item.slot]])
	UI.label(body, _stat_line(stats), 23, UI.TEAL)
	if tier > 0:
		var counts := PackedStringArray()
		for t in range(1, Catalog.GEAR_TIERS.size() + 1):
			var count: int = _profile.gear_count(id, t)
			if count > 0:
				counts.append("%s %d개" % [Catalog.GEAR_TIERS[t - 1], count])
		UI.label(body, "보유   " + " · ".join(counts), 20, UI.MUTED)
	else:
		UI.label(body, "미보유", 20, UI.MUTED)
	if equipped == id:
		UI.action(body, "장착 중 · 해제", _remove_gear.bind(str(item.slot)))
	else:
		var before := Catalog.gear_stats(equipped, _profile.gear_tier(equipped))
		UI.label(body, "장착 시 변화   최대 체력 %+d · 합성 피해 %+d" % [stats.hp - before.hp, stats.attack - before.attack], 20)
		if tier > 0:
			UI.action(body, "장착하기" if equipped.is_empty() else "교체하기", _equip_gear.bind(id), true)
		else:
			_add_source_button(body, "gear", id)


func _has_fusion_recipe(id: String) -> bool:
	for tier in range(1, Catalog.GEAR_TIERS.size()):
		if _profile.can_fuse_gear(id, tier):
			return true
	return false


func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	return grid


func _choice(parent: Control, caption: String, icon: Texture2D, pressed: Callable, active: bool) -> void:
	var button := UI.action(parent, caption, pressed, active)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 89)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 44)
	button.add_theme_font_size_override("font_size", 20)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _stat_line(stats: Dictionary) -> String:
	return "최대 체력 %+d · 합성 피해 %+d" % [stats.hp, stats.attack]


func _add_source_button(parent: Control, kind: String, id: String) -> void:
	for offer_id: String in Catalog.OFFERS:
		var offer: Dictionary = Catalog.OFFERS[offer_id]
		if offer.reward.get(kind, "") == id:
			if kind == "gear":
				var available: bool = _profile.can_purchase(offer_id)
				var price := int(offer.cost.gold)
				var caption := "%d 골드 · 구매" % price if available else "%d 골드 필요 · 골드 부족" % price
				UI.action(parent, caption, _buy_gear.bind(offer_id), available).disabled = not available
				return
			UI.action(parent, "상점에서 보기", _open_page.bind("shop"))
			return
	for letter: Dictionary in Catalog.MAIL.values():
		if letter.reward.get(kind, "") == id:
			UI.action(parent, "메일함에서 받기", _open_page.bind("mail"))
			return
	UI.label(parent, "미보유", 20, UI.MUTED)


func _inspect_hero(id: String) -> void:
	_hero_id = id
	_notice = ""
	_request_refresh()


func _inspect_slot(id: String) -> void:
	_slot_id = id
	_notice = ""
	_request_refresh()
	if not id.is_empty():
		var equipped: String = _profile.equipped_gear(id)
		if not equipped.is_empty():
			_show_gear(equipped)


func _select_hero() -> void:
	_run_action(_profile.select_hero(_hero_id), "%s 출전 준비 완료" % Catalog.HEROES[_hero_id].name)


func _equip_gear(id: String) -> void:
	Dialog.close(self)
	_run_action(_profile.equip_gear(id), "%s 장착 완료" % Catalog.GEAR[id].name)


func _buy_gear(offer_id: String) -> void:
	var offer: Dictionary = Catalog.OFFERS[offer_id]
	var ok: bool = _profile.purchase(offer_id)
	Dialog.close(self)
	_run_action(ok, "%s 구매 완료" % offer.name)
	if ok:
		_show_gear(str(offer.reward.gear))


func _remove_gear(slot: String) -> void:
	Dialog.close(self)
	_run_action(_profile.unequip_gear(slot), "%s 슬롯의 장비를 해제했습니다." % Catalog.SLOTS[slot])


func _run_action(succeeded: bool, message: String) -> void:
	_notice = message if succeeded else "변경을 저장하지 못했습니다. 다시 시도해 주세요."
	_request_refresh()


func _open_page(id: String) -> void:
	page_requested.emit(id)
