extends RefCounted

# Three independent pearls per route. Only victories count. No currency is granted.
const CHAIN_TARGET := 3
const ROUTES := {
	"res://resources/levels/test_ice_cave_roguelike.tres": {
		"pace": 45,
		"title": "얼음 동굴", "short_name": "얼음 동굴", "accent": Color("9beaff"),
		"threat": "빙결과 역류", "tip": "얼음을 깨면 폭발 피해를 보스에게 돌려줘요"
	},
	"res://resources/levels/test_amber_hive.tres": {
		"pace": 35,
		"title": "호박빛 벌집", "short_name": "벌집", "accent": Color("ffcf70"),
		"threat": "벌집 돌격대", "tip": "연쇄 합성으로 돌진을 저지하세요"
	},
	"res://resources/levels/test_drowned_belfry.tres": {
		"pace": 36,
		"title": "물에 잠긴 종루", "short_name": "종루", "accent": Color("99efeb"),
		"threat": "교차 타종", "tip": "두 번째 종이 울리기 전 작은 방울도 정리하세요"
	},
	"res://resources/levels/test_glowcap_house.tres": {
		"pace": 30,
		"title": "반딧갓 온실", "short_name": "온실", "accent": Color("ffc1be"),
		"threat": "포자 회복", "tip": "남은 포자가 보스의 체력을 회복시켜요"
	}
}


static func pearls(path: String, record: Dictionary) -> int:
	if not ROUTES.has(path) or not record.get("won", false):
		return 0
	var turns := int(record.get("best_turns", 0))
	var swift := turns > 0 and turns <= int(ROUTES[path].pace)
	return 1 + int(swift) + int(int(record.get("best_combo", 0)) >= CHAIN_TARGET)


static func next_target(path: String, record: Dictionary) -> String:
	if not ROUTES.has(path):
		return ""
	var turns := int(record.get("best_turns", 0))
	var pace := int(ROUTES[path].pace)
	if not record.get("won", false):
		return "보스를 쓰러뜨리면 첫 진주를 얻어요"
	if int(record.get("best_combo", 0)) < CHAIN_TARGET:
		return "한 번에 %d연쇄 이상 만들고 승리하세요" % CHAIN_TARGET
	if turns == 0 or turns > pace:
		return "%d턴 안에 보스를 쓰러뜨리세요" % pace
	return "진주를 모두 모았어요! 최단 기록은 %d턴이에요" % turns
