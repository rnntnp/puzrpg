extends SceneTree

# Entry point is run.ps1. The only gameplay inputs are touch events.
const CARD = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd").Card
const OFFENSE = [
	CARD.EVOLUTION_1, CARD.EVOLUTION_2, CARD.EVOLUTION_3, CARD.SATELLITE, CARD.LIGHTNING,
	CARD.COMBO_2, CARD.COMBO_3, CARD.COMBO_4, CARD.BUILDUP, CARD.HEAL, CARD.STONE,
	CARD.REVENGE_1, CARD.REVENGE_2, CARD.SHOTGUN, CARD.RESOLVE, CARD.SACRIFICE, CARD.CLEANUP,
]
const MENU = "res://scenes/level_select.tscn"
const BATTLE = "res://scenes/main.tscn"
const RESULT = "res://scenes/battle_result.tscn"

var session
var stage: int
var mode: String
var turns := 0
var skills := 0
var skill_inputs := {"icon": 0, "hero": 0}
var detail_taps := 0
var wave := 0
var pearls := 0
var picked: Array[int] = []
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	if not failed:
		failed = true
		push_error("Expedition QA / wave %d / turn %d / %s" % [wave, turns, reason])
		quit(1)


func _wait_for(path: String) -> bool:
	var until := Time.get_ticks_msec() + 30000
	while not current_scene or current_scene.scene_file_path != path:
		if Time.get_ticks_msec() > until:
			_fail("Timed out waiting for " + path)
			return false
		await process_frame
	await process_frame
	return true


func _run() -> void:
	var sandbox := OS.get_environment("EXPEDITION_QA_ROOT").replace("\\", "/").simplify_path()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if DisplayServer.get_name() != "headless" or not sandbox.get_file().begins_with("expedition-qa-") \
			or not actual.begins_with(sandbox + "/") or not sandbox.is_absolute_path():
		_fail("Fresh isolated profile required. Launch via run.ps1.")
		return
	var args := OS.get_cmdline_user_args()
	if args.size() != 4:
		_fail("Expected stage, seed, mode and viewport")
		return
	stage = int(args[0])
	mode = args[2].to_lower()
	var size := Vector2i(int(args[3].get_slice("x", 0)), int(args[3].get_slice("x", 1)))
	root.size = size
	session = root.get_node("GameSession")
	if session.profile.finished_runs() != 0 or session.highest_completed_level_index != -1:
		_fail("Expected new expedition and campaign progress")
		return
	if change_scene_to_file("res://scenes/loading.tscn") != OK or not await _wait_for(MENU):
		_fail("Loading failed")
		return
	await create_timer(0.5).timeout
	var start = current_scene.find_child("StartRun", true, false)
	if stage != 69:
		if not await _click(current_scene.find_child("Route%d" % (stage - 68), true, false)):
			return
		await create_timer(0.25).timeout
	seed(int(args[1]))
	if not await _click(start) or not await _wait_for(BATTLE):
		return
	var battle = current_scene
	var level = battle.level_data
	if root.size != size or int(level.level_name.get_slice(".", 0)) != stage:
		_fail("Unexpected viewport or route")
		return
	var initial_hp = battle.left_fighter.current_health
	var path = session.current_level_path
	var started := Time.get_ticks_msec()
	var remaining = await _play(battle)
	if failed:
		return
	var duration := Time.get_ticks_msec() - started
	if not session.last_battle_won or session.last_battle_level_path != path \
			or session.last_result_wave != wave or wave != 5 or picked.size() != 4:
		_fail("Run did not clear the selected expedition")
		return
	if not _check_rewards(path, wave):
		_fail("Incorrect reward, duplicate payment or campaign progress")
		return
	await create_timer(0.5).timeout
	if not await _click(current_scene.retry_button) or not await _wait_for(BATTLE):
		return
	var fresh = current_scene
	if paused or session.current_level_path != path or fresh.current_enemy_index != 0 \
			or fresh.left_fighter.current_health != initial_hp or fresh.merge_game.drop_sequence_id != 0 \
			or not fresh.test_gimmick_controller.active_handler.owned.is_empty() \
			or not fresh.merge_game.can_accept_autoplay_drop():
		_fail("Retry did not reset combat")
		return
	var report := FileAccess.open(sandbox.path_join("result.json"), FileAccess.WRITE)
	if report == null:
		_fail("Cannot write QA result")
		return
	report.store_line(JSON.stringify({"stage": stage, "mode": mode, "seed": int(args[1]),
		"viewport": args[3], "turns": turns, "skills": skills, "hp": remaining,
		"skill_inputs": skill_inputs, "details": detail_taps,
		"cards": picked, "pearls": pearls, "runtime_ms": duration, "rewards": true, "retry": true}))
	report.close()
	unload_current_scene()
	await process_frame
	await process_frame
	quit(0)


func _play(battle) -> int:
	var board = battle.merge_game
	var remaining = battle.left_fighter.current_health
	var last_progress := Time.get_ticks_msec()
	while not failed:
		await process_frame
		if current_scene and current_scene.scene_file_path == RESULT:
			break
		if Time.get_ticks_msec() - last_progress > 25000:
			_fail("No progress for 25 seconds")
			break
		if not current_scene or not is_instance_valid(battle):
			continue
		remaining = battle.left_fighter.current_health
		# The wave handler is disposed before the result transition finishes.
		var handler = battle.test_gimmick_controller.active_handler
		if not is_instance_valid(handler):
			continue
		if handler.choosing and handler.draft_visual.modal.visible:
			if not await _choose(handler, board):
				_fail("Invalid draft, pause or selection")
				break
			continue
		if paused or handler.busy or not battle.battle_running or battle.level_finished \
				or battle.enemy_transition_active or board.drop_sequence_active or not board.can_accept_autoplay_drop():
			continue
		if wave != battle.current_enemy_index + 1:
			wave += 1
			if wave != battle.current_enemy_index + 1 or handler.owned != picked or picked.size() != wave - 1:
				_fail("Unexpected wave or cards")
				break
			await create_timer(0.2).timeout
		if mode != "passive" and not await _target(battle, handler):
			_fail("Skill or targeting failed")
			break
		var center = board.to_global(board.get_playable_board_bounds().get_center())
		var aim = _aim(board, handler) if mode == "aim" else center
		if turns == 0:
			_touch(center, true)
			_touch(center, false, true)
			if board.drop_sequence_id != 0 or handler.launcher.dragging:
				_fail("Cancelled touch fired")
				break
		_touch(center, true)
		var drag := InputEventScreenDrag.new()
		drag.position = root.get_screen_transform() * aim
		_emit(drag)
		_touch(aim, false)
		turns += 1
		if turns == 1:
			_touch(aim, true)
			_touch(aim, false)
		if board.drop_sequence_id != turns:
			_fail("Missing or duplicate launch")
			break
		last_progress = Time.get_ticks_msec()
	return remaining


func _emit(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _touch(point: Vector2, down: bool, cancelled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_screen_transform() * point
	event.pressed = down
	event.canceled = cancelled
	_emit(event)


func _tap(point: Vector2) -> void:
	_touch(point, true)
	await process_frame
	_touch(point, false)
	await process_frame


func _click(button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		_fail("Missing or disabled button")
		return false
	await _tap(button.get_global_transform_with_canvas() * (button.size * 0.5))
	return true


func _target(battle, handler) -> bool:
	var pick = null
	for unit in handler.rear + handler.front:
		if not is_instance_valid(unit) or not unit.is_alive():
			continue
		if pick == null or unit.current_health < pick.current_health:
			pick = unit
		if handler.slots_by_fighter.has(unit) and handler.slots_by_fighter[unit].get("heal_amount") != null:
			pick = unit
			break
	var controller = battle.player_skill_controller
	var ready = controller._can_use_skill()
	if pick == null or (not ready and (pick == handler.attack_target or handler.vulnerability_turns > 0)):
		return true
	var visual = handler.formation_visual
	var bounds: Rect2 = pick.get_meta("formation_info").get_meta("sprite_rect")
	var center = visual.get_global_transform_with_canvas() * bounds.get_center()
	if not ready:
		await _tap(center)
		if not visual.detail_panel.visible or visual.selected_enemy != pick or handler.attack_target != pick:
			return false
		detail_taps += 1
		var board = battle.merge_game
		await _tap(board.to_global(board.get_playable_board_bounds().get_center()))
		return not visual.detail_panel.visible

	var button = battle.player_skill_button
	var key := "icon" if skills % 2 == 0 else "hero"
	var region = button.hit_button if key == "icon" else button.touch_area
	await _tap(region.get_global_transform_with_canvas() * (region.size * 0.5))
	if not controller.awaiting_skill_target:
		return false
	# A late merge can refill the gauge before _tap returns. Sample at skill_used.
	var cast := {"count": 0, "gauge": -1, "target": false}
	var observe := func():
		cast.count += 1
		cast.gauge = controller.gauge_current
		cast.target = handler.vulnerable_target == pick and handler.attack_target == pick
	controller.skill_used.connect(observe)
	await _tap(center)
	controller.skill_used.disconnect(observe)
	if cast.count != 1 or cast.gauge != 0 or not cast.target \
			or controller.awaiting_skill_target or visual.detail_panel.visible:
		return false
	skill_inputs[key] += 1
	skills += 1
	return true


func _choose(handler, board) -> bool:
	var options = handler.offered.duplicate()
	if not paused or not board.input_locked or options.size() != 3:
		return false
	var prerequisites = handler.augments.PREREQUISITES
	for id in options:
		if options.count(id) != 1 or id in picked or (id in prerequisites and not prerequisites[id] in picked):
			return false
	await create_timer(0.52, true).timeout
	for id in OFFENSE:
		if id not in options:
			continue
		for button in handler.draft_visual.modal.find_children("*", "Button", true, false):
			if button.get_meta("card_id", -1) == id:
				if not await _click(button):
					return false
				picked.append(id)
				return not paused and handler.owned == picked and board.drop_sequence_id == turns
	return false


func _check_rewards(path: String, total: int) -> bool:
	# Exercise the transaction layer on this run, including a reload and a duplicate request.
	var gold = session.get_money()
	var essence = session.profile.essence()
	var goals = session.profile.available_goals(total)
	var catalog = load("res://scripts/outgame/catalog.gd").EXPLORE
	if goals.size() != catalog.size():
		return false
	for id in goals:
		if not session.profile.claim_goal(path, total, id) or session.profile.claim_goal(path, total, id):
			return false
		gold += catalog[id].reward.gold
		essence += catalog[id].reward.essence
	session._load_progress()
	for id in goals:
		if session.profile.goal_state(path, total, id) != "claimed" or session.profile.claim_goal(path, total, id):
			return false
	var record = session.profile.snapshot().exploration.get(path, {})
	var routes = load("res://scripts/outgame/expedition_routes.gd")
	var combo = session.last_result_max_combo
	pearls = routes.pearls(path, record)
	var expected = 1 + int(turns <= routes.ROUTES[path].pace) + int(combo >= routes.CHAIN_TARGET)
	if record.get("best_turns") != turns or record.get("best_combo") != combo or pearls != expected:
		return false
	return session.get_money() == gold and session.profile.essence() == essence \
		and session.profile.finished_runs() == 1 and session.highest_completed_level_index == -1


func _aim(board, handler) -> Vector2:
	# Approximate the player's line-of-sight judgement with a geometric cast.
	# Same-stage visible balls get priority. Only one reflected path is considered.
	var start: Vector2 = handler.launcher._spawn_position()
	var radius = board.preview_ball.get_radius()
	var left = board.board_inner_left + radius
	var right = board.board_inner_right - radius
	var top = board.drop_position_y + radius
	var level = board.current_level
	var balls: Array = board.get_active_balls()
	var options = []
	for i in range(-15, 16):
		options.append(Vector2(i * 0.07333333, -1).normalized())
	for ball in balls:
		if ball.merge_locked or ball.is_ice_frozen or ball.merge_level != level:
			continue
		for image in [ball.position.x, 2 * left - ball.position.x, 2 * right - ball.position.x]:
			var vec = Vector2(image, ball.position.y) - start
			if vec.y < -5:
				options.append(vec.normalized())
	var best_value = -INF
	var aim = Vector2.UP
	for option in options:
		var hit = null
		var pos: Vector2 = start
		var ray: Vector2 = option
		var wall_count = 0
		for _segment in range(2):
			var travel = (top - pos.y) / ray.y
			var wall = INF
			if absf(ray.x) > 0.001:
				wall = ((left if ray.x < 0 else right) - pos.x) / ray.x
			var distance = minf(wall, travel)
			for ball in balls:
				if ball.merge_locked:
					continue
				var gap: Vector2 = ball.position - pos
				var ahead = gap.dot(ray)
				if ahead < 0:
					continue
				var span = radius + ball.get_radius()
				var across = absf(gap.cross(ray))
				if across > span:
					continue
				var d = maxf(0, ahead - sqrt(maxf(0, span * span - across * across)))
				if d < distance:
					distance = d
					hit = ball
			pos += ray * distance
			if hit != null or travel <= wall:
				break
			wall_count += 1
			ray.x = -ray.x
		var score = -0.42 * (pos.y - top) - wall_count * 33.0 - 8.0 * absf(option.x)
		if hit != null and not hit.is_ice_frozen and hit.merge_level == level:
			score += 1500.0
			score += 225.0 * ray.dot((hit.position - pos).normalized())
			for buddy in balls:
				if buddy != hit and buddy.merge_level == level + 1 and not buddy.is_ice_frozen:
					score += maxf(0.0, 210.0 - buddy.position.distance_to(hit.position))
		elif hit != null:
			if not hit.is_ice_frozen and abs(hit.merge_level - level) == 1:
				score += 50.0
			if hit.is_ice_frozen:
				score -= 30.0
		if score > best_value:
			best_value = score
			aim = option
	var point = start + aim * 220.0
	return board.get_global_transform_with_canvas() * point
