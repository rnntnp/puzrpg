extends Control

const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")

var _page_id := ""
var _open_mail_id := ""
var _day := ""
var _redraw_pending := false
var _status: Label
var _receipt: MarginContainer
var _list: VBoxContainer
var _clock: Timer
var _patrol_time: Label
var _patrol_total: Label
var _patrol_meter: ProgressBar
var _patrol_button: Button


func setup(page_id: String) -> void:
	_page_id = page_id
	_open_mail_id = ""
	if is_node_ready():
		_open_page()


func _ready() -> void:
	if not _page_id.is_empty():
		_open_page()


func _open_page() -> void:
	if _list == null:
		var frame := VBoxContainer.new()
		add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_receipt = MarginContainer.new()
		_receipt.add_theme_constant_override("margin_left", 24)
		_receipt.add_theme_constant_override("margin_right", 24)
		_receipt.add_theme_constant_override("margin_top", 8)
		frame.add_child(_receipt)
		_status = UI.label(_receipt, "", 21, UI.TEAL)
		var scroll_area := Control.new()
		scroll_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.add_child(scroll_area)
		_list = UI.body(scroll_area)
		GameSession.profile.changed.connect(_queue_refresh)
		GameSession.money_changed.connect(_on_money_changed)
		_clock = Timer.new()
		_clock.wait_time = 1.0
		_clock.timeout.connect(_on_clock)
		add_child(_clock)
	_receipt.hide()
	_day = GameSession.profile.day_key()
	if _page_id in ["patrol", "missions", "shop"]:
		_clock.start()
	else:
		_clock.stop()
	_render()


func _on_money_changed(_amount: int) -> void:
	_queue_refresh()


func _queue_refresh() -> void:
	if _redraw_pending:
		return
	_redraw_pending = true
	_render.call_deferred()


func _render() -> void:
	_redraw_pending = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	match _page_id:
		"shop":
			_build_shop()
		"mail":
			_build_mail()
		"missions":
			_build_missions()
		"patrol":
			_build_patrol()


func _build_shop() -> void:
	for offer_id: String in Catalog.OFFERS:
		var offer: Dictionary = Catalog.OFFERS[offer_id]
		var tile := UI.card(_list)
		var detail := _item_header(tile, offer.name, offer.icon)
		UI.label(detail, offer.description, 21, UI.MUTED)
		UI.label(tile, "구성품  %s" % _bundle_text(offer.reward))
		var remaining: int = GameSession.profile.offer_remaining(offer_id)
		var cost_text := _bundle_text(offer.cost)
		var price := cost_text if not cost_text.is_empty() else "무료"
		var can_buy: bool = GameSession.profile.can_purchase(offer_id)
		var already_owned := _owns_unique_reward(offer.reward)
		var action_text := "%s  ·  교환" % price
		if int(offer.daily_limit) > 0 and not already_owned:
			UI.label(tile, "오늘 남은 수량  %d / %d" % [remaining, offer.daily_limit], 19, UI.MUTED)
		if not can_buy:
			if already_owned:
				action_text = "이미 보유 중"
			elif remaining == 0:
				action_text = "오늘 수량 소진"
			else:
				action_text = "%s  ·  재화 부족" % price
		var buy := UI.action(tile, action_text, _purchase.bind(offer_id), can_buy)
		buy.disabled = not can_buy


func _owns_unique_reward(reward: Dictionary) -> bool:
	return (reward.has("gear") and GameSession.profile.owns_gear(reward.gear)) \
		or (reward.has("hero") and GameSession.profile.owns_hero(reward.hero))


func _purchase(offer_id: String) -> void:
	var ok: bool = GameSession.profile.purchase(offer_id)
	_show_receipt(ok, "%s 교환 완료" % Catalog.OFFERS[offer_id].name)


func _build_mail() -> void:
	if Catalog.MAIL.is_empty():
		UI.label(_list, "도착한 우편이 없습니다.", 22, UI.MUTED)
	for mail_id: String in Catalog.MAIL:
		var letter: Dictionary = Catalog.MAIL[mail_id]
		var claimed: bool = GameSession.profile.mail_claimed(mail_id)
		var was_read: bool = GameSession.profile.mail_read(mail_id)
		var tile := UI.card(_list)
		var detail := _item_header(tile, letter.name, letter.icon)
		var state := "수령 완료" if claimed else ("읽음" if was_read else "새 우편")
		UI.label(detail, "%s  ·  %s" % [letter.sender, state], 20, UI.MUTED)
		var opened := _open_mail_id == mail_id
		UI.action(tile, "접기" if opened else "편지 열기", _toggle_letter.bind(mail_id))
		if not opened:
			continue
		UI.label(tile, letter.body)
		if not letter.reward.is_empty():
			UI.label(tile, "동봉된 선물  %s" % _bundle_text(letter.reward), 21, UI.TEAL)
			var take := UI.action(tile, "수령 완료" if claimed else "선물 받기", _claim_mail.bind(mail_id), not claimed)
			take.disabled = claimed


func _toggle_letter(mail_id: String) -> void:
	_open_mail_id = "" if _open_mail_id == mail_id else mail_id
	if not _open_mail_id.is_empty() and not GameSession.profile.mail_read(mail_id):
		GameSession.profile.read_mail(mail_id)
	_queue_refresh()


func _claim_mail(mail_id: String) -> void:
	var ok: bool = GameSession.profile.claim_mail(mail_id)
	_show_receipt(ok, "%s 수령 완료" % _bundle_text(Catalog.MAIL[mail_id].reward))


func _build_missions() -> void:
	var claimed_count := 0
	for mission_id: String in Catalog.MISSIONS:
		if GameSession.profile.mission_claimed(mission_id):
			claimed_count += 1
	UI.label(_list, "보상 수령  %d / %d     ·     매일 0시 갱신" % [claimed_count, Catalog.MISSIONS.size()], 20, UI.MUTED)
	for mission_id: String in Catalog.MISSIONS:
		var mission: Dictionary = Catalog.MISSIONS[mission_id]
		var claimed: bool = GameSession.profile.mission_claimed(mission_id)
		var progress := mini(GameSession.profile.mission_progress(mission_id), int(mission.target))
		var ready := progress >= int(mission.target) and not claimed
		var tile := UI.card(_list)
		var detail := _item_header(tile, mission.name, mission.icon)
		UI.label(detail, "임무 보상  %s" % _bundle_text(mission.reward), 20, UI.TEAL)
		var meter := _add_meter(tile)
		meter.max_value = mission.target
		meter.value = progress
		var caption := "수령 완료" if claimed else ("%d / %d" % [progress, mission.target])
		if ready:
			caption = "임무 보상 받기"
		var take := UI.action(tile, caption, _claim_mission.bind(mission_id), ready)
		take.disabled = not ready


func _claim_mission(mission_id: String) -> void:
	var ok: bool = GameSession.profile.claim_mission(mission_id)
	_show_receipt(ok, "%s 수령 완료" % _bundle_text(Catalog.MISSIONS[mission_id].reward))


func _build_patrol() -> void:
	var tile := UI.card(_list)
	var info := _item_header(tile, "연못 순찰대", Catalog.PATROL_ICON)
	var tick_reward := {"gold": Catalog.PATROL_GOLD_PER_TICK, "essence": Catalog.PATROL_ESSENCE_PER_TICK}
	UI.label(info, "%s마다 %s" % [_duration(Catalog.PATROL_INTERVAL_SECONDS), _bundle_text(tick_reward)], 20, UI.MUTED)
	UI.label(tile, "자리를 비운 동안에도 순찰 보상이 쌓입니다. 최대 %s까지 보관합니다." % _duration(Catalog.PATROL_INTERVAL_SECONDS * Catalog.PATROL_MAX_TICKS))
	_patrol_meter = _add_meter(tile)
	_patrol_time = UI.label(tile, "", 20, UI.MUTED)
	var stock := UI.card(_list)
	UI.heading(stock, "모인 보상")
	_patrol_total = UI.label(stock, "", 26, UI.TEAL)
	_patrol_button = UI.action(stock, "순찰 보상 받기", _claim_patrol, true)
	_update_patrol()


func _update_patrol() -> void:
	var reward: Dictionary = GameSession.profile.patrol_reward()
	var ticks := int(reward.ticks)
	var cap := int(reward.max_ticks)
	var seconds_left := int(reward.seconds_to_next)
	var interval := maxi(1, int(reward.interval_seconds))
	_patrol_meter.max_value = cap
	_patrol_meter.value = ticks if ticks >= cap else ticks + (1.0 - float(seconds_left) / interval)
	var time_text := "보관 한도 도달" if ticks >= cap else "다음 보상까지 %d분 %02d초" % [floori(seconds_left / 60.0), seconds_left % 60]
	_patrol_time.text = "%d / %d회  ·  %s" % [ticks, cap, time_text]
	_patrol_total.text = _bundle_text(reward) if ticks > 0 else "순찰 중"
	_patrol_button.disabled = ticks <= 0


func _claim_patrol() -> void:
	var reward: Dictionary = GameSession.profile.patrol_reward()
	var ok: bool = GameSession.profile.claim_patrol()
	_show_receipt(ok, "%s 수령 완료" % _bundle_text(reward))


func _on_clock() -> void:
	if not is_visible_in_tree():
		return
	if _page_id == "patrol":
		_update_patrol()
	elif _day != GameSession.profile.day_key():
		_day = GameSession.profile.day_key()
		_queue_refresh()


func _bundle_text(bundle: Dictionary) -> String:
	var parts := PackedStringArray()
	for currency_id: String in Catalog.CURRENCY_NAMES:
		var amount := int(bundle.get(currency_id, 0))
		if amount > 0:
			parts.append("%s %d" % [Catalog.CURRENCY_NAMES[currency_id], amount])
	if bundle.has("gear"):
		parts.append(Catalog.GEAR[bundle.gear].name)
	if bundle.has("hero"):
		parts.append(Catalog.HEROES[bundle.hero].name)
	return "  ·  ".join(parts)


func _item_header(parent: VBoxContainer, title: String, icon: Texture2D) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	UI.picture(row, icon, Vector2(76, 76))
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(detail)
	UI.heading(detail, title)
	return detail


func _add_meter(parent: VBoxContainer) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.custom_minimum_size.y = 14
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background", UI.box(Color("#ccdad4"), 7))
	meter.add_theme_stylebox_override("fill", UI.box(UI.TEAL, 7))
	parent.add_child(meter)
	return meter


func _duration(seconds: int) -> String:
	if seconds >= 3600 and seconds % 3600 == 0:
		return "%d시간" % floori(seconds / 3600.0)
	if seconds >= 60 and seconds % 60 == 0:
		return "%d분" % floori(seconds / 60.0)
	return "%d초" % seconds


func _show_receipt(ok: bool, message: String) -> void:
	_status.text = message if ok else "처리하지 못했습니다. 보상과 재화 상태를 확인해 주세요."
	_receipt.show()
	_queue_refresh()
