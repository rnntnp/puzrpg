extends Control

const UI = preload("res://scripts/ui/expedition_style.gd")
const Routes = preload("res://scripts/outgame/expedition_routes.gd")
const Augments = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd")
var source: Node
var _wave := -1
var _turns := 0
var _hint_clock := 0.0
var _burst_tween: Tween
var _tint := UI.MINT
var _simulated := false
var _reaction_at := -1
var _hp_alert := false


func configure(handler: Node) -> void:
	source = handler
	var path := GameSession.current_level_path
	var info: Dictionary = Routes.ROUTES.get(path, {})
	var records: Dictionary = GameSession.profile.snapshot().get("exploration", {})
	var best := int(records.get(path, {}).get("wave", 0))
	var region := str(info.get("title", "원정"))
	_tint = info.get("accent", UI.MINT)
	# This report is ephemeral. Only the existing settlement path writes the save.
	GameSession.set_meta(&"expedition_report", {
		"cards": source.owned, "turns": 0, "cause": "", "best_wave": best, "region": region,
	})
	_simulated = source._show_pond_tools()
	visible = not _simulated
	source.battle.title_label.visible = _simulated
	source.battle.enemy_progress_label.visible = _simulated
	if not _simulated:
		var hp: WaterHealthBar = source.battle.left_bar
		hp.value_label_background.hide()
		hp.value_label.position.y = 15
		hp.value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp.value_label.move_to_front()
		UI.lettering(hp.value_label, 21, Color.WHITE, 5)
	UI.lettering($Route, 30, _tint, 2)
	UI.lettering($Wave, 24, UI.GOLD)
	UI.lettering($Turns, 22, UI.TEXT)
	UI.lettering($Tip, 22, UI.TEXT, 3)
	UI.lettering($First, 24, UI.TEXT)
	UI.lettering($Reaction, 27, UI.GOLD, 6)
	$Route.text = region
	$Reaction.modulate.a = 0.0
	$First.text = "같은 방울을 겨냥하고 손을 떼세요"
	$First.add_theme_stylebox_override("normal", UI.panel(Color("102a43eb"), _tint, 30, 2, 4))
	$First.visible = best == 0 and GameSession.profile.finished_runs() < 2
	$Tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	$Tip.add_theme_font_size_override("font_size", 20)
	$Tip.position = Vector2(182, 69)
	$Tip.size = Vector2(430, 47)
	if not _simulated:
		source.sacrifice_button.position = Vector2(452, 12)
		source.sacrifice_button.custom_minimum_size = Vector2(163, 50)
		UI.button(source.sacrifice_button, 18, false, 19)
	source.merge_game.ball_dropped.connect(_launch)
	source.merge_game.player_merge_registered.connect(_merge)
	source.merge_game.overflow_triggered.connect(_overflow)
	_refresh()
	queue_redraw()


func _launch() -> void:
	_turns += 1
	$First.hide()
	var report: Dictionary = GameSession.get_meta(&"expedition_report", {})
	report["turns"] = _turns
	_refresh()


func _overflow(_damage: int) -> void:
	if not source.player.is_alive():
		set_cause("위험선 초과")
	elif source.active:
		_react("위험선 초과  ·  체력이 줄었어요", Color("ff9d8a"))


func set_cause(reason: String) -> void:
	var report: Dictionary = GameSession.get_meta(&"expedition_report", {})
	report["cause"] = reason


func _merge(_value: int, _level: int) -> void:
	# Run after the handler collected all effects for this merge.
	_merge_feedback.call_deferred()


func _merge_feedback() -> void:
	if not is_instance_valid(source) or not source.active or source.choosing:
		return
	var combo: int = source.turn_merges
	if combo >= 2:
		var suffix := "  ·  돌진 차단!" if source.charge_stopped and is_instance_valid(source.boss_actions) else "  연쇄!"
		_react("%d%s" % [combo, suffix], UI.GOLD)
	elif _turns <= 6 and _wave == 0 and _reaction_at < 0:
		_react("합성 성공  ·  목표를 공격해요", UI.MINT)


func _react(message: String, color: Color) -> void:
	_reaction_at = _turns
	if _burst_tween != null:
		_burst_tween.kill()
	$Reaction.text = message
	$Reaction.add_theme_color_override("font_color", color)
	$Reaction.position.y = 558
	$Reaction.modulate.a = 0.0
	_burst_tween = create_tween()
	_burst_tween.tween_property($Reaction, "modulate:a", 1.0, 0.10)
	_burst_tween.parallel().tween_property($Reaction, "position:y", 526, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_burst_tween.tween_interval(0.37)
	_burst_tween.tween_property($Reaction, "modulate:a", 0.0, 0.22)


func _process(delta: float) -> void:
	if not is_instance_valid(source) or not source.active or not visible:
		return
	_hint_clock -= delta
	if _hint_clock <= 0:
		_hint_clock = 0.12
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(source) or not source.active:
		return
	var wave: int = source.battle.current_enemy_index
	var total: int = source.formation.waves.size()
	if wave != _wave:
		_wave = wave
		$Wave.text = "보스전" if wave == total - 1 else "웨이브  %d / %d" % [wave + 1, total]
		$First.visible = $First.visible and wave == 0
		queue_redraw()
	$Turns.visible = not source.sacrifice_button.visible
	$Turns.text = "%d 턴" % _turns
	var low: bool = source.player.current_health <= source.player.max_health * 0.25
	if low != _hp_alert:
		_hp_alert = low
		queue_redraw()
	var skill = source.battle.player_skill_controller
	var hint: String = source.get_boss_hint()
	if skill.awaiting_skill_target:
		hint = "취약을 적용할 적을 누르세요"
	elif hint.is_empty():
		if _turns < 1:
			hint = "같은 방울 두 개를 합치면 공격!"
		elif _turns < 4 and wave == 0:
			hint = "검 옆 숫자는 공격까지 남은 턴이에요"
		elif source.manual_target:
			hint = "집중 공격 중  ·  다른 적을 눌러 변경"
		elif wave > 0:
			hint = "적을 누르면 집중 공격해요"
		else:
			hint = "한 발로 여러 번 합치면 연쇄 공격!"
	$Tip.text = hint
	$Tip.add_theme_color_override("font_color", UI.GOLD if wave == total - 1 or skill.awaiting_skill_target else UI.TEXT)


func _draw() -> void:
	if not is_instance_valid(source):
		return
	draw_style_box(UI.panel(Color("081c32f8"), Color("456b86"), 26, 2, 4),Rect2(14,9,613,107))
	draw_line(Vector2(34,69), Vector2(608,69), Color("496780"), 1.5,true)
	var count: int = source.formation.waves.size()
	for i in count:
		var center := Vector2(51 + i * 27, 91)
		var c := UI.MINT if i < _wave else (UI.GOLD if i == _wave else Color("54718a"))
		if i+1 < count:
			draw_line(center,center+Vector2(26,0),Color("527089"),2,true)
		draw_circle(center, 8 if i == _wave else 6, c, true,-1,true)
		if i == _wave:
			draw_arc(center,11,0,TAU,32,c,2,true)
	if _hp_alert:
		draw_line(Vector2(34,116), Vector2(275,116),Color("ff8873"),5,true)
