extends "res://scripts/gimmicks/configs/pond_formation_config.gd"

const Augments = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd")
const BossPattern = preload("res://scripts/gimmicks/configs/ice_boss_pattern.gd")
@export var augments: Augments = Augments.new()

@export var formation_source: LevelData
## One-based button numbers in the source stage, in wave order.
@export var formation_presets := PackedInt32Array()
@export var ice_boss_source: LevelData
@export_range(0, 2, 1) var ice_boss_index := 0
@export var allow_boss_freeze_at_any_ball_level := false
@export_range(0, 100, 1) var wave_clear_heal := 0

@export_group("Expedition boss")
## Zero values and an empty durability list keep the source boss's defaults.
@export_range(0, 20, 1) var attack_windup_turns := 0
@export_range(0, 20, 1) var turns_to_first_freeze := 0
## Each element is one target in ascending ball order, up to three targets.
@export var first_freeze_durabilities := PackedInt32Array()
## A single drop must reach this combo during the normal attack countdown.
@export_range(0, 9, 1) var interrupt_combo := 0
## Heal only for unbroken ice that actually fired at the player.
@export_range(0, 100, 1) var heal_per_unbroken_ice := 0


func make_boss_pattern(template: BossPattern) -> BossPattern:
	# Never write the shared stage-67 pattern or its nested freeze profiles.
	var pattern := template.duplicate() as BossPattern
	pattern.first_freeze = template.first_freeze.duplicate() as BossPattern.Freeze
	if template.second_freeze != null:
		pattern.second_freeze = template.second_freeze.duplicate() as BossPattern.Freeze
	if allow_boss_freeze_at_any_ball_level:
		pattern.first_freeze.limit_target_levels = false
		if pattern.second_freeze != null:
			pattern.second_freeze.limit_target_levels = false
	if attack_windup_turns > 0:
		pattern.initial_attack_turns = attack_windup_turns
		pattern.turns_after_burst = attack_windup_turns
	if turns_to_first_freeze > 0:
		pattern.turns_before_freeze = turns_to_first_freeze
	if not first_freeze_durabilities.is_empty():
		var durability := PackedInt32Array()
		for i in range(mini(3, first_freeze_durabilities.size())):
			durability.append(clampi(first_freeze_durabilities[i], 1, 9))
		pattern.first_freeze.freeze_count = durability.size()
		pattern.first_freeze.durability_by_target = durability
	return pattern
