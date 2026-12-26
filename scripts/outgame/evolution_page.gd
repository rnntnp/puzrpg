extends Control

const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")

var _buttons: Dictionary[String, Button] = {}
var _selected_id := ""
var _detail: VBoxContainer
var _progress: Label


func _ready() -> void:
	var column := UI.body(self)
	UI.heading(column, "원정대 진화")
	_progress = UI.label(column, "", 21, UI.MUTED)
	var tiers: Array[int] = []
	for node: Dictionary in Catalog.EVOLUTION.values():
		var tier := int(node.tier)
		if tier not in tiers:
			tiers.append(tier)
	tiers.sort()
	tiers.reverse()
	for tier in tiers:
		if tier != tiers.front():
			var link := VSeparator.new()
			link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			link.custom_minimum_size.y = 16
			column.add_child(link)
		var group := UI.card(column, UI.CREAM)
		UI.label(group, "%d단계" % tier, 20, UI.MUTED)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		group.add_child(row)
		for id: String in Catalog.EVOLUTION:
			var node: Dictionary = Catalog.EVOLUTION[id]
			if int(node.tier) != tier:
				continue
			var parent_id := str(node.parent)
			if Catalog.EVOLUTION.has(parent_id) and int(Catalog.EVOLUTION[parent_id].tier) == tier:
				var arrow := UI.label(row, "→", 22, UI.TEAL)
				arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var button := UI.action(row, "", _open_detail.bind(id))
			button.custom_minimum_size.y = 88
			_buttons[id] = button
	GameSession.profile.changed.connect(_refresh)
	GameSession.money_changed.connect(_refresh)
	_refresh()


func _state_text(id: String) -> String:
	var node: Dictionary = Catalog.EVOLUTION[id]
	if GameSession.profile.has_evolution(id):
		return "해금 완료"
	if node.parent != "" and not GameSession.profile.has_evolution(node.parent):
		return "선행 진화 필요"
	return "골드 부족" if GameSession.get_money() < int(node.gold) else "해금 가능"


func _refresh(_balance := 0) -> void:
	var unlocked := 0
	for id: String in _buttons:
		var node: Dictionary = Catalog.EVOLUTION[id]
		var button: Button = _buttons[id]
		var state := _state_text(id)
		if GameSession.profile.has_evolution(id):
			unlocked += 1
		button.text = "%s%s\n%s" % ["특성 · " if node.get("trait", false) else "", node.name, state]
		UI.skin_button(button, state == "해금 가능")
	_progress.text = "공통 특성  %d / %d 해금" % [unlocked, _buttons.size()]
	if is_instance_valid(_detail) and _detail.is_visible_in_tree():
		_render_detail()


func _open_detail(id: String) -> void:
	_selected_id = id
	_detail = Dialog.show(self, str(Catalog.EVOLUTION[id].name))
	_render_detail()


func _render_detail() -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var node: Dictionary = Catalog.EVOLUTION[_selected_id]
	var state := _state_text(_selected_id)
	UI.label(_detail, "%d단계 · %s" % [node.tier, state], 21, UI.TEAL)
	UI.heading(_detail, str(node.effect))
	if not str(node.parent).is_empty():
		UI.label(_detail, "선행 진화   %s" % Catalog.EVOLUTION[node.parent].name, 21)
	if GameSession.profile.has_evolution(_selected_id):
		UI.label(_detail, "원정대 전체에 적용 중", 20, UI.MUTED)
		return
	UI.label(_detail, "필요 골드  %d   ·   보유 골드  %d" % [node.gold, GameSession.get_money()], 21)
	var available := state == "해금 가능"
	UI.action(_detail, "%d 골드 · 해금" % node.gold if available else state, _unlock, available).disabled = not available


func _unlock() -> void:
	if not GameSession.profile.unlock_evolution(_selected_id):
		_render_detail()
		if _state_text(_selected_id) == "해금 가능":
			UI.label(_detail, "저장하지 못했습니다. 다시 시도해 주세요.", 20, UI.MUTED)
