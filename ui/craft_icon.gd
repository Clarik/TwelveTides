extends RefCounted
## The four craft symbols, drawn around `at` inside a square of side `s`.


static func draw(ci: CanvasItem, craft: int, at: Vector2, s: float, color: Color) -> void:
	var u := s / 2.0
	var w := maxf(1.5, s * 0.10)
	match craft:
		0:  # Harpoon: shaft with a barbed head
			ci.draw_line(at + Vector2(-0.78, 0.78) * u, at + Vector2(0.45, -0.45) * u, color, w, true)
			ci.draw_colored_polygon(_pts(at, u, [[0.95, -0.95], [0.72, -0.02], [0.42, -0.42], [0.02, -0.72]]), color)
			ci.draw_line(at + Vector2(-0.80, 0.36) * u, at + Vector2(-0.36, 0.80) * u, color, w, true)
		1:  # Lamp: a lantern with a flame-shaped window
			ci.draw_arc(at + Vector2(0, -0.62) * u, 0.24 * u, PI, TAU, 12, color, w * 0.8, true)
			ci.draw_colored_polygon(_pts(at, u, [[-0.46, -0.60], [0.46, -0.60], [0.34, -0.36], [-0.34, -0.36]]), color)
			ci.draw_colored_polygon(_pts(at, u, [[-0.36, -0.28], [-0.10, -0.28], [-0.20, 0.10], [-0.10, 0.52], [-0.52, 0.52]]), color)
			ci.draw_colored_polygon(_pts(at, u, [[0.36, -0.28], [0.10, -0.28], [0.20, 0.10], [0.10, 0.52], [0.52, 0.52]]), color)
			ci.draw_colored_polygon(_pts(at, u, [[-0.62, 0.62], [0.62, 0.62], [0.52, 0.92], [-0.52, 0.92]]), color)
			ci.draw_circle(at + Vector2(0, 0.14) * u, 0.13 * u, color)
		2:  # Anchor
			ci.draw_arc(at + Vector2(0, -0.70) * u, 0.19 * u, 0, TAU, 18, color, w * 0.9, true)
			ci.draw_line(at + Vector2(0, -0.50) * u, at + Vector2(0, 0.84) * u, color, w, true)
			ci.draw_line(at + Vector2(-0.42, -0.26) * u, at + Vector2(0.42, -0.26) * u, color, w, true)
			ci.draw_arc(at + Vector2(0, 0.10) * u, 0.74 * u, 0.12 * PI, 0.88 * PI, 22, color, w * 1.15, true)
			ci.draw_colored_polygon(_pts(at, u, [[-0.94, 0.12], [-0.42, 0.34], [-0.80, 0.62]]), color)
			ci.draw_colored_polygon(_pts(at, u, [[0.94, 0.12], [0.42, 0.34], [0.80, 0.62]]), color)
		3:  # Bell
			var p := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				p.append(at + Vector2(cos(a) * 0.46, sin(a) * 0.50 - 0.16) * u)
			p.append_array(_pts(at, u, [[0.54, 0.24], [0.80, 0.50], [-0.80, 0.50], [-0.54, 0.24]]))
			ci.draw_colored_polygon(p, color)
			ci.draw_circle(at + Vector2(0, 0.70) * u, 0.17 * u, color)
			ci.draw_arc(at + Vector2(0, -0.74) * u, 0.13 * u, 0, TAU, 14, color, w * 0.7, true)


static func _pts(at: Vector2, u: float, list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in list:
		out.append(at + Vector2(p[0], p[1]) * u)
	return out
