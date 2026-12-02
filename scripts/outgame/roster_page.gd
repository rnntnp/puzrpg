extends Control

signal page_requested(page_id: String)

const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")

var _page_id := ""
var _hero_id := ""
var _slot_id := ""
var _notice := ""
var _rows: VBoxContainer
var _refresh_pending := false
var _profile


func setup(page_id: String) -> void:
	_page_id = page_id
	_profile = GameSession.profile
	_hero_id = _profile.selected_hero()
	_slot_id = str(Catalog.SLOTS.keys().front())
	_notice = ""
	if _rows == null:
		_rows = UI.body(self)
	if not _profile.changed.is_connected(_request_refresh):
		_profile.changed.connect(_request_refresh)
	_draw_page()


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
		"heroes", "training":
			_draw_hero()
		"gear":
			_draw_gear()
	if not _notice.is_empty():
		UI.label(_rows, _notice, 21, UI.TEAL)


func _draw_hero() -> void:
	var hero: Dictionary = Catalog.HEROES[_hero_id]
	var owned: bool = _profile.owns_hero(_hero_id)
	var current: bool = _profile.selected_hero() == _hero_id
	var level: int = _profile.hero_level(_hero_id)
	var hero_card := UI.card(_rows)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	hero_card.add_child(header)
	UI.picture(header, hero.icon, Vector2(150, 145))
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
	if _page_id == "training" and owned:
		_draw_upgrade(hero_card, level)
	else:
		var bonus: Dictionary = _profile.hero_bonus(_hero_id, maxi(1, level))
		UI.label(hero_card, "대원 보너스   %s" % _stat_line(bonus), 22)
		if not owned:
			_add_source_button(hero_card, "hero", _hero_id)
		elif current:
			UI.action(hero_card, "캐릭터 강화", _open_page.bind("training"), true)
		else:
			UI.action(hero_card, "출전 대원으로 선택", _select_hero, true)
	UI.heading(_rows, "강화할 대원" if _page_id == "training" else "원정대원")
	var roster := _grid(_rows, 2)
	for id: String in Catalog.HEROES:
		var entry: Dictionary = Catalog.HEROES[id]
		var level_text := "미영입"
		if _profile.owns_hero(id):
			level_text = "Lv. %d" % _profile.hero_level(id)
			if id == _profile.selected_hero():
				level_text += " · 출전 중"
		_choice(roster, "%s\n%s" % [entry.name, level_text], entry.icon, _inspect_hero.bind(id), id == _hero_id)


func _draw_upgrade(parent: Control, level: int) -> void:
	var current: Dictionary = _profile.hero_bonus(_hero_id, level)
	if level >= Catalog.MAX_HERO_LEVEL:
		UI.label(parent, "최고 레벨   %s" % _stat_line(current), 22)
		return
	var next: Dictionary = _profile.hero_bonus(_hero_id, level + 1)
	UI.heading(parent, "Lv. %d  →  Lv. %d" % [level, level + 1])
	UI.label(parent, "최대 체력 보너스   %+d → %+d\n합성 피해 보너스   %+d → %+d" % [
		current.hp, next.hp, current.attack, next.attack], 23)
	var cost: Dictionary = _profile.upgrade_cost(_hero_id)
	UI.label(parent, "강화 비용   골드 %d · 정수 %d" % [cost.gold, cost.essence], 21, UI.MUTED)
	var can_upgrade: bool = _profile.can_upgrade(_hero_id)
	var upgrade := UI.action(parent, "레벨 올리기" if can_upgrade else "강화 재료 부족", _upgrade_hero, true)
	upgrade.disabled = not can_upgrade


func _draw_gear() -> void:
	var totals: Dictionary = _profile.loadout_bonus()
	var summary := UI.card(_rows)
	var hero: Dictionary = Catalog.HEROES[_profile.selected_hero()]
	UI.heading(summary, "%s · 출전 능력치" % hero.name)
	UI.label(summary, "대원과 장비 보너스   %s" % _stat_line(totals), 22, UI.TEAL)
	var slots := _grid(_rows, 3)
	for id: String in Catalog.SLOTS:
		var item_id: String = _profile.equipped_gear(id)
		var item: Dictionary = Catalog.GEAR.get(item_id, {})
		var caption := "%s\n%s" % [Catalog.SLOTS[id], item.get("name", "빈 슬롯")]
		_choice(slots, caption, item.get("icon"), _inspect_slot.bind(id), id == _slot_id)
	var equipped_id: String = _profile.equipped_gear(_slot_id)
	var equipped: Dictionary = Catalog.GEAR.get(equipped_id, {})
	UI.heading(_rows, "%s 장비" % Catalog.SLOTS[_slot_id])
	for id: String in Catalog.GEAR:
		var item: Dictionary = Catalog.GEAR[id]
		if item.slot != _slot_id:
			continue
		var card := UI.card(_rows)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)
		UI.picture(row, item.icon, Vector2(74, 74))
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		UI.heading(details, item.name)
		UI.label(details, _stat_line(item), 21, UI.TEAL)
		UI.label(card, item.description, 20, UI.MUTED)
		if id == equipped_id:
			UI.action(card, "장착 중 · 해제", _remove_gear)
			continue
		var hp_change: int = item.hp - int(equipped.get("hp", 0))
		var attack_change: int = item.attack - int(equipped.get("attack", 0))
		UI.label(card, "장착 시 변화   최대 체력 %+d · 합성 피해 %+d" % [hp_change, attack_change], 20)
		if _profile.owns_gear(id):
			UI.action(card, "교체하기" if not equipped.is_empty() else "장착하기", _equip_gear.bind(id), true)
		else:
			_add_source_button(card, "gear", id)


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
	for offer: Dictionary in Catalog.OFFERS.values():
		if offer.reward.get(kind, "") == id:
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


func _select_hero() -> void:
	_run_action(_profile.select_hero(_hero_id), "%s 출전 준비 완료" % Catalog.HEROES[_hero_id].name)


func _upgrade_hero() -> void:
	var upgraded: bool = _profile.upgrade_hero(_hero_id)
	_run_action(upgraded, "%s Lv. %d 달성" % [Catalog.HEROES[_hero_id].name, _profile.hero_level(_hero_id)])


func _equip_gear(id: String) -> void:
	_run_action(_profile.equip_gear(id), "%s 장착 완료" % Catalog.GEAR[id].name)


func _remove_gear() -> void:
	_run_action(_profile.unequip_gear(_slot_id), "%s 슬롯의 장비를 해제했습니다." % Catalog.SLOTS[_slot_id])


func _run_action(succeeded: bool, message: String) -> void:
	_notice = message if succeeded else "변경을 저장하지 못했습니다. 다시 시도해 주세요."
	_request_refresh()


func _open_page(id: String) -> void:
	page_requested.emit(id)
