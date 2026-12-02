extends Control

var symbol := ""
var ink := Color.WHITE


func configure(id: String, color: Color, extent: float) -> void:
	symbol = id
	ink = color
	custom_minimum_size = Vector2.ONE * extent
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var factor := minf(size.x, size.y) / 32.0
	draw_set_transform((size - Vector2.ONE * 32.0 * factor) * 0.5, 0.0, Vector2.ONE * factor)
	match symbol:
		"home":
			_line([Vector2(2, 25), Vector2(16, 5), Vector2(30, 25), Vector2(2, 25)])
			_line([Vector2(10, 25), Vector2(16, 16), Vector2(22, 25)])
		"heroes":
			draw_arc(Vector2(16, 17), 9, 0, TAU, 32, ink, 2.2, true)
			for side: int in [-1, 1]:
				var base := Vector2(16 + side * 9, 17)
				for offset: int in [-5, 0, 5]:
					draw_line(base, base + Vector2(side * 6, offset), ink, 2.1, true)
				draw_circle(Vector2(16 + 4 * side, 16), 1.4, ink, true, -1, true)
		"gear":
			_line([Vector2(5, 11), Vector2(12, 6), Vector2(13, 10), Vector2(19, 10),
				Vector2(20, 6), Vector2(27, 11), Vector2(25, 17), Vector2(22, 16),
				Vector2(22, 26), Vector2(10, 26), Vector2(10, 16), Vector2(7, 17), Vector2(5, 11)])
		"training":
			_line([Vector2(5, 25), Vector2(5, 19), Vector2(11, 19), Vector2(11, 14),
				Vector2(17, 14), Vector2(17, 9), Vector2(23, 9)])
			_line([Vector2(19, 5), Vector2(25, 5), Vector2(25, 11)])
			draw_line(Vector2(17, 13), Vector2(25, 5), ink, 2.2, true)
			draw_line(Vector2(4, 26), Vector2(27, 26), ink, 2.2, true)
		"shop":
			_line([Vector2(3, 13), Vector2(7, 6), Vector2(25, 6), Vector2(29, 13),
				Vector2(29, 15), Vector2(3, 15), Vector2(3, 13)])
			_line([Vector2(6, 16), Vector2(6, 26), Vector2(26, 26), Vector2(26, 16)])
			draw_line(Vector2(16, 18), Vector2(16, 26), ink, 2.2, true)
		"mail":
			draw_rect(Rect2(3, 7, 26, 18), ink, false, 2.2, true)
			_line([Vector2(4, 8), Vector2(16, 18), Vector2(28, 8)])
		"missions":
			_line([Vector2(11, 6), Vector2(6, 6), Vector2(6, 28), Vector2(26, 28),
				Vector2(26, 6), Vector2(21, 6)])
			draw_rect(Rect2(11, 3, 10, 6), ink, false, 2.2, true)
			_line([Vector2(10, 18), Vector2(14, 22), Vector2(22, 13)])
		"patrol":
			draw_arc(Vector2(16, 16), 13, 0, TAU, 40, ink, 2.2, true)
			_line([Vector2(21, 9), Vector2(18, 19), Vector2(10, 23),
				Vector2(14, 13), Vector2(21, 9)])
		"back":
			_line([Vector2(20, 6), Vector2(10, 16), Vector2(20, 26)])


func _line(points: PackedVector2Array) -> void:
	draw_polyline(points, ink, 2.2, true)
