extends RefCounted

const UI = preload("res://scripts/outgame/page_ui.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")
const Catalog = preload("res://scripts/outgame/catalog.gd")
const Challenges = preload("res://scripts/outgame/challenges_page.gd")


static func profile(parent: Control) -> void:
	var body := UI.body(parent)
	var id := GameSession.profile.selected_hero()
	var hero: Dictionary = Catalog.HEROES[id]
	var card := UI.card(body, Color("#e4f2e8"))
	UI.heading(card, "원정대 프로필")
	UI.picture(card, hero.icon, Vector2(135, 135))
	UI.heading(card, hero.name)
	UI.label(card, "출전 대원 · Lv.%d" % GameSession.profile.hero_level(id))
	var stats: Dictionary = GameSession.profile.loadout_bonus()
	UI.label(card, "출전 보너스   체력 +%d · 합성 피해 +%d" % [stats.hp, stats.attack])
	UI.label(card, "완료한 원정   %d회" % GameSession.profile.finished_runs())
	var row := HBoxContainer.new()
	body.add_child(row)
	UI.action(row, "초상화", _portraits.bind(parent))
	UI.action(row, "테두리", _frames.bind(parent))


static func _portraits(host: Control) -> void:
	var popup := Dialog.show(host, "초상화 미리보기")
	for id: String in Catalog.HEROES:
		var hero: Dictionary = Catalog.HEROES[id]
		var card := UI.card(popup)
		UI.picture(card, hero.icon, Vector2(75, 75))
		var state := "미영입"
		if id == GameSession.profile.selected_hero():
			state = "현재 출전"
		elif GameSession.profile.owns_hero(id):
			state = "보유"
		UI.label(card, "%s · %s" % [hero.name, state])


static func _frames(host: Control) -> void:
	var popup := Dialog.show(host, "테두리 미리보기")
	var portrait: Texture2D = Catalog.HEROES[GameSession.profile.selected_hero()].icon
	for frame_name: String in ["연못 갈대", "햇빛 물결"]:
		var tint := Color("#d8ede2") if frame_name == "연못 갈대" else Color("#f8e6b8")
		var card := UI.card(popup, tint)
		UI.picture(card, portrait, Vector2(80, 80))
		UI.label(card, frame_name)
	UI.label(popup, "테두리 장착은 준비 중입니다.", 20, UI.MUTED)


static func bag(host: Control) -> void:
	var popup := Dialog.show(host, "원정 가방")
	UI.heading(popup, "보유 재화")
	UI.label(popup, "골드 %d   ·   정수 %d" % [GameSession.get_money(), GameSession.profile.essence()])
	UI.heading(popup, "보유 장비")
	for id: String in Catalog.GEAR:
		if not GameSession.profile.owns_gear(id):
			continue
		var gear: Dictionary = Catalog.GEAR[id]
		var card := UI.card(popup)
		var heading := gear.name as String
		if GameSession.profile.equipped_gear(gear.slot) == id:
			heading += " · 장착 중"
		UI.heading(card, heading)
		var amounts := PackedStringArray()
		for tier in range(1, Catalog.GEAR_TIERS.size() + 1):
			var count := GameSession.profile.gear_count(id, tier)
			if count > 0:
				amounts.append("%s %d개" % [Catalog.GEAR_TIERS[tier - 1], count])
		UI.label(card, "   ".join(amounts), 21, UI.TEAL)


static func settings(host: Control) -> void:
	var popup := Dialog.show(host, "설정")
	_volume_control(popup, "배경음", AudioSettings.bgm_volume, AudioSettings.set_bgm_volume)
	_volume_control(popup, "효과음", AudioSettings.sfx_volume, AudioSettings.set_sfx_volume)


static func _volume_control(parent: Control, caption: String, value: float, apply: Callable) -> void:
	var card := UI.card(parent)
	var label := UI.label(card, "%s   %d%%" % [caption, roundi(value * 100)])
	var slider := HSlider.new()
	slider.max_value = 1
	slider.step = 0.05
	slider.value = value
	slider.accessibility_name = caption
	slider.custom_minimum_size.y = 54
	card.add_child(slider)
	slider.value_changed.connect(func(amount: float):
		apply.call(amount)
		label.text = "%s   %d%%" % [caption, roundi(amount * 100)]
	)


static func notices(host: Control) -> void:
	var popup := Dialog.show(host, "공지사항")
	UI.action(popup, "원정대 로비 이용 안내", _detail.bind(popup, "원정대 로비 이용 안내",
		"전투 탭에서 챕터를 고르고 전투를 시작할 수 있습니다. 장비와 진화 탭에서 출전 준비를 마쳐 보세요."))


static func events(host: Control) -> void:
	var popup := Dialog.show(host, "이벤트")
	var event := UI.card(popup, Color("#e4f2e8"))
	UI.heading(event, "연못 탐사 주간")
	UI.label(event, "기간 한정 이벤트 미리보기", 20, UI.MUTED)
	UI.action(event, "탐사 주간 자세히", _detail.bind(popup, "연못 탐사 주간",
		"목표 예시   원정 3회 완료\n보상 예시   골드 30개\n\n개최 일정과 보상 지급은 준비 중입니다."))


static func daily_events(host: Control) -> void:
	var popup := Dialog.show(host, "일일 이벤트")
	var card := UI.card(popup)
	UI.heading(card, "잔물결 훈련")
	UI.label(card, "유리한 조건과 불리한 조건이 함께 적용되는 일일 도전 미리보기")
	UI.action(card, "오늘의 도전 확인", Challenges.show_daily.bind(popup))
	UI.action(popup, "골드 채집 미리보기", _detail.bind(popup, "골드 채집",
		"목표 예시   제한된 투하 횟수 안에 합성 5회 달성\n보상 예시   골드 20개\n\n이벤트 전투와 보상 지급은 준비 중입니다."))


static func energy(host: Control) -> void:
	_detail(host, "행동력 미리보기", "원정 출발에 사용하는 재화입니다. 현재 버전은 행동력을 소모하지 않고 출발할 수 있습니다.")


static func friends(host: Control) -> void:
	var popup := Dialog.show(host, "친구")
	UI.label(popup, "친구 기능 미리보기", 20, UI.MUTED)
	UI.action(popup, "친구 목록", _detail.bind(popup, "친구 목록", "등록된 친구가 없습니다. 친구 등록과 행동력 선물은 준비 중입니다."))
	UI.action(popup, "받은 요청", _detail.bind(popup, "친구 요청", "친구 요청 수신은 준비 중입니다."))


static func _detail(host: Control, title: String, description: String) -> void:
	var popup := Dialog.show(host, title)
	UI.label(popup, description)
