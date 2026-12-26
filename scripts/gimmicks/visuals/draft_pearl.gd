extends Control
## Resolution-independent emblem shared by selection cards and the equipped strip.

const Card = preload("res://scripts/gimmicks/configs/ice_cave_augments.gd").Card
const Config = preload("res://scripts/gimmicks/configs/dungeon_draft_config.gd")
const MINT := Color("85f2d8")
const GOLD := Color("ffda88")
const VIOLET := Color("c7afff")
const CORAL := Color("ffa598")
const BLUE := Color("92dfff")
const STRIKE := -1
const CRITICAL := -2
const BOUNCE := -3
const LEGACY := [STRIKE, CRITICAL, Card.LIGHTNING, BOUNCE, Card.HEAL, Card.STONE]
const INK := Color("113047")
const PEARL := Color("efffff")

var symbol: int = Card.STONE
var accent := Color("8cede0")


static func color_for(card: int, unique: bool = true) -> Color:
	if not unique:
		return Config.CARD_COLORS[card]
	match card:
		Card.HEAL, Card.CLEANUP, Card.SATELLITE:
			return MINT
		Card.SHOTGUN, Card.REVENGE_1, Card.REVENGE_2, Card.RESOLVE, Card.SACRIFICE:
			return CORAL
		Card.COMBO_2, Card.COMBO_3, Card.COMBO_4, Card.BUILDUP:
			return VIOLET
		Card.LIGHTNING:
			return GOLD
	return BLUE


func configure(card: int, is_augment: bool, tint: Color) -> void:
	symbol = card if is_augment else LEGACY[card]
	accent = tint
	queue_redraw()


func _draw() -> void:
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x, size.y) / 100.0)
	if size.x >= 50.0:
		draw_circle(Vector2(0, 3), 46.0, Color("08162f"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 46.0, INK.lerp(accent, 0.21), true, -1.0, true)
		draw_circle(Vector2(0, -4), 41.0, INK.lerp(accent, 0.10), true, -1.0, true)
		draw_circle(Vector2.ZERO, 46.0, Color(accent, 0.72), false, 2.0, true)
		draw_arc(Vector2.ZERO, 40, 3.70, 4.66, 24, Color(PEARL, 0.64), 3.5, true)
		draw_arc(Vector2.ZERO, 40, 0.67, 1.51, 24, Color(accent, 0.65), 2.5, true)
		draw_circle(Vector2(39, -28), 5.0, accent, true, -1.0, true)
		draw_circle(Vector2(44, -40), 2.5, PEARL, true, -1.0, true)
	else:
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x, size.y) / 70.0)
	match symbol:
		Card.STONE:
			_fill([Vector2(0,-27), Vector2(25,-17), Vector2(21,8), Vector2(12,20),
				Vector2(0,28), Vector2(-12,20), Vector2(-21,8), Vector2(-25,-17)])
			_path([Vector2(0,-19), Vector2(0,18)], 4.0, INK)
			_path([Vector2(-16,-12), Vector2(-12,4), Vector2(-8,9)], 3.0, PEARL)
		Card.HEAL, Card.RESOLVE:
			for side in [-1, 1]:
				draw_circle(Vector2(12 * side, -9), 15, accent, true, -1.0, true)
			_fill([Vector2(-23,1), Vector2(0,25), Vector2(23,1), Vector2(0,-11)])
			if symbol == Card.HEAL:
				_path([Vector2(-11,-3), Vector2(11,-3)], 6.0, INK)
				_path([Vector2(0,-14), Vector2(0,8)], 6.0, INK)
			else:
				_path([Vector2(-25,-3), Vector2(-11,-3), Vector2(-4,-13),
					Vector2(4,6), Vector2(9,-3), Vector2(25,-3)], 4.5, INK)
		Card.SATELLITE:
			draw_circle(Vector2.ZERO, 17, accent, true, -1.0, true)
			draw_circle(Vector2(-5,-6), 4.5, PEARL, true, -1.0, true)
			draw_arc(Vector2.ZERO, 27.0, -0.08, 4.84, 48, accent, 3.0, true)
			draw_circle(Vector2(22,-17), 8, PEARL, true, -1.0, true)
		Card.EVOLUTION_1, Card.EVOLUTION_2, Card.EVOLUTION_3:
			var tier := symbol - Card.EVOLUTION_1 + 1
			for index in range(tier):
				var y := 13.0 * (float(index) - (tier - 1) * 0.5)
				_path([Vector2(-21,y + 8), Vector2(0,y - 6), Vector2(21,y + 8)],
					7.0, PEARL if index == 0 else accent)
			if tier == 1:
				_path([Vector2(0,-5), Vector2(0,24)], 6.0, accent)
				_spark(Vector2(0,-20), 7.0)
		Card.LIGHTNING:
			_fill([Vector2(4,-29), Vector2(21,-29), Vector2(5,-6), Vector2(21,-6),
				Vector2(-12,30), Vector2(-3,5), Vector2(-22,5)])
		Card.SHOTGUN:
			for side in [-1, 0, 1]:
				var at := Vector2(side * 22, -23 + absi(side) * 12)
				_path([Vector2(0,21), at], 5.0, accent)
				draw_circle(at, 6.0, PEARL, true, -1.0, true)
		Card.COMBO_2, Card.COMBO_3, Card.COMBO_4:
			var count := symbol - Card.COMBO_2 + 2
			for index in range(count):
				var angle := TAU * index / count - (PI * 0.5 if count == 3 else 0.0)
				var at := Vector2.from_angle(angle) * 17.0
				draw_circle(at, 12.0, accent, false, 5.0, true)
			_spark(Vector2.ZERO, 8.0)
		Card.BUILDUP:
			for step in range(-1, 2):
				var y := step * 13.0
				_path([Vector2(-23,y - 4), Vector2(0,y + 8), Vector2(23,y - 4)],
					6.5, PEARL if step == -1 else accent)
		Card.CLEANUP:
			_path([Vector2(-26,14), Vector2(-16,19), Vector2(0,12),
				Vector2(14,18), Vector2(26,12)], 5.0, accent)
			_spark(Vector2(-7,-7), 17.0)
			_spark(Vector2(15,-19), 8.0)
		Card.REVENGE_1, Card.REVENGE_2:
			draw_arc(Vector2(0,2), 21, -PI * 0.5, 2.67, 36, accent, 6.0, true)
			_fill([Vector2(-23,-19), Vector2(2,-31), Vector2(2,-6)])
			if symbol == Card.REVENGE_2:
				_spark(Vector2.ZERO, 10.0)
		Card.SACRIFICE:
			_fill([Vector2(0,-28), Vector2(18,1), Vector2(18,12), Vector2(12,21),
				Vector2(0,26), Vector2(-12,21), Vector2(-18,12), Vector2(-18,1)])
			_spark(Vector2(0,6), 12.0)
		STRIKE:
			_path([Vector2(-19,19), Vector2(18,-18)], 9.0, accent)
			_path([Vector2(-23,0), Vector2(0,23)], 6.0, PEARL)
			_fill([Vector2(8,-19),Vector2(26,-26),Vector2(19,-8)])
		CRITICAL:
			_spark(Vector2.ZERO, 28.0)
			_spark(Vector2(19,-19), 9.0)
		BOUNCE:
			_path([Vector2(-25,-12), Vector2(0,16), Vector2(21,-17)], 6.0, accent)
			_fill([Vector2(6,-19),Vector2(26,-24),Vector2(24,-3)])


func _path(points: Array[Vector2], width: float, tint: Color) -> void:
	draw_polyline(PackedVector2Array(points), tint, width, true)


func _fill(points: Array[Vector2], tint := Color.TRANSPARENT) -> void:
	if tint == Color.TRANSPARENT:
		tint = accent
	draw_colored_polygon(PackedVector2Array(points), tint)
	points.append(points.front())
	_path(points, 1.5, tint)


func _spark(at: Vector2, radius: float) -> void:
	var points: Array[Vector2] = []
	for index in range(8):
		var length := radius if index % 2 == 0 else radius * 0.38
		points.append(at + Vector2.from_angle(index * PI / 4.0) * length)
	_fill(points, PEARL)
