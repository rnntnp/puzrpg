extends Panel

signal closed
signal depart_requested
signal stage_changed(index: int)

const UI = preload("res://scripts/outgame/page_ui.gd")
const Icon = preload("res://scripts/outgame/lobby_icon.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")
const Roster = preload("res://scripts/outgame/roster_page.gd")
const GearFusion = preload("res://scripts/outgame/gear_fusion_page.gd")
const Services = preload("res://scripts/outgame/services_page.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")
const Extras = preload("res://scripts/outgame/lobby_extras.gd")
const Home = preload("res://scripts/outgame/battle_lobby_page.gd")
const Challenges = preload("res://scripts/outgame/challenges_page.gd")
const TABS := {"shop": "상점", "gear": "장비", "home": "전투", "challenges": "도전", "evolution": "진화"}

var stage_index := 0
var _item_focus := ""
var _shop_section := "currency"
var _page := "home"
var _history: Array[String] = []
var _body: Control
var _gold: Button
var _essence: Button
var _avatar: Button
var _back: Button
var _bar: HBoxContainer


func _ready() -> void:
	add_to_group("outgame_lobby")
	add_theme_stylebox_override("panel", UI.box(UI.CREAM, 0))
	var frame := VBoxContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var header := UI.padding(frame, 18, 12)
	var row := HBoxContainer.new()
	header.add_child(row)
	_avatar = UI.action(row, "프로필", _open_detail.bind("profile"))
	_avatar.icon = Catalog.HEROES[GameSession.profile.selected_hero()].icon
	_avatar.expand_icon = true
	_avatar.add_theme_constant_override("icon_max_width", 42)
	_gold = UI.action(row, "", _open_currency)
	_essence = UI.action(row, "", Extras.bag.bind(self))
	UI.action(row, "행동력", Extras.energy.bind(self))
	_back = UI.action(row, "뒤로", go_back)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	GameSession.money_changed.connect(_update_wallet)
	GameSession.profile.changed.connect(_update_wallet)
	_update_wallet()
	_body = Control.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_body)
	var footer := UI.padding(frame, 10, 10)
	_bar = HBoxContainer.new()
	footer.add_child(_bar)
	_show_page()


func _update_wallet(_amount := 0) -> void:
	_gold.text = "골드 %d" % GameSession.get_money()
	_essence.text = "정수 %d" % GameSession.profile.essence()
	_avatar.icon = Catalog.HEROES[GameSession.profile.selected_hero()].icon


func _open_currency() -> void:
	_shop_section = "currency"
	if _page == "shop":
		_show_page()
	else:
		_open_detail("shop")


func go_back() -> void:
	if Dialog.close(self):
		return
	if _page == "home" and _body.get_child_count() > 0:
		var home := _body.get_child(0) as Home
		if home and home.dismiss_menu():
			return
	if _page == "shop" and _body.get_child_count() > 0:
		var shop := _body.get_child(0) as Services
		if shop and shop.dismiss_shop_detail():
			return
	if not _history.is_empty():
		_page = _history.pop_back()
	elif _page != "home":
		_page = "home"
	else:
		closed.emit()
		return
	_show_page()


func _select_tab(id: String) -> void:
	_item_focus = ""
	if id == "shop":
		_shop_section = "currency"
	_history.clear()
	_page = id
	_show_page()


func show_exploration() -> void:
	_open_service_sheet("exploration")


func _open_reward_item(id: String, item: String) -> void:
	_item_focus = item
	_open_detail(id)


func _open_detail(id: String) -> void:
	if _page == id:
		return
	if _page == "shop":
		var shop := _body.get_child(0) as Services
		_shop_section = shop.shop_section
	_history.append(_page)
	_page = id
	_show_page()


func _show_page() -> void:
	while Dialog.close(self):
		pass
	for parent: Control in [_body, _bar]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_back.text = "나가기" if _page == "home" else "뒤로"
	var active := _history.front() as String if not _history.is_empty() else _page
	for id: String in TABS:
		var tab := UI.action(_bar, "", _select_tab.bind(id), id == active)
		tab.accessibility_name = TABS[id]
		tab.custom_minimum_size.y = 86
		var stack := VBoxContainer.new()
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var ink := Color.WHITE if id == active else UI.INK
		var glyph := Icon.new()
		stack.add_child(glyph)
		glyph.configure({"evolution": "training", "challenges": "missions"}.get(id, id), ink, 32)
		var caption := UI.label(stack, TABS[id], 20, ink)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id == active:
			tab.grab_focus()
	if _page == "home":
		var home := Home.new()
		home.stage_index = stage_index
		home.page_requested.connect(_open_detail)
		home.service_requested.connect(_open_service_sheet)
		home.stage_chosen.connect(_choose_stage)
		home.depart_requested.connect(depart_requested.emit)
		_add_page(home)
	elif _page == "profile":
		Extras.profile(_body)
	elif _page == "challenges":
		var challenges := Challenges.new()
		challenges.stage_index = stage_index
		_add_page(challenges)
	elif _page == "gear_fusion":
		_add_page(GearFusion.new())
	elif _page in ["heroes", "gear", "training"]:
		var layout := VBoxContainer.new()
		_body.add_child(layout)
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if _page == "gear":
			UI.action(UI.padding(layout, 24, 4), "출전 대원 변경", _open_detail.bind("heroes"))
		if _page == "training":
			UI.action(UI.padding(layout, 24, 4), "원정대 진화 · 공통 특성", _open_detail.bind("evolution"))
		var roster := Roster.new()
		roster.size_flags_vertical = Control.SIZE_EXPAND_FILL
		layout.add_child(roster)
		roster.page_requested.connect(_open_detail)
		roster.stage_index = stage_index
		roster.setup(_page, _item_focus)
		_item_focus = ""
	else:
		if _page == "evolution":
			var tree := preload("res://scripts/outgame/evolution_page.gd").new()
			_body.add_child(tree)
			tree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			return
		var service := Services.new()
		service.shop_section = _shop_section
		_body.add_child(service)
		service.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		service.stage_index = stage_index
		service.reward_item_requested.connect(_open_reward_item)
		service.setup(_page)


func _add_page(page: Control) -> void:
	_body.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _choose_stage(index: int) -> void:
	if not GameSession.is_level_unlocked(index):
		return
	stage_index = index
	stage_changed.emit(index)
	_show_page()


func _open_service_sheet(id: String) -> void:
	var titles := {"patrol": "순찰", "exploration": "챕터 보상", "missions": "임무 센터", "mail": "우편함"}
	var content := Dialog.show(self, titles[id])
	var service := Services.new()
	service.stage_index = stage_index
	service.custom_minimum_size.y = clampf(size.y * 0.56, 220.0, 650.0)
	content.add_child(service)
	service.reward_item_requested.connect(_open_reward_item)
	service.setup(id)
