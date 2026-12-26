extends Node

signal money_changed(amount: int)

const DEFAULT_LEVEL_PATH := "res://resources/levels/00_custom_physics_lab.tres"
const CUSTOM_PHYSICS_LAB_PATH := "res://resources/levels/00_custom_physics_lab.tres"
const LevelDataClass = preload("res://scripts/level_data.gd")
const PROGRESS_SAVE_PATH := "user://progress.cfg"
const OutgameProfile = preload("res://scripts/outgame/profile.gd")
const DEVELOPMENT_PROGRESS_SCHEMA_VERSION := 2
const RELEASE_PROGRESS_SCHEMA_VERSION := 3
const LEVEL_CATALOG: LevelCatalog = preload("res://resources/catalogs/main_level_catalog.tres")
const PLAYTEST_UNLOCK_ALL_LEVELS := true

var level_paths: Array[String] = []

var current_level_path := DEFAULT_LEVEL_PATH
var selected_level_index := 0
var highest_completed_level_index := -1
var last_battle_won := false
var last_result_title := ""
var last_battle_level_path := DEFAULT_LEVEL_PATH
var last_result_wave := 0
var last_result_gold := 0
var last_result_max_combo := 0
var last_result_damage_dealt := 0
var open_result_rewards := false
var developer_autoplay_enabled := false
var developer_combo_test_requested := false
var money := 0
var profile := OutgameProfile.new()
var _last_result_scene_id := -1


func _ready() -> void:
	level_paths = LEVEL_CATALOG.get_all_level_paths()
	if LEVEL_CATALOG.uses_release_catalog():
		level_paths.erase(CUSTOM_PHYSICS_LAB_PATH)
	_load_progress()


func set_battle_result(won: bool, title: String, stats: Dictionary = {}) -> void:
	var scene := get_tree().current_scene
	if scene != null:
		if scene.get_instance_id() == _last_result_scene_id:
			return
		_last_result_scene_id = scene.get_instance_id()
	last_battle_won = won
	last_result_title = title
	last_battle_level_path = current_level_path
	last_result_gold = maxi(0, int(stats.get("gold", 0))) if won else 0
	last_result_max_combo = maxi(0, int(stats.get("max_combo", 0)))
	last_result_damage_dealt = maxi(0, int(stats.get("damage_dealt", 0)))
	last_result_wave = maxi(0, int(stats.get("wave", 0)))
	var report: Dictionary = get_meta(&"expedition_report", {})
	var turns := 0
	var is_expedition: bool = scene != null and report.get("scene") == scene.get_instance_id() and report.get("stage") == current_level_path
	if is_expedition:
		report.erase("save_failed")
		turns = maxi(0, int(report.get("turns", 0)))
	if not profile.record_battle(won, last_result_gold, current_level_path, last_result_wave, turns, last_result_max_combo):
		last_result_gold = 0
		_last_result_scene_id = -1
		if is_expedition:
			report["save_failed"] = true


func get_last_battle_level() -> LevelDataClass:
	var level := load(last_battle_level_path) as LevelDataClass
	if level == null:
		push_error("결과 화면 레벨 데이터를 불러올 수 없습니다: %s" % last_battle_level_path)
	return level


func prepare_last_battle_retry() -> bool:
	if not ResourceLoader.exists(last_battle_level_path):
		return false
	current_level_path = last_battle_level_path
	var level_index := level_paths.find(last_battle_level_path)
	if level_index >= 0:
		selected_level_index = level_index
	return true


func get_current_level() -> LevelDataClass:
	var level := load(current_level_path) as LevelDataClass
	if level == null:
		push_error("레벨 데이터를 불러올 수 없습니다: %s" % current_level_path)
	return level


func advance_to_next_level() -> bool:
	# The visible list mixes campaign and standalone runs. A challenge victory
	# belongs to its exploration record, never to the campaign cursor.
	if LEVEL_CATALOG.is_test_level_path(current_level_path):
		return false
	var current_index := get_current_level_index()
	highest_completed_level_index = maxi(highest_completed_level_index, current_index)
	_save_progress()
	var current_level := get_current_level()
	if current_level == null or current_level.next_level_path.is_empty() or current_index + 1 >= level_paths.size():
		return false
	selected_level_index = current_index + 1
	current_level_path = level_paths[selected_level_index]
	_save_progress()
	return true


func get_level_count() -> int:
	return level_paths.size()


func get_level_at(index: int) -> LevelDataClass:
	if index < 0 or index >= level_paths.size():
		return null
	return load(level_paths[index]) as LevelDataClass


func get_current_level_index() -> int:
	var index := level_paths.find(current_level_path)
	return index if index >= 0 else 0


func is_level_unlocked(index: int) -> bool:
	if index < 0 or index >= level_paths.size():
		return false
	if PLAYTEST_UNLOCK_ALL_LEVELS:
		return true
	if LEVEL_CATALOG.is_test_level_path(level_paths[index]):
		return true
	return index <= mini(highest_completed_level_index + 1, level_paths.size() - 1)


func is_level_completed(index: int) -> bool:
	if index < 0 or index >= level_paths.size():
		return false
	if LEVEL_CATALOG.is_test_level_path(level_paths[index]):
		return false
	return index <= highest_completed_level_index


func select_level(index: int) -> bool:
	if not is_level_unlocked(index):
		return false
	selected_level_index = index
	current_level_path = level_paths[index]
	_save_progress()
	return true


func _restore_level_index(config: ConfigFile, key: String, schema: int, fallback: int) -> int:
	var saved_path := str(config.get_value("progress", key + "_path", ""))
	# Read the index in its original catalog BEFORE clamping. Development
	# contains an extra lab plus experiment slots between the campaign and runs.
	var previous := LEVEL_CATALOG.visible_level_paths
	if schema == RELEASE_PROGRESS_SCHEMA_VERSION:
		previous = LEVEL_CATALOG.web_release_level_paths
	var index := int(config.get_value("progress", key, -1))
	if not saved_path.is_empty():
		var restored := level_paths.find(saved_path)
		if restored >= 0:
			return restored
		index = previous.find(saved_path)
	elif index < 0:
		return fallback
	elif schema < DEVELOPMENT_PROGRESS_SCHEMA_VERSION:
		index += 1
	if index < 0 or index >= previous.size():
		return fallback
	var target := level_paths.find(previous[index])
	if target < 0 and key == "highest_completed":
		# Keep previously cleared campaign levels when the old cursor pointed
		# to a development-only test, which is absent from the target catalog.
		for prior in range(index - 1, -1, -1):
			if previous[prior] in LEVEL_CATALOG.campaign_level_paths:
				return level_paths.find(previous[prior])
	return target if target >= 0 else fallback


func _load_progress() -> void:
	var config := ConfigFile.new()
	var migrated_schema := false
	var saved_profile: Dictionary = {}
	if not LEVEL_CATALOG.campaign_level_paths.is_empty():
		selected_level_index = maxi(0, level_paths.find(LEVEL_CATALOG.campaign_level_paths.front()))
	if config.load(PROGRESS_SAVE_PATH) == OK:
		var loaded_profile: Variant = config.get_value("outgame", "profile", {})
		if loaded_profile is Dictionary:
			saved_profile = loaded_profile
		var saved_schema_version := int(config.get_value("progress", "schema_version", 1))
		money = maxi(0, int(config.get_value("progress", "money", 0)))
		highest_completed_level_index = _restore_level_index(config, "highest_completed", saved_schema_version, -1)
		selected_level_index = _restore_level_index(config, "selected_level", saved_schema_version, selected_level_index)
		migrated_schema = saved_schema_version != _get_progress_schema_version()
	if not is_level_unlocked(selected_level_index):
		selected_level_index = mini(highest_completed_level_index + 1, level_paths.size() - 1)
	current_level_path = level_paths[selected_level_index]
	if not saved_profile.has("legacy_clears"):
		var legacy: Array[String] = []
		for i in range(highest_completed_level_index + 1):
			if is_level_completed(i):
				legacy.append(level_paths[i])
		if not legacy.is_empty() or not saved_profile.is_empty():
			saved_profile.legacy_clears = legacy
	profile.initialize(saved_profile, get_money, _commit_profile)
	if migrated_schema or saved_profile != profile.snapshot():
		_save_progress()


func _save_progress() -> bool:
	return _write_progress(profile.snapshot(), money)


func _write_progress(outgame_state: Dictionary, balance: int) -> bool:
	var config := ConfigFile.new()
	config.set_value("progress", "schema_version", _get_progress_schema_version())
	config.set_value("progress", "highest_completed", highest_completed_level_index)
	config.set_value("progress", "selected_level", selected_level_index)
	if highest_completed_level_index >= 0 and highest_completed_level_index < level_paths.size():
		config.set_value("progress", "highest_completed_path", level_paths[highest_completed_level_index])
	if selected_level_index >= 0 and selected_level_index < level_paths.size():
		config.set_value("progress", "selected_level_path", level_paths[selected_level_index])
	config.set_value("progress", "money", balance)
	config.set_value("outgame", "profile", outgame_state)
	var temp_path := PROGRESS_SAVE_PATH + ".tmp"
	var error := config.save(temp_path)
	if error == OK:
		error = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temp_path),
			ProjectSettings.globalize_path(PROGRESS_SAVE_PATH)
		)
	if error != OK:
		push_error("원정대 진행 상황을 저장하지 못했습니다: %s" % error_string(error))
	return error == OK


func _commit_profile(next: Dictionary, gold_delta: int) -> bool:
	var balance := money + gold_delta
	if balance < 0 or not _write_progress(next, balance):
		return false
	money = balance
	profile.install_snapshot(next)
	if gold_delta != 0:
		money_changed.emit(money)
	profile.changed.emit()
	return true


func _get_progress_schema_version() -> int:
	return RELEASE_PROGRESS_SCHEMA_VERSION if LEVEL_CATALOG.uses_release_catalog() else DEVELOPMENT_PROGRESS_SCHEMA_VERSION


func get_money() -> int:
	return money


func add_money(amount: int) -> void:
	if amount <= 0:
		return
	_commit_profile(profile.snapshot(), amount)


func spend_money(amount: int) -> bool:
	if amount < 0 or money < amount:
		return false
	return amount == 0 or _commit_profile(profile.snapshot(), -amount)


func request_combo_test() -> void:
	developer_combo_test_requested = true


func consume_combo_test_request() -> bool:
	var requested := developer_combo_test_requested
	developer_combo_test_requested = false
	return requested
