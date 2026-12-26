extends Control

const UI = preload("res://scripts/outgame/page_ui.gd")
const Dialog = preload("res://scripts/outgame/lobby_dialog.gd")
const TRIAL_RULES := [
	"적의 최대 체력이 20% 증가합니다.",
	"적의 최대 체력이 20% 증가하고 투하 제한 시간이 짧아집니다.",
	"앞 단계 효과에 더해 적의 공격력이 20% 증가합니다.",
]

var stage_index := 0
var _chapters: Array[String] = []
var _chapter := 0
var _list: VBoxContainer


func _ready() -> void:
	for path: String in GameSession.LEVEL_CATALOG.campaign_level_paths:
		if path in GameSession.level_paths:
			_chapters.append(path)
	if stage_index >= 0 and stage_index < GameSession.level_paths.size():
		_chapter = maxi(0, _chapters.find(GameSession.level_paths[stage_index]))
	_list = UI.body(self)
	_draw_challenges()


func _draw_challenges() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var daily := UI.card(_list, Color("#e4f2e8"))
	UI.heading(daily, "일일 도전")
	UI.label(daily, "잔물결 훈련 · 오늘의 조건 미리보기", 21, UI.MUTED)
	UI.action(daily, "오늘의 도전 확인", show_daily.bind(self))

	UI.heading(_list, "챕터 시련")
	if _chapters.is_empty():
		UI.label(_list, "등록된 챕터가 없습니다.")
		return
	var path := _chapters[_chapter]
	var level := GameSession.get_level_at(GameSession.level_paths.find(path))
	var cleared := GameSession.profile.goal_state(path, level.enemies.size(), "clear") != "locked"
	var chapter := UI.card(_list)
	var navigator := HBoxContainer.new()
	chapter.add_child(navigator)
	var previous := UI.action(navigator, "이전", _select_chapter.bind(_chapter - 1))
	previous.disabled = _chapter == 0
	var name_label := UI.heading(navigator, level.level_name)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size_flags_stretch_ratio = 3.0
	var next := UI.action(navigator, "다음", _select_chapter.bind(_chapter + 1))
	next.disabled = _chapter == _chapters.size() - 1
	var art: Texture2D = level.level_select_preview if level.level_select_preview else level.battle_background
	if art:
		UI.picture(chapter, art, Vector2(0, 135))
	UI.label(chapter, "챕터 클리어 완료" if cleared else "해당 챕터 클리어 후 시련 개방", 20, UI.MUTED)
	for i in range(TRIAL_RULES.size()):
		var tier := i + 1
		var prerequisite := _trial_condition(tier, cleared)
		var row := UI.card(_list)
		UI.heading(row, "시련 %d단계" % tier)
		UI.label(row, prerequisite, 20, UI.MUTED)
		UI.action(row, "규칙과 보상 보기", _show_trial.bind(level.level_name, tier, prerequisite))


func _select_chapter(index: int) -> void:
	_chapter = clampi(index, 0, _chapters.size() - 1)
	_draw_challenges()


func _trial_condition(tier: int, chapter_cleared: bool) -> String:
	if not chapter_cleared:
		return "잠김 · 해당 챕터 클리어 필요"
	if tier == 1:
		return "챕터 조건 달성 · 시련 전투 준비 중"
	return "잠김 · 시련 %d단계 클리어 필요" % (tier - 1)


func _show_trial(chapter_name: String, tier: int, condition: String) -> void:
	var popup := Dialog.show(self, "%s · 시련 %d단계" % [chapter_name, tier])
	UI.label(popup, condition, 20, UI.MUTED)
	UI.heading(popup, "도전 규칙")
	UI.label(popup, TRIAL_RULES[tier - 1])
	UI.heading(popup, "첫 클리어 보상 예시")
	UI.label(popup, "골드 %d · 정수 %d" % [tier * 10, tier])
	UI.label(popup, "미리보기 · 시련 전투와 보상 지급은 준비 중입니다.", 20, UI.MUTED)


static func show_daily(host: Control) -> void:
	var popup := Dialog.show(host, "일일 도전 · 잔물결 훈련")
	UI.label(popup, "조건 미리보기", 20, UI.MUTED)
	var benefit := UI.card(popup, Color("#e4f2e8"))
	UI.heading(benefit, "유리한 조건")
	UI.label(benefit, "합성 피해가 20% 증가합니다.")
	var hazard := UI.card(popup, Color("#f8eed9"))
	UI.heading(hazard, "불리한 조건")
	UI.label(hazard, "적의 다음 행동까지 필요한 투하 횟수가 1회 감소합니다.")
	UI.action(popup, "보스 처치 보상 보기", _show_daily_rewards.bind(popup))


static func _show_daily_rewards(host: Control) -> void:
	var popup := Dialog.show(host, "일일 도전 · 보상 미리보기")
	for i in range(1, 4):
		var reward := UI.card(popup)
		UI.heading(reward, "보스 %d마리 처치" % i)
		UI.label(reward, "예시 보상 · 골드 %d, 정수 %d" % [i * 10, i])
	UI.label(popup, "미리보기 · 일일 도전 전투와 보상 지급은 준비 중입니다.", 20, UI.MUTED)
	UI.action(popup, "도전 조건으로", Dialog.close.bind(popup))
