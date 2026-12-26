extends Node2D
## Cosmetic effects for the expedition only. Reuses one SFX voice, never advances
## a turn or the shared RNG, and redraws only while a short accent is visible.

const Boss = preload("res://scripts/gimmicks/ice_boss_actions.gd")
const Cave = preload("res://scripts/gimmicks/configs/ice_cave_config.gd")
const Routes = preload("res://scripts/outgame/expedition_routes.gd")
const Pearl = preload("res://scripts/gimmicks/visuals/draft_pearl.gd")
const Drop: AudioStream = preload("res://assets/audio/sfx/drop_002.ogg")
const Shine: AudioStream = preload("res://assets/audio/sfx/mirror_reflection_shine.ogg")
const Knock: AudioStream = preload("res://assets/audio/sfx/skill_armor_break_plank.ogg")
const Frost: AudioStream = preload("res://assets/audio/sfx/ice_freeze.wav")
const CHAIN_LIFE := 0.42
const WARNING_LIFE := 0.80
const PICK_LIFE := 0.52
const MAX_TRAILS := 3

enum Motif { FROST, HIVE, BELL, SPORES }

class Trail:
	var origin: Vector2
	var radius: float
	var chain: int
	var age := 0.0

var _host: TestGimmickHandler
var _game: MergeGame
var _draft: Node
var _boss: Boss
var _motif := Motif.FROST
var _accent := Color("9beaff")
var _voice := AudioStreamPlayer.new()
var _fade: Tween
var _next_tone := 0
var _trails: Array[Trail] = []
var _warning_age := WARNING_LIFE
var _warning_color: Color
var _warning_blocked := false
var _charge_acknowledged := false
var _foot: Vector2
var _radius: float
var _pick_age := PICK_LIFE
var _pick_color: Color
var _slot: Rect2


func _ready() -> void:
	z_as_relative = false
	z_index = 132 # Behind equipped cards, enemy badges and damage numbers.
	set_process(false)
	_voice.name = "ExpeditionSfx"
	_voice.bus = &"SFX"
	_voice.max_polyphony = 1
	add_child(_voice)


func configure(handler: TestGimmickHandler) -> void:
	if is_instance_valid(_host):
		return
	_host = handler
	_game = handler.merge_game
	_draft = handler.get("draft_visual") as Node
	var settings := handler.get("expedition") as Cave
	var pattern := handler.get("boss_pattern") as Boss.Pattern
	var route: Dictionary = Routes.ROUTES.get(GameSession.current_level_path, {})
	_accent = route.get("accent", _accent)
	if settings.interrupt_combo > 0:
		_motif = Motif.HIVE
	elif settings.heal_per_unbroken_ice > 0:
		_motif = Motif.SPORES
	elif pattern.second_freeze != null:
		_motif = Motif.BELL
	_game.merge_registered.connect(_merge)
	_draft.connect(&"card_selected", _pick)
	# Boss is added only *after* the fourth draft, before its initial intent.
	_host.child_entered_tree.connect(_watch_boss)
	var current := handler.get("boss_actions") as Boss
	if is_instance_valid(current):
		_watch_boss(current)


func _watch_boss(child: Node) -> void:
	if not child is Boss:
		return
	if is_instance_valid(_boss) and _boss.intent_changed.is_connected(_intent):
		_boss.intent_changed.disconnect(_intent)
	_boss = child as Boss
	_boss.intent_changed.connect(_intent)


func _live() -> bool:
	return is_inside_tree() and is_instance_valid(_host) and _host.active \
		and is_instance_valid(_host.battle) and _host.battle.battle_running \
		and is_instance_valid(_host.player) and _host.player.is_alive()


func _merge(level: int, origin: Vector2, chain: int, _ids: Array[int], _cursed: bool) -> void:
	if not _live() or _host.get("choosing"):
		return
	# The normal merge burst and pitched pop still play. Add only a short rising trail.
	var trail := Trail.new()
	trail.origin = to_local(_game.to_global(origin))
	trail.radius = clampf(BallCatalog.get_ball(level).get_radius(), 16.0, 72.0)
	trail.chain = mini(chain, 5)
	if _trails.size() == MAX_TRAILS:
		_trails.pop_front()
	_trails.append(trail)
	set_process(true)
	if chain == 2 or chain == 4:
		if not _voice.playing:
			_sound(Drop, 1.08 + 0.10 * chain, -13.0, 260)
	if _motif == Motif.HIVE and is_instance_valid(_boss) and not _charge_acknowledged:
		# The combat collector updates charge_stopped after merge_registered returns.
		_check_interrupt.call_deferred()


func _check_interrupt() -> void:
	if not _live() or _charge_acknowledged or not is_instance_valid(_boss):
		return
	if _boss.action == Boss.Action.ATTACK and _host.get("charge_stopped"):
		_charge_acknowledged = true
		_warn(Pearl.MINT, true)
		_sound(Shine, 1.33, -14.0, 300, true)


func _pick(card: int) -> void:
	if not _live():
		return
	# A bright, short pick accent, distinct from the longer 1.18x skill-ready cue.
	_sound(Shine, 1.53, -15.0, 310, true)
	# Slot layout is queued by the handler when it commits the choice.
	_mark_slot.call_deferred(card)


func _mark_slot(card: int) -> void:
	if not _live() or not is_instance_valid(_draft):
		return
	var strip := _draft.get_node_or_null("EquippedAugments") as HBoxContainer
	if strip == null or strip.get_child_count() < 2:
		return
	var newest := strip.get_child(-1) as Control
	if newest == null or not newest.is_visible_in_tree():
		return
	_slot = global_transform.affine_inverse() * newest.get_global_rect()
	_pick_color = Pearl.color_for(card)
	_pick_age = 0.0
	set_process(true)


func _intent(_intent_data: StatusEffectData, remaining: int) -> void:
	if not _live() or not is_instance_valid(_boss) or not is_instance_valid(_boss.enemy):
		return
	if _boss.action != Boss.Action.ATTACK:
		_charge_acknowledged = false
	if remaining != 1 or not _boss.enemy.is_alive():
		return
	# One warning at the actionable turn, never a continuous alarm.
	match _boss.action:
		Boss.Action.ATTACK:
			if _host.get("charge_stopped"):
				return
			_warn(Color("ff977f"))
			_sound(Knock, 0.78 if _motif == Motif.HIVE else 0.94, -14.0, 420)
		Boss.Action.FREEZE:
			_warn(_accent)
			if _motif == Motif.BELL:
				_sound(Shine, 0.79 if _boss.second_freeze_pending else 1.10, -15.0, 420)
			elif _motif == Motif.SPORES:
				_sound(Drop, 0.72, -10.0, 420)
			else:
				_sound(Frost, 1.24, -19.0, 420)
		Boss.Action.BURST:
			var unbroken := 0
			var armed := 0
			for charge in _boss.frozen_ice:
				if is_instance_valid(charge.ball) and charge.ball.is_ice_frozen:
					armed += 1
					if charge.ball.ice_durability > 0:
						unbroken += 1
			if armed > 0:
				_warn(Color("ff866f") if unbroken > 0 else Pearl.MINT, unbroken == 0)
				_sound(Knock if unbroken > 0 else Drop, 0.88 if unbroken > 0 else 1.5, -14.0, 420)


func _warn(color: Color, blocked := false) -> void:
	var fighter := _boss.enemy
	if not is_instance_valid(fighter) or not fighter.is_alive() or not fighter.has_meta(&"formation_info"):
		return
	var layer := _host.get("formation_visual") as Node2D
	var info := fighter.get_meta(&"formation_info") as Control
	if not is_instance_valid(layer) or not is_instance_valid(info) or not info.has_meta(&"sprite_rect"):
		return
	var bounds: Rect2 = info.get_meta(&"sprite_rect")
	_foot = to_local(layer.to_global(Vector2(bounds.get_center().x, bounds.end.y)))
	_radius = clampf(bounds.size.x * 0.52, 57.0, 125.0)
	_warning_color = color
	_warning_age = 0.0
	_warning_blocked = blocked
	set_process(true)


func _sound(sample: AudioStream, pitch: float, volume_db: float, cooldown: int, priority := false) -> void:
	var now := Time.get_ticks_msec()
	if not priority and now < _next_tone:
		return
	_next_tone = now + cooldown
	if _fade and _fade.is_valid():
		_fade.kill()
	_voice.stop()
	_voice.stream = sample
	_voice.volume_db = volume_db
	_voice.pitch_scale = pitch
	_voice.play()
	if sample == Shine or sample == Frost:
		# Only use the brief attack of the existing long effects.
		_fade = create_tween().set_ignore_time_scale(true)
		_fade.tween_interval(0.28)
		_fade.tween_property(_voice, "volume_db", -48.0, 0.25)
		_fade.tween_callback(_voice.stop)


func _process(delta: float) -> void:
	for index in range(_trails.size() - 1, -1, -1):
		_trails[index].age += delta
		if _trails[index].age >= CHAIN_LIFE:
			_trails.remove_at(index)
	_pick_age += delta
	_warning_age += delta
	if _warning_age < WARNING_LIFE and (not is_instance_valid(_boss) \
			or not is_instance_valid(_boss.enemy) or not _boss.enemy.is_alive()):
		_warning_age = WARNING_LIFE
	queue_redraw()
	set_process(not _trails.is_empty() or _warning_age < WARNING_LIFE or _pick_age < PICK_LIFE)


func _draw() -> void:
	for trail in _trails:
		_draw_trail(trail)
	if _pick_age < PICK_LIFE:
		_draw_pick(_pick_age / PICK_LIFE)
	if _warning_age < WARNING_LIFE:
		_draw_warning(_warning_age / WARNING_LIFE)


func _draw_trail(trail: Trail) -> void:
	var t := trail.age / CHAIN_LIFE
	var count := mini(2 + trail.chain, 6)
	var tint := _accent.lerp(Pearl.GOLD, (trail.chain - 1) * 0.18)
	var visibility := sin(t * PI)
	for i in range(count):
		var axis := (float(i) / (count - 1) - 0.5) * 2.0
		var drift := Vector2(axis * (trail.radius + 10.0 + t * 19.0),
			-trail.radius * (1.0 - absf(axis) * 0.47) - t * (32.0 + i % 2 * 20.0))
		var point := trail.origin + drift
		var r := (3.5 + float(i % 3) * 1.2) * (1.0 - t * 0.34)
		if trail.chain >= 2 and i % 3 == 0:
			_spark(point, r + 4.0, Color(tint, visibility))
		else:
			draw_circle(point, r, Color(tint, visibility * 0.32), true, -1, true)
			draw_circle(point, r, Color(tint, visibility * 0.91), false, 1.5, true)
			draw_circle(point - Vector2.ONE * r * 0.29, 1.4, Color(Color.WHITE, visibility), true, -1, true)


func _draw_pick(t: float) -> void:
	var alpha := sin(t * PI)
	for i in range(4):
		var origin := _slot.position + Vector2(_slot.size.x * (0.12 + 0.25 * i), 1.0)
		_spark(origin - Vector2(0, t * (14 + i % 2 * 12)), 6.0 + i % 2 * 3.0, Color(_pick_color, alpha))


func _draw_warning(t: float) -> void:
	var tint := Color(_warning_color, sin(t * PI))
	var r := _radius + 6.0 + t * 12.0
	# Thin front arc on the floor only. Leave the face, health and countdown readable.
	draw_set_transform(_foot, 0.0, Vector2(1.0, 0.11))
	draw_arc(Vector2.ZERO, r, 0.05, PI - 0.05, 32, tint, 9.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for side in [-1.0, 1.0]:
		var at := _foot + Vector2(side * (r + 2.0), -34.0 - t * 40.0)
		if _warning_blocked:
			_spark(at, 12.0, tint)
			continue
		match _motif:
			Motif.HIVE:
				var path := PackedVector2Array()
				for j in range(7):
					path.append(at + Vector2.from_angle(TAU * j / 6.0) * 10.0)
				draw_polyline(path, tint, 3.0, true)
			Motif.BELL:
				var direction := 0.0 if side > 0.0 else PI
				for j in range(2):
					draw_arc(at, 9.0 + j * 6.0, direction - 0.83, direction + 0.83, 12, tint, 2.5, true)
			Motif.SPORES:
				draw_circle(at, 7.0, tint, false, 2.0, true)
				draw_circle(at + Vector2(6.0 * side, -13.0), 3.0, tint, true, -1, true)
				draw_circle(at + Vector2(-4.0 * side, -19.0), 2.0, tint, true, -1, true)
			Motif.FROST:
				for j in range(3):
					var arm := Vector2.from_angle(j * PI / 3.0) * 11.0
					draw_line(at - arm, at + arm, tint, 2.5, true)


func _spark(at: Vector2, radius: float, tint: Color) -> void:
	draw_line(at - Vector2.UP * radius, at + Vector2.UP * radius, tint, 2.5, true)
	draw_line(at - Vector2.RIGHT * radius * 0.68, at + Vector2.RIGHT * radius * 0.68, tint, 2.5, true)
	draw_circle(at, 2.1, Color(Color.WHITE, tint.a), true, -1, true)


func _exit_tree() -> void:
	if is_instance_valid(_game) and _game.merge_registered.is_connected(_merge):
		_game.merge_registered.disconnect(_merge)
	if is_instance_valid(_draft) and _draft.is_connected(&"card_selected", _pick):
		_draft.disconnect(&"card_selected", _pick)
	if is_instance_valid(_host) and _host.child_entered_tree.is_connected(_watch_boss):
		_host.child_entered_tree.disconnect(_watch_boss)
	if is_instance_valid(_boss) and _boss.intent_changed.is_connected(_intent):
		_boss.intent_changed.disconnect(_intent)
	if _fade and _fade.is_valid():
		_fade.kill()
	_voice.stop()
	_trails.clear()
	set_process(false)
