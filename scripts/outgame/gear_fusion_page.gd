extends Control

const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")

const BAG_PAGE_SIZE := 12

var _gear_id := ""
var _tier := 0
# Inventory stores stacks. Ordinals distinguish physical selections within a stack.
var _copies: Array[int] = []
var _bag_page := 0
var _active_slot := 0
var _message := ""
var _last_gear_id := ""
var _last_tier := 0
var _body: VBoxContainer
var _confirm: Button
var _hint: Label
var _redraw_pending := false


func _ready() -> void:
	_copies.resize(Catalog.GEAR_FUSION_COPIES)
	_clear_slots()
	var frame := VBoxContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll_area := Control.new()
	scroll_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(scroll_area)
	_body = UI.body(scroll_area)
	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 16, UI.EDGE, 2))
	frame.add_child(footer)
	var margin := UI.padding(footer, 24, 10)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	margin.add_child(controls)
	_hint = UI.label(controls, "", 21, UI.MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm = UI.action(controls, "합성하기", _confirm_fusion, true)
	_confirm.name = "ConfirmFusion"
	GameSession.profile.changed.connect(_queue_redraw)
	_redraw()


func _clear_slots() -> void:
	_gear_id = ""
	_tier = 0
	_copies.fill(0)
	_active_slot = 0


func _queue_redraw() -> void:
	if not _redraw_pending:
		_redraw_pending = true
		_redraw.call_deferred()


func _redraw() -> void:
	_redraw_pending = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_reconcile_stock()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_draw_result()
	_draw_slots()
	_draw_inventory()
	var ready := _can_confirm()
	_confirm.disabled = not ready
	_hint.text = _selection_hint()


func _reconcile_stock() -> void:
	if _gear_id.is_empty():
		return
	var count: int = GameSession.profile.gear_count(_gear_id, _tier)
	if _copies[0] > count:
		_clear_slots()
		return
	for i in range(1, _copies.size()):
		if _copies[i] > count:
			_copies[i] = 0
			_active_slot = i


func _draw_result() -> void:
	var card := UI.card(_body, Color("#e0f2e7"))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 22)
	card.add_child(header)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _gear_id.is_empty() and _last_gear_id.is_empty():
		var empty := UI.label(header, "?", 48, UI.TEAL)
		empty.custom_minimum_size = Vector2(84, 84)
		empty.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(details)
		UI.heading(details, "합성 결과")
		UI.label(details, "대상 장비를 고르면 다음 등급의 능력치를 볼 수 있어요.", 20, UI.MUTED)
		return
	var is_receipt := _gear_id.is_empty()
	var result_id := _last_gear_id if is_receipt else _gear_id
	var result_tier := _last_tier if is_receipt else _tier + 1
	var item: Dictionary = Catalog.GEAR[result_id]
	UI.picture(header, item.icon, Vector2(96, 96))
	header.add_child(details)
	var heading := "획득 완료" if is_receipt else "합성 결과"
	UI.label(details, "%s · %s" % [heading, Catalog.GEAR_TIERS[result_tier - 1]], 20, UI.TEAL)
	UI.heading(details, item.name)
	var before := Catalog.gear_stats(result_id, result_tier - 1)
	var after := Catalog.gear_stats(result_id, result_tier)
	UI.label(card, "최대 체력   +%d → +%d     합성 피해   +%d → +%d" % [before.hp, after.hp, before.attack, after.attack], 21)


func _draw_slots() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	for i in _copies.size():
		var caption := "대상 장비" if i == 0 else "재료 %d" % i
		var slot := UI.action(row, caption, _edit_slot.bind(i), _active_slot == i)
		slot.name = "FusionSlot%d" % i
		slot.custom_minimum_size.y = 106
		slot.add_theme_font_size_override("font_size", 19)
		slot.disabled = i > 0 and _copies[0] == 0
		if _copies[i] > 0:
			var item: Dictionary = Catalog.GEAR[_gear_id]
			slot.icon = item.icon
			slot.expand_icon = true
			slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot.add_theme_constant_override("icon_max_width", 44)
			slot.text += "\n%s" % item.name
			slot.accessibility_name = "%s · %s · 선택 해제" % [caption, item.name]
		else:
			slot.text += "\n+" if not slot.disabled else "\n—"


func _draw_inventory() -> void:
	var total := 0
	for id: String in Catalog.GEAR:
		for tier in range(1, Catalog.GEAR_TIERS.size() + 1):
			total += GameSession.profile.gear_count(id, tier)
	var last_page := maxi(0, ceili(float(total) / BAG_PAGE_SIZE) - 1)
	_bag_page = clampi(_bag_page, 0, last_page)
	var header := HBoxContainer.new()
	_body.add_child(header)
	UI.heading(header, "보유 장비 · %d개" % total)
	if last_page > 0:
		var prev := UI.action(header, "이전", _change_page.bind(-1))
		prev.size_flags_horizontal = Control.SIZE_SHRINK_END
		prev.disabled = _bag_page == 0
		var page := UI.label(header, "%d/%d" % [_bag_page + 1, last_page + 1], 19)
		page.size_flags_horizontal = Control.SIZE_SHRINK_END
		var next := UI.action(header, "다음", _change_page.bind(1))
		next.size_flags_horizontal = Control.SIZE_SHRINK_END
		next.disabled = _bag_page == last_page
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	var first_index := _bag_page * BAG_PAGE_SIZE
	var stack_start := 0
	for id: String in Catalog.GEAR:
		for tier in range(1, Catalog.GEAR_TIERS.size() + 1):
			var count: int = GameSession.profile.gear_count(id, tier)
			var start := maxi(0, first_index - stack_start)
			var end := mini(count, first_index + BAG_PAGE_SIZE - stack_start)
			for offset in range(start, end):
				_draw_copy(grid, id, tier, offset + 1)
			stack_start += count
			if stack_start >= first_index + BAG_PAGE_SIZE:
				return


func _change_page(delta: int) -> void:
	_bag_page += delta
	_queue_redraw()


func _draw_copy(grid: GridContainer, id: String, tier: int, copy: int) -> void:
	var item: Dictionary = Catalog.GEAR[id]
	var slot := _copies.find(copy) if _gear_id == id and _tier == tier else -1
	var equipped: bool = copy == 1 and GameSession.profile.equipped_gear(item.slot) == id and GameSession.profile.gear_tier(id) == tier
	var status: String = Catalog.GEAR_TIERS[tier - 1]
	if slot == 0:
		status += " · 대상 선택"
	elif slot > 0:
		status += " · 재료 %d 선택" % slot
	elif equipped:
		status += " · 장착 중"
	elif tier == Catalog.GEAR_TIERS.size():
		status += " · 최고 등급"
	var tile := UI.action(grid, item.name + "\n" + status, _select_copy.bind(id, tier, copy), slot >= 0)
	tile.name = "Stock_%s_%d_%d" % [id, tier, copy]
	tile.accessibility_name = "%s, %s, %d번째" % [item.name, status, copy]
	tile.custom_minimum_size.y = 103
	tile.icon = item.icon
	tile.expand_icon = true
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_theme_constant_override("icon_max_width", 44)
	tile.add_theme_font_size_override("font_size", 18)
	tile.disabled = slot < 0 and not _can_select(id, tier, copy)


func _can_select(id: String, tier: int, copy: int) -> bool:
	if _active_slot < 0 or tier < 1 or tier >= Catalog.GEAR_TIERS.size():
		return false
	if copy < 1 or GameSession.profile.gear_count(id, tier) < copy:
		return false
	return _gear_id.is_empty() or (_gear_id == id and _tier == tier and not _copies.has(copy))


func _edit_slot(i: int) -> void:
	if i == 0:
		_clear_slots()
	elif not _gear_id.is_empty():
		_copies[i] = 0
		_active_slot = i
	_message = ""
	_queue_redraw()


func _select_copy(id: String, tier: int, copy: int) -> void:
	if id == _gear_id and tier == _tier:
		var slot := _copies.find(copy)
		if slot >= 0:
			_edit_slot(slot)
			return
	if not _can_select(id, tier, copy):
		return
	if _active_slot == 0:
		_last_gear_id = ""
		_last_tier = 0
		_gear_id = id
		_tier = tier
	_copies[_active_slot] = copy
	_active_slot = _copies.find(0)
	_message = ""
	_queue_redraw()


func _selection_hint() -> String:
	if not _message.is_empty():
		return _message
	if _gear_id.is_empty():
		return "보유 장비에서 합성할 대상 1개를 선택하세요."
	if _active_slot < 0:
		return "선택한 장비 %d개를 소모합니다. 슬롯을 누르면 선택을 풀 수 있어요." % _copies.size()
	var shortage: int = _copies.size() - GameSession.profile.gear_count(_gear_id, _tier)
	if shortage > 0:
		return "합성에 필요한 %s %s %d개가 부족해요." % [Catalog.GEAR_TIERS[_tier - 1], Catalog.GEAR[_gear_id].name, shortage]
	return "재료 %d에 넣을 %s %s 장비를 선택하세요." % [_active_slot, Catalog.GEAR_TIERS[_tier - 1], Catalog.GEAR[_gear_id].name]


func _can_confirm() -> bool:
	return not _copies.has(0) and GameSession.profile.can_fuse_gear(_gear_id, _tier)


func _confirm_fusion() -> void:
	_reconcile_stock()
	if not _can_confirm():
		_queue_redraw()
		return
	_confirm.disabled = true
	if GameSession.profile.fuse_gear(_gear_id, _tier):
		_last_gear_id = _gear_id
		_last_tier = _tier + 1
		_message = ""
		_clear_slots()
	else:
		_message = "합성을 저장하지 못했어요. 다시 시도해 주세요."
	_queue_redraw()
