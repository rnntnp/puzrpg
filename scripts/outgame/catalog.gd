extends RefCounted

const MAX_HERO_LEVEL := 10
const PATROL_INTERVAL_SECONDS := 600
const PATROL_MAX_TICKS := 48
const PATROL_GOLD_PER_TICK := 5
const PATROL_ESSENCE_PER_TICK := 1
const CURRENCY_NAMES := {"gold": "골드", "essence": "정수"}
const SLOTS := {"hand": "손", "body": "몸", "accessory": "장신구"}
const PATROL_ICON := preload("res://resources/outgame/icons/reed_boots.tres")
const HEROES := {
	"blue": {"name": "연못 대원", "starter": true, "description": "합성 공격을 연마하는 기본 대원.", "icon": preload("res://assets/characters/player_idle_handdrawn.png"), "attack_per_level": 1, "hp_per_level": 2},
	"scout": {"name": "연못 정찰대원", "description": "체력이 높아 오래 버틸 수 있는 대원.", "icon": preload("res://assets/characters/axolotl_cutout/source.png"), "hp": 8, "hp_per_level": 4}
}
const GEAR := {
	"field_wand": {"name": "탐사 지팡이", "slot": "hand", "description": "최대 체력 +0 · 합성 공격 +1", "hp": 0, "attack": 1, "starter": true, "icon": preload("res://resources/outgame/icons/field_wand.tres")},
	"diving_glove": {"name": "잠수 장갑", "slot": "hand", "description": "최대 체력 +3 · 합성 공격 +2", "hp": 3, "attack": 2, "starter": false, "icon": preload("res://resources/outgame/icons/diving_glove.tres")},
	"ranger_vest": {"name": "정찰 조끼", "slot": "body", "description": "최대 체력 +8 · 합성 공격 +0", "hp": 8, "attack": 0, "starter": false, "icon": preload("res://resources/outgame/icons/ranger_vest.tres")},
	"tool_belt": {"name": "공구 벨트", "slot": "body", "description": "최대 체력 +4 · 합성 공격 +2", "hp": 4, "attack": 2, "starter": false, "icon": preload("res://resources/outgame/icons/tool_belt.tres")},
	"pearl_necklace": {"name": "진주 목걸이", "slot": "accessory", "description": "최대 체력 +6 · 합성 공격 +1", "hp": 6, "attack": 1, "starter": false, "icon": preload("res://resources/outgame/icons/pearl_necklace.tres")},
	"reed_boots": {"name": "갈대 장화", "slot": "accessory", "description": "최대 체력 +10 · 합성 공격 +0", "hp": 10, "attack": 0, "starter": false, "icon": preload("res://resources/outgame/icons/reed_boots.tres")}
}
const OFFERS := {
	"diving_glove": {"name": "잠수 장갑", "description": "원정 장비", "icon": GEAR["diving_glove"].icon, "daily_limit": 0, "cost": {"gold": 30}, "reward": {"gear": "diving_glove"}},
	"ranger_vest": {"name": "정찰 조끼", "description": "원정 장비", "icon": GEAR["ranger_vest"].icon, "daily_limit": 0, "cost": {"gold": 30}, "reward": {"gear": "ranger_vest"}},
	"tool_belt": {"name": "공구 벨트", "description": "원정 장비", "icon": GEAR["tool_belt"].icon, "daily_limit": 0, "cost": {"gold": 30}, "reward": {"gear": "tool_belt"}},
	"pearl_necklace": {"name": "진주 목걸이", "description": "원정 장비", "icon": GEAR["pearl_necklace"].icon, "daily_limit": 0, "cost": {"gold": 30}, "reward": {"gear": "pearl_necklace"}},
	"reed_boots": {"name": "갈대 장화", "description": "원정 장비", "icon": GEAR["reed_boots"].icon, "daily_limit": 0, "cost": {"gold": 30}, "reward": {"gear": "reed_boots"}}
}
const MAIL := {"welcome": {"name": "정찰대 합류", "sender": "원정대", "body": "새 대원과 보급품이 도착했어요.", "icon": PATROL_ICON, "reward": {"hero": "scout", "gold": 50, "essence": 5}}}
const MISSIONS := {"battle": {"name": "전투 1회 마치기", "icon": PATROL_ICON, "event": "battles", "target": 1, "reward": {"gold": 15, "essence": 2}}}

static func upgrade_cost(level: int) -> Dictionary:
	return {"gold": level * 10, "essence": level * 2}

static func battle_character(id: String, base: CharacterData) -> CharacterData:
	if id != "scout":
		return base
	var scout := base.duplicate() as CharacterData
	scout.display_name = HEROES.scout.name
	scout.sprite = HEROES.scout.icon
	scout.uses_pond_cutout = false
	return scout
