extends RefCounted

# Titles, visual accents and the first tactical cue. Gameplay values live in the level resources.
const ROUTES := {
	"res://resources/levels/test_ice_cave_roguelike.tres": {
		"title": "얼음 동굴", "short_name": "얼음 동굴", "accent": Color("9beaff"),
		"threat": "빙결과 역류", "tip": "얼음을 깨면 폭발 피해를 보스에게 돌려줘요"
	},
	"res://resources/levels/test_amber_hive.tres": {
		"title": "호박빛 벌집", "short_name": "벌집", "accent": Color("ffcf70"),
		"threat": "벌집 돌격대", "tip": "연쇄 합성으로 돌진을 저지하세요"
	},
	"res://resources/levels/test_drowned_belfry.tres": {
		"title": "물에 잠긴 종루", "short_name": "종루", "accent": Color("99efeb"),
		"threat": "교차 타종", "tip": "두 번째 종이 울리기 전 작은 방울도 정리하세요"
	},
	"res://resources/levels/test_glowcap_house.tres": {
		"title": "반딧갓 온실", "short_name": "온실", "accent": Color("ffc1be"),
		"threat": "포자 회복", "tip": "남은 포자가 보스의 체력을 회복시켜요"
	}
}
