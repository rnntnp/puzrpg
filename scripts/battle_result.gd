class_name BattleResult
extends Control

const OutgameCatalog = preload("res://scripts/outgame/catalog.gd")
const ExpeditionResult = preload("res://scripts/outgame/expedition_result.gd")
const EXPEDITION_SCENE = preload("res://scenes/expedition_result.tscn")

@export_file("*.tscn") var level_select_scene_path := "res://scenes/level_select.tscn"
@export_file("*.tscn") var battle_scene_path := "res://scenes/main.tscn"

@onready var background: TextureRect = $Background
@onready var layered_background: LayeredBattleBackground = $LayeredBackground
@onready var victory_glow_effect: TextureRect = $VictoryGlowEffect
@onready var defeat_top_gradient_effect: TextureRect = $DefeatTopGradientEffect
@onready var character_sprite: TextureRect = $CharacterSprite
@onready var result_label: Label = $HeaderFrame/ResultLabel
@onready var stage_name_label: Label = $StageTitleFrame/StageNameLabel
@onready var reward_panel: Panel = $RewardPanel
@onready var gold_value: Label = $RewardPanel/GoldValue
@onready var max_combo_value: Label = $StatsPanel/MaxComboValue
@onready var damage_value: Label = $StatsPanel/DamageValue
@onready var retry_button: Button = $RetryButton
@onready var level_select_button: Button = $LevelSelectButton

var _button_tweens: Dictionary = {}
var _pressed_buttons: Dictionary = {}
var _character_motion_tween: Tween
var _character_rest_position := Vector2.ZERO
var _expedition: ExpeditionResult
var _leaving := false


func _ready() -> void:
	var battle_won := GameSession.last_battle_won
	var level := GameSession.get_last_battle_level()
	_character_rest_position = character_sprite.position
	character_sprite.pivot_offset = character_sprite.size * 0.5
	_setup_result_button(level_select_button)
	_setup_result_button(retry_button)
	level_select_button.pressed.connect(_on_level_select_button_pressed)
	retry_button.pressed.connect(_on_retry_button_pressed)
	_apply_result_state(battle_won, level)
	if _expedition == null and level != null and not GameSession.developer_autoplay_enabled:
		for id in GameSession.profile.available_goals(level.enemies.size()):
			if GameSession.profile.goal_state(GameSession.last_battle_level_path, level.enemies.size(), id) == "ready":
				var rewards := preload("res://scripts/outgame/page_ui.gd").action(self, "탐사 보상 받기", _open_rewards, true)
				rewards.position = Vector2(92, 1180)
				rewards.size = Vector2(536, 72)
				break
	if GameSession.developer_autoplay_enabled:
		_disable_navigation(true)
		level_select_button.text = "자동 진행 중..."
		_auto_continue()


func _apply_result_state(battle_won: bool, level: LevelData) -> void:
	if level != null:
		var character := OutgameCatalog.battle_character(GameSession.profile.selected_hero(), level.player_character)
		if character != null:
			var pose := character.victory_sprite if battle_won else character.defeat_sprite
			character_sprite.texture = pose if pose != null else character.sprite
		var has_layered_background: bool = (
			level.battle_background_top != null
			and level.battle_background_middle != null
			and level.battle_background_bottom != null
		)
		layered_background.visible = has_layered_background
		background.visible = not has_layered_background
		if has_layered_background:
			layered_background.configure(
				level.battle_background_top,
				level.battle_background_middle,
				level.battle_background_bottom,
				level.battle_background_top_height
			)
		else:
			background.texture = level.battle_background if level.battle_background != null else level.level_select_preview
		if ExpeditionResult.applies_to(level):
			# The scout currently inherits the base hero's poses, but has a distinct battle sprite.
			if character != null and character.sprite != level.player_character.sprite:
				character_sprite.texture = character.sprite
			_show_expedition(level)
			return
		stage_name_label.text = "%s\n도달 웨이브 %d / %d" % [level.level_name, GameSession.last_result_wave, level.enemies.size()]
		stage_name_label.add_theme_font_size_override("font_size", 23)
	victory_glow_effect.visible = battle_won
	defeat_top_gradient_effect.visible = not battle_won
	reward_panel.visible = battle_won
	retry_button.visible = not battle_won
	_play_character_motion(battle_won)
	result_label.text = "스테이지 클리어!" if battle_won else "도전 실패"
	result_label.modulate = Color("#0b3766")
	var gold := GameSession.last_result_gold
	var max_combo := GameSession.last_result_max_combo
	var damage_dealt := GameSession.last_result_damage_dealt
	gold_value.text = _format_number(gold)
	max_combo_value.text = "×%s" % _format_number(max_combo)
	damage_value.text = _format_number(damage_dealt)


func _show_expedition(level: LevelData) -> void:
	for item in [$BackgroundWash, victory_glow_effect, defeat_top_gradient_effect, $HeaderFrame,
			$StageTitleFrame, character_sprite, $StatsPanel, reward_panel]:
		item.hide()
	_expedition = EXPEDITION_SCENE.instantiate() as ExpeditionResult
	add_child(_expedition)
	move_child(_expedition, level_select_button.get_index())
	_expedition.configure(level, character_sprite.texture, level_select_button, retry_button, _format_number)
	_setup_result_button(_expedition.rewards)
	_expedition.rewards.pressed.connect(_open_rewards)


func _play_character_motion(battle_won: bool) -> void:
	if _character_motion_tween != null and _character_motion_tween.is_valid():
		_character_motion_tween.kill()
	character_sprite.position = _character_rest_position
	character_sprite.scale = Vector2.ONE
	_character_motion_tween = create_tween().set_loops()
	if battle_won:
		_character_motion_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_character_motion_tween.tween_property(
			character_sprite, "position:y", _character_rest_position.y - 11.0, 0.75
		)
		_character_motion_tween.tween_property(
			character_sprite, "position:y", _character_rest_position.y + 4.0, 0.75
		)
	else:
		_character_motion_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_character_motion_tween.tween_property(
			character_sprite, "scale", Vector2(1.035, 0.93), 0.42
		)
		_character_motion_tween.tween_property(
			character_sprite, "scale", Vector2.ONE, 0.52
		)
		_character_motion_tween.tween_interval(0.28)


func _format_number(value: int) -> String:
	var digits := str(maxi(0, value))
	var formatted := ""
	for index in digits.length():
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits[index]
	return formatted


func _setup_result_button(button: Button) -> void:
	button.mouse_entered.connect(_on_result_button_mouse_entered.bind(button))
	button.mouse_exited.connect(_on_result_button_mouse_exited.bind(button))
	button.button_down.connect(_on_result_button_down.bind(button))
	button.button_up.connect(_on_result_button_up.bind(button))
	button.focus_entered.connect(_on_result_button_mouse_entered.bind(button))
	button.focus_exited.connect(_on_result_button_focus_exited.bind(button))
	button.resized.connect(_update_button_pivot.bind(button))
	_update_button_pivot.call_deferred(button)


func _update_button_pivot(button: Button) -> void:
	button.pivot_offset = button.size * 0.5


func _on_result_button_mouse_entered(button: Button) -> void:
	if not button.disabled and not _pressed_buttons.get(button.get_instance_id(), false):
		_animate_result_button(button, Vector2.ONE * 1.025, Color(1.06, 1.06, 1.06, 1.0))


func _on_result_button_mouse_exited(button: Button) -> void:
	if not _pressed_buttons.get(button.get_instance_id(), false):
		_animate_result_button(button, Vector2.ONE, Color.WHITE)


func _on_result_button_down(button: Button) -> void:
	if button.disabled:
		return
	_pressed_buttons[button.get_instance_id()] = true
	_animate_result_button(button, Vector2.ONE * 0.97, Color(0.92, 0.92, 0.92, 1.0), 0.06)


func _on_result_button_up(button: Button) -> void:
	_pressed_buttons[button.get_instance_id()] = false
	var hovered := button.is_hovered() and not button.disabled
	_animate_result_button(
		button,
		Vector2.ONE * 1.025 if hovered else Vector2.ONE,
		Color(1.06, 1.06, 1.06, 1.0) if hovered else Color.WHITE
	)


func _on_result_button_focus_exited(button: Button) -> void:
	if not button.is_hovered() and not _pressed_buttons.get(button.get_instance_id(), false):
		_animate_result_button(button, Vector2.ONE, Color.WHITE)


func _animate_result_button(button: Button, target_scale: Vector2, target_color: Color, duration := 0.1) -> void:
	var button_id := button.get_instance_id()
	var old_tween: Tween = _button_tweens.get(button_id)
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", target_scale, duration)
	tween.tween_property(button, "self_modulate", target_color, duration)
	_button_tweens[button_id] = tween


func _open_rewards() -> void:
	_leave_for(level_select_scene_path, true)


func _on_level_select_button_pressed() -> void:
	_leave_for(level_select_scene_path)


func _on_retry_button_pressed() -> void:
	if _leaving:
		return
	if not GameSession.prepare_last_battle_retry():
		if _expedition != null:
			_expedition.show_navigation_error()
		return
	_leave_for(battle_scene_path)


func _disable_navigation(disabled: bool) -> void:
	level_select_button.disabled = disabled
	retry_button.disabled = disabled
	if _expedition != null:
		_expedition.rewards.disabled = disabled


func _leave_for(path: String, rewards := false) -> void:
	if _leaving:
		return
	_leaving = true
	_disable_navigation(true)
	if rewards:
		GameSession.open_result_rewards = true
	elif _expedition != null and path == level_select_scene_path:
		GameSession.set_meta(&"open_result_lobby", true)
	if get_tree().change_scene_to_file(path) != OK:
		if rewards:
			GameSession.open_result_rewards = false
		elif GameSession.has_meta(&"open_result_lobby"):
			GameSession.remove_meta(&"open_result_lobby")
		_leaving = false
		_disable_navigation(false)
		if _expedition != null:
			_expedition.show_navigation_error()


func _auto_continue() -> void:
	await get_tree().create_timer(1.0).timeout
	if is_inside_tree() and GameSession.developer_autoplay_enabled:
		get_tree().change_scene_to_file(level_select_scene_path)
