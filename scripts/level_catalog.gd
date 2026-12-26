class_name LevelCatalog
extends Resource

@export_category("Campaign")
@export var campaign_level_paths: Array[String] = []

@export_category("Visible Level Select Order")
@export var visible_level_paths: Array[String] = []

@export_category("Web and Android Release Level Select Order")
@export var web_release_level_paths: Array[String] = []

@export_category("Hidden Campaign")
@export var hidden_campaign_level_paths: Array[String] = []

@export_category("Gimmick Tests")
@export var test_level_paths: Array[String] = []

@export_category("Hidden Gimmick Tests")
@export var hidden_test_level_paths: Array[String] = []
@export var automated_smoke_level_paths: Array[String] = []


static func _is_public_build() -> bool:
	# Both QA and production exports must agree on the level indices used by saved progress.
	return OS.has_feature("release_web") or OS.has_feature("release_android")


func uses_release_catalog() -> bool:
	return _is_public_build()


static func developer_tools_enabled() -> bool:
	# A debug APK can still be a public-catalog build.
	return OS.is_debug_build() and not _is_public_build()


func get_all_level_paths() -> Array[String]:
	if uses_release_catalog():
		if web_release_level_paths.is_empty():
			return campaign_level_paths.duplicate()
		return web_release_level_paths.duplicate()
	if not visible_level_paths.is_empty():
		return visible_level_paths.duplicate()
	var result: Array[String] = campaign_level_paths.duplicate()
	result.append_array(test_level_paths)
	return result


func is_test_level_path(path: String) -> bool:
	return path in test_level_paths


func get_all_registered_test_level_paths() -> Array[String]:
	var result: Array[String] = test_level_paths.duplicate()
	result.append_array(hidden_test_level_paths)
	return result


func get_all_hidden_level_paths() -> Array[String]:
	var result: Array[String] = hidden_campaign_level_paths.duplicate()
	result.append_array(hidden_test_level_paths)
	return result
