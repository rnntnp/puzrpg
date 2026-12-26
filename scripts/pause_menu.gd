class_name PauseMenu
extends CanvasLayer

const UI = preload("res://scripts/ui/expedition_style.gd")
const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const SFX_PREVIEW_STREAM: AudioStream = preload("res://assets/audio/sfx/ui_click_003.ogg")
const RESUME_GUARD_MS := 160
const PREVIEW_INTERVAL_MS := 100

@onready var pause_button: Button = $PauseButton
@onready var pause_face: Panel = $PauseButton/Face
@onready var menu_overlay: Control = $MenuOverlay
@onready var menu_panel: PanelContainer = $MenuOverlay/MenuPanel
@onready var close_button: Button = $MenuOverlay/CloseButton
@onready var resume_button: Button = $MenuOverlay/MenuPanel/Margin/Content/ResumeButton
@onready var exit_button: Button = $MenuOverlay/MenuPanel/Margin/Content/ExitButton
@onready var bgm_slider: HSlider = $MenuOverlay/MenuPanel/Margin/Content/BgmRow/BgmSlider
@onready var bgm_value: Label = $MenuOverlay/MenuPanel/Margin/Content/BgmRow/BgmValue
@onready var sfx_slider: HSlider = $MenuOverlay/MenuPanel/Margin/Content/SfxRow/SfxSlider
@onready var sfx_value: Label = $MenuOverlay/MenuPanel/Margin/Content/SfxRow/SfxValue
@onready var confirmation_overlay: Control = $MenuOverlay/ConfirmationOverlay
@onready var confirm_panel: PanelContainer = $MenuOverlay/ConfirmationOverlay/ConfirmPanel
@onready var exit_cancel_button: Button = $MenuOverlay/ConfirmationOverlay/ConfirmPanel/Margin/Content/Buttons/CancelButton
@onready var exit_confirm_button: Button = $MenuOverlay/ConfirmationOverlay/ConfirmPanel/Margin/Content/Buttons/ConfirmButton

var exit_button_tween: Tween
var exit_button_is_pressed := false
var sfx_preview_player: AudioStreamPlayer
var _next_preview_ms := 0
var _resume_guard_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	UI.button(resume_button, 35, true)
	UI.button(close_button, 30, false, 44)
	UI.button(exit_cancel_button, 30, true)
	for button: Button in [exit_button, exit_confirm_button]:
		UI.button(button, 30)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color("ffb4ad"))
	pause_face.pivot_offset = pause_face.size * 0.5
	pause_button.button_down.connect(_set_pause_pressed.bind(true))
	pause_button.button_up.connect(_set_pause_pressed.bind(false))
	menu_overlay.resized.connect(_fit_controls)
	_fit_controls.call_deferred()
	sfx_preview_player = AudioStreamPlayer.new()
	sfx_preview_player.name = "SfxVolumePreview"
	sfx_preview_player.process_mode = Node.PROCESS_MODE_ALWAYS
	sfx_preview_player.stream = SFX_PREVIEW_STREAM
	sfx_preview_player.bus = &"SFX"
	sfx_preview_player.volume_db = -4.0
	add_child(sfx_preview_player)
	pause_button.pressed.connect(_open_menu)
	close_button.pressed.connect(_close_menu)
	resume_button.pressed.connect(_close_menu.bind(true))
	exit_button.pressed.connect(_show_exit_confirmation)
	exit_button.mouse_entered.connect(_on_exit_button_mouse_entered)
	exit_button.mouse_exited.connect(_on_exit_button_mouse_exited)
	exit_button.button_down.connect(_on_exit_button_down)
	exit_button.button_up.connect(_on_exit_button_up)
	exit_button.resized.connect(_setup_exit_button_pivot)
	_setup_exit_button_pivot.call_deferred()
	exit_cancel_button.pressed.connect(_hide_exit_confirmation)
	exit_confirm_button.pressed.connect(_exit_to_level_select)
	bgm_slider.value = AudioSettings.bgm_volume * 100.0
	sfx_slider.value = AudioSettings.sfx_volume * 100.0
	bgm_slider.value_changed.connect(_on_bgm_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	_update_volume_labels()


func _fit_controls() -> void:
	var area := Rect2(Vector2.ZERO, menu_overlay.size)
	if OS.has_feature("mobile"):
		var safe := menu_overlay.get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
		if area.intersects(safe):
			area = area.intersection(safe)
	pause_button.position = Vector2(area.end.x - pause_button.size.x, area.position.y)
	for panel: Control in [menu_panel, confirm_panel]:
		var zoom := clampf(minf((area.size.x - 36.0) / panel.size.x,
			(area.size.y - 36.0) / panel.size.y), 0.1, 1.0)
		panel.scale = Vector2.ONE * zoom
		panel.position = (area.get_center() - panel.size * zoom * 0.5).round()
	close_button.scale = menu_panel.scale
	close_button.position = menu_panel.position + Vector2(
		menu_panel.size.x - close_button.size.x - 18.0, 18.0) * menu_panel.scale


func _set_pause_pressed(down: bool) -> void:
	# Shrink the visible icon only. The touch target stays the same size.
	pause_face.scale = Vector2.ONE * (0.9 if down else 1.0)
	pause_face.modulate = Color("ffe8cc") if down else Color.WHITE


func _input(event: InputEvent) -> void:
	# Swallow a repeated press on Continue only. A fresh aim outside it,
	# closing with Esc, or releasing a different touch must remain immediate.
	if Time.get_ticks_msec() >= _resume_guard_until or get_tree().paused:
		set_process_input(false)
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed and resume_button.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if confirmation_overlay.visible:
		_hide_exit_confirmation()
	elif menu_overlay.visible:
		_close_menu()
	else:
		_open_menu()


func _open_menu() -> void:
	if menu_overlay.visible or get_tree().paused:
		return
	set_process_input(false)
	pause_button.hide()
	menu_overlay.visible = true
	confirmation_overlay.visible = false
	get_tree().paused = true
	_fit_controls()
	resume_button.grab_focus()


func _close_menu(from_continue := false) -> void:
	if not menu_overlay.visible or confirmation_overlay.visible:
		return
	if from_continue:
		_resume_guard_until = Time.get_ticks_msec() + RESUME_GUARD_MS
	set_process_input(from_continue)
	menu_overlay.visible = false
	get_tree().paused = false
	pause_button.show()
	pause_button.grab_focus()


func _show_exit_confirmation() -> void:
	if not menu_overlay.visible or confirmation_overlay.visible:
		return
	menu_panel.hide()
	close_button.hide()
	confirmation_overlay.visible = true
	exit_cancel_button.grab_focus()


func _hide_exit_confirmation() -> void:
	confirmation_overlay.visible = false
	menu_panel.show()
	close_button.show()
	exit_button.grab_focus()


func _exit_to_level_select() -> void:
	if not confirmation_overlay.visible or exit_confirm_button.disabled:
		return
	exit_confirm_button.disabled = true
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
	if err != OK:
		get_tree().paused = true
		exit_confirm_button.disabled = false
		_hide_exit_confirmation()
		push_error("선택 화면을 열지 못했습니다. " + error_string(err))


func _on_bgm_volume_changed(value: float) -> void:
	AudioSettings.set_bgm_volume(value / 100.0)
	_update_volume_labels()


func _on_sfx_volume_changed(value: float) -> void:
	AudioSettings.set_sfx_volume(value / 100.0)
	_update_volume_labels()
	var now := Time.get_ticks_msec()
	if value > 0.0 and now >= _next_preview_ms:
		_next_preview_ms = now + PREVIEW_INTERVAL_MS
		sfx_preview_player.play()


func _update_volume_labels() -> void:
	bgm_value.text = "%d%%" % roundi(bgm_slider.value)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value)


func _setup_exit_button_pivot() -> void:
	exit_button.pivot_offset = exit_button.size * 0.5


func _on_exit_button_mouse_entered() -> void:
	if not exit_button_is_pressed:
		_animate_exit_button(Vector2.ONE * 1.035, Color(1.06, 1.06, 1.06, 1.0))


func _on_exit_button_mouse_exited() -> void:
	if not exit_button_is_pressed:
		_animate_exit_button(Vector2.ONE, Color.WHITE)


func _on_exit_button_down() -> void:
	exit_button_is_pressed = true
	_animate_exit_button(Vector2.ONE * 0.96, Color(0.9, 0.9, 0.9, 1.0), 0.06)


func _on_exit_button_up() -> void:
	exit_button_is_pressed = false
	var hovered_scale := Vector2.ONE * 1.035 if exit_button.is_hovered() else Vector2.ONE
	var hovered_color := Color(1.06, 1.06, 1.06, 1.0) if exit_button.is_hovered() else Color.WHITE
	_animate_exit_button(hovered_scale, hovered_color, 0.08)


func _animate_exit_button(target_scale: Vector2, target_color: Color, duration := 0.1) -> void:
	if exit_button_tween != null and exit_button_tween.is_valid():
		exit_button_tween.kill()
	exit_button_tween = create_tween().set_parallel(true)
	exit_button_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	exit_button_tween.tween_property(exit_button, "scale", target_scale, duration)
	exit_button_tween.tween_property(exit_button, "self_modulate", target_color, duration)
