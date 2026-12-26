extends Control

signal reward_item_requested(page: String, item: String)

var stage_index := 0
const UI = preload("res://scripts/outgame/page_ui.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")

const SHOP_SECTIONS := {"currency": "재화", "chests": "상자", "daily": "일일 상점", "weekly": "주간 상점"}

var shop_section := "currency"
var _shop_header: MarginContainer
var _chest_results: Array[Dictionary] = []
var _chest_name := ""
var _preview := ""
var _page_id := ""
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
		if _page_id == "shop":
			_shop_header = UI.padding(frame, 24, 8)
			var tabs := HBoxContainer.new()
			_shop_header.add_child(tabs)
			for section: String in SHOP_SECTIONS:
				var tab := UI.action(tabs, SHOP_SECTIONS[section], _select_shop_section.bind(section), section == shop_section)
				tab.name = section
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
	if _shop_header != null:
		_shop_header.visible = _preview.is_empty() and _chest_results.is_empty()
	if not _preview.is_empty() and LevelCatalog.developer_tools_enabled():
		_build_preview()
		return
	match _page_id:
		"exploration":
			_build_exploration()
		"shop":
			_build_shop()
		"mail":
			_build_mail()
		"missions":
			_build_missions()
		"patrol":
			_build_patrol()


func _build_exploration() -> void:
	var level := GameSession.get_level_at(stage_index)
	if level == null:
		return
	if level.is_gimmick_test_level:
		UI.heading(_list, level.level_name + " · 자유 연습")
		var practice := UI.card(_list)
		UI.heading(practice, "체력 제한 없이 연습하세요")
		UI.label(practice, "대원과 적의 체력이 줄지 않아요. 이곳에서는 탐사 보상을 받지 않아요.")
		return
	var path := GameSession.level_paths[stage_index]
	var total := level.enemies.size()
	UI.heading(_list, level.level_name + " · 탐사 보상")
	for id in GameSession.profile.available_goals(total):
		var goal: Dictionary = Catalog.EXPLORE[id]
		var tile := UI.card(_list)
		_item_header(tile, goal.name, preload("res://assets/ui/level_select_casual/reward_chest_pond.png"))
		UI.label(tile, _bundle_text(goal.reward))
		var state := GameSession.profile.goal_state(path, total, id)
		var label := "수령 완료" if state == "claimed" else "미달성"
		var take := UI.action(tile, "보상 받기" if state == "ready" else label, _take_goal.bind(path, total, id), state == "ready")
		take.disabled = state != "ready"
	UI.action(_list, "대원 강화", reward_item_requested.emit.bind("training", ""))


func _take_goal(path: String, total: int, id: String) -> void:
	var level := GameSession.get_level_at(stage_index)
	if level == null or level.is_gimmick_test_level or GameSession.level_paths[stage_index] != path:
		return
	_show_receipt(GameSession.profile.claim_goal(path, total, id), "%s 수령 완료" % _bundle_text(Catalog.EXPLORE[id].reward))


func _set_preview(id: String) -> void:
	if not LevelCatalog.developer_tools_enabled():
		return
	_preview = id
	_receipt.hide()
	_render()


func _build_preview() -> void:
	var pack := _preview == "test_pack"
	var tile := UI.card(_list)
	UI.heading(tile, "원정 보급팩 · 모의 구매" if pack else "순찰 보너스 · 모의 광고")
	var reward := Catalog.STARTER_PACK if pack else GameSession.profile.pending_patrol_bonus()
	UI.label(tile, "지급 예정   " + _bundle_text(reward))
	UI.label(tile, "테스트용이며 실제 결제는 발생하지 않습니다." if pack else "완료를 누르면 시청 완료로 처리합니다. 닫으면 추가 보상을 지급하지 않습니다.")
	UI.action(tile, "구매 완료 테스트" if pack else "시청 완료 테스트", _finish_preview, true)
	UI.action(tile, "취소", _set_preview.bind(""))


func _finish_preview() -> void:
	if not LevelCatalog.developer_tools_enabled():
		return
	var id := _preview
	_preview = ""
	if id == "test_pack":
		_take_once(id)
	elif id == "patrol_bonus":
		_take_bonus()


func _select_shop_section(section: String) -> void:
	if section == shop_section:
		return
	shop_section = section
	for tab: Button in _shop_header.get_child(0).get_children():
		UI.skin_button(tab, tab.name == section)
	_receipt.hide()
	_scroll_to_top()
	_render()


func _build_shop() -> void:
	if not _chest_results.is_empty():
		_build_chest_results()
		return
	match shop_section:
		"chests":
			_build_chest_offers()
			UI.action(_list, "장비 지정 구매", reward_item_requested.emit.bind("gear", ""))
		"currency":
			_build_deals()
			if LevelCatalog.developer_tools_enabled():
				var previews := UI.card(_list)
				UI.heading(previews, "보급 상품 미리보기")
				var row := HBoxContainer.new()
				previews.add_child(row)
				UI.action(row, "월간 보급권", _show_monthly_supply)
				UI.action(row, "챕터 달성팩", _show_chapter_pack)
				_build_test_pack()
		"daily", "weekly":
			UI.label(_list, "매일 0시 수량 갱신" if shop_section == "daily" else "매주 월요일 0시 수량 갱신", 20, UI.MUTED)
			_build_deals()


func _show_monthly_supply() -> void:
	var panel := Dialog.show(self, "월간 보급권")
	UI.label(panel, "30일 보급 일정 · 예시", 24, UI.TEAL)
	UI.label(panel, "첫날 보너스   정수 10개")
	UI.label(panel, "매일 보급   골드 5개 · 하루 1회")
	UI.label(panel, "30일 모두 수령할 때   골드 150개와 정수 10개")
	UI.label(panel, "상품 준비 중 · 기간과 보상은 임시 수치입니다.", 20, UI.MUTED)


func _show_chapter_pack() -> void:
	var panel := Dialog.show(self, "챕터 달성팩")
	UI.label(panel, "챕터 첫 클리어 보상 · 예시", 24, UI.TEAL)
	UI.label(panel, "챕터 1   골드 30개")
	UI.label(panel, "챕터 3   골드 60개 · 정수 5개")
	UI.label(panel, "챕터 5   골드 100개 · 정수 10개")
	UI.label(panel, "상품 준비 중 · 챕터별 1회 수령을 기준으로 구성한 임시 보상입니다.", 20, UI.MUTED)


func _build_chest_offers() -> void:
	var crates := GridContainer.new()
	crates.columns = 2
	crates.add_theme_constant_override("h_separation", 12)
	_list.add_child(crates)
	for id: String in Catalog.CHESTS:
		var chest: Dictionary = Catalog.CHESTS[id]
		var tile := UI.card(crates)
		UI.heading(tile, chest.name)
		UI.picture(tile, preload("res://assets/ui/level_select_casual/reward_chest_pond.png"), Vector2(96, 96))
		UI.label(tile, "일반 장비 %d종" % chest.pool.size())
		UI.action(tile, "구성 · 확률 보기", _show_chest_info.bind(id))
		for count: int in chest.prices:
			var can_open: bool = GameSession.profile.can_open_chest(id, count)
			var caption := "%d회 열기 · %d 골드" % [count, chest.prices[count]]
			var button := UI.action(tile, caption, _open_chest.bind(id, count), can_open)
			button.disabled = not can_open


func _show_chest_info(id: String) -> void:
	var chest: Dictionary = Catalog.CHESTS[id]
	var panel := Dialog.show(self, chest.name)
	UI.label(panel, "개봉 1회당 일반 장비 1개를 획득합니다.", 22)
	var candidates: int = chest.pool.size()
	for gear_id: String in chest.pool:
		var gear: Dictionary = Catalog.GEAR[gear_id]
		var line := HBoxContainer.new()
		panel.add_child(line)
		UI.picture(line, gear.icon, Vector2(48, 48))
		UI.label(line, "%s  ·  1/%d (약 %.2f%%)" % [gear.name, candidates, 100.0 / candidates])
	UI.label(panel, "이미 가진 장비가 나오면 장비 1개와 정수 %d개를 함께 받습니다." % chest.duplicate_essence, 20, UI.MUTED)
	if chest.prices.has(10):
		UI.label(panel, "10회 개봉은 같은 확률로 10번 추첨합니다.", 20, UI.MUTED)


func _build_test_pack() -> void:
	var pack := UI.card(_list)
	UI.heading(pack, "원정 보급팩")
	UI.label(pack, _bundle_text(Catalog.STARTER_PACK))
	var bought := GameSession.profile.claimed_once("test_pack")
	UI.action(pack, "지급 완료" if bought else "모의 구매 · 결제 없음", _set_preview.bind("test_pack")).disabled = bought


func _build_deals() -> void:
	for id: String in Catalog.SHOP_DEALS:
		var deal: Dictionary = Catalog.SHOP_DEALS[id]
		if deal.section != shop_section:
			continue
		var tile := UI.card(_list)
		var info := _item_header(tile, deal.name, deal.icon)
		UI.label(info, "획득   " + _bundle_text(deal.reward), 21, UI.TEAL)
		var remaining: int = GameSession.profile.shop_deal_remaining(id)
		if int(deal.limit) > 0:
			UI.label(tile, "남은 수량   %d / %d" % [remaining, deal.limit], 20, UI.MUTED)
		var price := _bundle_text(deal.cost)
		var caption := "무료 · 상품 보기" if price.is_empty() else price + " · 상품 보기"
		if remaining == 0:
			caption = "품절 · 상품 보기"
		UI.action(tile, caption, _show_deal.bind(id), GameSession.profile.can_buy_deal(id))


func _show_deal(id: String) -> void:
	var deal: Dictionary = Catalog.SHOP_DEALS[id]
	var panel := Dialog.show(self, deal.name)
	UI.picture(panel, deal.icon, Vector2(110, 110))
	UI.label(panel, "받는 상품   " + _bundle_text(deal.reward), 24, UI.TEAL)
	var price := _bundle_text(deal.cost)
	UI.label(panel, "가격   " + ("무료" if price.is_empty() else price))
	if deal.cost.has("gold"):
		UI.label(panel, "보유 골드   %d" % GameSession.get_money())
	if deal.cost.has("essence"):
		UI.label(panel, "보유 정수   %d" % GameSession.profile.essence())
	var remaining: int = GameSession.profile.shop_deal_remaining(id)
	if int(deal.limit) > 0:
		var reset := "매일 0시" if deal.section == "daily" else "매주 월요일 0시"
		UI.label(panel, "남은 수량 %d / %d   ·   %s 갱신" % [remaining, deal.limit, reset], 20, UI.MUTED)
	var available: bool = GameSession.profile.can_buy_deal(id)
	var caption := "무료로 받기" if price.is_empty() else price + " · 교환하기"
	if not available:
		caption = "품절" if remaining == 0 else "재화 부족"
	UI.action(panel, caption, _buy_deal.bind(id), available).disabled = not available


func _buy_deal(id: String) -> void:
	if not Dialog.close(self):
		return
	var ok: bool = GameSession.profile.buy_deal(id)
	_show_receipt(ok, _bundle_text(Catalog.SHOP_DEALS[id].reward) + " 획득")


func _open_chest(id: String, count: int) -> void:
	if not _chest_results.is_empty():
		return
	_chest_results = GameSession.profile.open_chest(id, count)
	if _chest_results.is_empty():
		_show_receipt(false, "")
		return
	_chest_name = Catalog.CHESTS[id].name
	_receipt.hide()
	_scroll_to_top()
	_queue_refresh()


func dismiss_shop_detail() -> bool:
	if not _preview.is_empty():
		_set_preview("")
		return true
	if _chest_results.is_empty():
		return false
	_chest_results.clear()
	_scroll_to_top()
	_queue_refresh()
	return true


func _scroll_to_top() -> void:
	var scroll := _list.get_parent().get_parent() as ScrollContainer
	scroll.scroll_vertical = 0


func _build_chest_results() -> void:
	var header := UI.card(_list, Color("#e0f1e5"))
	UI.heading(header, "%s · 개봉 완료" % _chest_name)
	UI.picture(header, preload("res://assets/ui/results/open_reward_chest_pond.png"), Vector2(140, 140))
	UI.label(header, "보상 %d개 지급 완료" % _chest_results.size(), 22, UI.TEAL)
	var grid := GridContainer.new()
	grid.columns = 2 if _chest_results.size() > 1 else 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(grid)
	for drop: Dictionary in _chest_results:
		var gear: Dictionary = Catalog.GEAR[drop.gear]
		var row := UI.card(grid)
		UI.picture(row, gear.icon, Vector2(64, 64))
		UI.heading(row, gear.name)
		var tier_name: String = Catalog.GEAR_TIERS[int(drop.tier) - 1]
		var receipt := "%s · 새 장비 획득" % tier_name
		if drop["duplicate"]:
			receipt = "%s 장비 +1 · 정수 +%d" % [tier_name, drop.essence]
		UI.label(row, receipt, 20, UI.TEAL)
		if _chest_results.size() == 1:
			UI.action(row, "장비 확인", reward_item_requested.emit.bind("gear", str(drop.gear)))
	UI.action(_list, "상점으로 돌아가기", dismiss_shop_detail, true)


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
		UI.action(tile, "편지 열기", _open_letter.bind(mail_id), not was_read)


func _open_letter(mail_id: String) -> void:
	if not GameSession.profile.mail_read(mail_id):
		GameSession.profile.read_mail(mail_id)
	var letter: Dictionary = Catalog.MAIL[mail_id]
	var panel := Dialog.show(self, letter.name)
	UI.label(panel, "보낸 이   " + str(letter.sender), 20, UI.MUTED)
	UI.label(panel, letter.body)
	if letter.reward.is_empty():
		return
	var claimed: bool = GameSession.profile.mail_claimed(mail_id)
	UI.label(panel, "동봉된 선물   " + _bundle_text(letter.reward), 22, UI.TEAL)
	UI.action(panel, "수령 완료" if claimed else "선물 받기", _claim_mail.bind(mail_id), not claimed).disabled = claimed
	if claimed and letter.reward.has("hero"):
		UI.action(panel, "대원 보기", _view_letter_hero.bind(str(letter.reward.hero)))


func _view_letter_hero(id: String) -> void:
	if Dialog.close(self):
		reward_item_requested.emit("heroes", id)


func _claim_mail(mail_id: String) -> void:
	if not Dialog.close(self):
		return
	var ok: bool = GameSession.profile.claim_mail(mail_id)
	_show_receipt(ok, "%s 수령 완료" % _bundle_text(Catalog.MAIL[mail_id].reward))
	if ok:
		_open_letter(mail_id)


func _take_once(id: String) -> void:
	if id == "test_pack" and not LevelCatalog.developer_tools_enabled():
		return
	var reward := Catalog.STARTER_PACK if id == "test_pack" else Catalog.NOVICE_REWARD
	_show_receipt(GameSession.profile.claim_once(id), "%s 지급 완료" % _bundle_text(reward))


func _build_missions() -> void:
	if LevelCatalog.developer_tools_enabled():
		var menu := HBoxContainer.new()
		_list.add_child(menu)
		UI.action(menu, "주간 임무", _show_weekly_missions)
		UI.action(menu, "업적", _show_achievements)
	var novice := UI.card(_list)
	UI.heading(novice, "초보 원정")
	var runs := mini(3, GameSession.profile.finished_runs())
	UI.label(novice, "전투 3회 마치기  %d / 3\n%s" % [runs, _bundle_text(Catalog.NOVICE_REWARD)])
	var received := GameSession.profile.claimed_once("novice")
	UI.action(novice, "수령 완료" if received else "초보 원정 보상 받기", _take_once.bind("novice")).disabled = received or runs < 3
	if received:
		UI.action(novice, "장착하러 가기", reward_item_requested.emit.bind("gear", "pearl_necklace"))
	UI.heading(_list, "일일 임무")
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


func _show_weekly_missions() -> void:
	var panel := Dialog.show(self, "주간 임무")
	UI.label(panel, "이번 주 원정 목표 · 미리보기", 22, UI.TEAL)
	UI.label(panel, "원정에 5회 참가하기\n순찰 보상 3회 수령하기")
	UI.label(panel, "진행도 집계와 보상은 추후 적용됩니다.", 20, UI.MUTED)


func _show_achievements() -> void:
	var panel := Dialog.show(self, "원정대 업적")
	UI.label(panel, "원정 기록   누적 전투 %d회" % GameSession.profile.finished_runs(), 22, UI.TEAL)
	UI.label(panel, "업적 미리보기   첫 출전 · 누적 전투 10회")
	UI.label(panel, "업적 보상은 준비 중입니다.", 20, UI.MUTED)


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
	if LevelCatalog.developer_tools_enabled():
		UI.action(stock, "빠른 순찰", _show_quick_patrol)
		var bonus := GameSession.profile.pending_patrol_bonus()
		if not bonus.is_empty():
			UI.action(stock, "모의 광고 · 추가 " + _bundle_text(bonus), _set_preview.bind("patrol_bonus"))
	_update_patrol()


func _show_quick_patrol() -> void:
	var panel := Dialog.show(self, "빠른 순찰")
	UI.label(panel, "즉시 귀환 · 미리보기", 22, UI.TEAL)
	UI.label(panel, "원정대를 짧은 순찰에 보내 즉시 보급품을 받습니다.")
	UI.label(panel, "소모 재화와 보상량은 조정 중입니다.", 20, UI.MUTED)


func _take_bonus() -> void:
	if not LevelCatalog.developer_tools_enabled():
		return
	var reward := GameSession.profile.pending_patrol_bonus()
	_show_receipt(GameSession.profile.claim_test_patrol_bonus(), "%s 추가 지급" % _bundle_text(reward))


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
	if _page_id == "patrol" and _preview.is_empty():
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
