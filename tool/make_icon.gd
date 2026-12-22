extends SceneTree
## Draws the app icon: assets/icon.png and the two layers Android uses.
## godot --path . --rendering-driver opengl3 -s tool/make_icon.gd   (needs a display)


class Art extends Control:
	var layer := 0  # 0 whole, 1 background, 2 foreground
	func _draw() -> void:
		var s := size.x
		var k := 1.0 if layer == 0 else 0.70   # Android crops the outer edge of layers
		if layer != 2:
			draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s, 0), Vector2(s, s), Vector2(0, s)]), PackedColorArray([Color("12243a"), Color("12243a"), Color("2a5d74"), Color("2a5d74")]))
		if layer == 1:
			return
		draw_set_transform(Vector2(s, s) * (1 - k) / 2, 0, Vector2.ONE * s * k)
		for side: float in [-1.0, 1.0]:
			var c := Color("ffe08a", 0.85)
			draw_polygon(PackedVector2Array([Vector2(0.5, 0.27), Vector2(0.5 + side * 0.46, 0.12), Vector2(0.5 + side * 0.46, 0.44)]), PackedColorArray([c, Color(c, 0.05), Color(c, 0.05)]))
		draw_colored_polygon(PackedVector2Array([Vector2(0.36, 0.84), Vector2(0.42, 0.34), Vector2(0.58, 0.34), Vector2(0.64, 0.84)]), Color("f2e8d5"))
		for b: Array in [[0.44, 0.56], [0.68, 0.82]]:
			var a: float = lerpf(0.08, 0.14, (b[0] - 0.34) / 0.5)
			var z: float = lerpf(0.08, 0.14, (b[1] - 0.34) / 0.5)
			draw_colored_polygon(PackedVector2Array([Vector2(0.5 - a, b[0]), Vector2(0.5 + a, b[0]), Vector2(0.5 + z, b[1]), Vector2(0.5 - z, b[1])]), Color("b8402b"))
		draw_rect(Rect2(0.39, 0.33, 0.22, 0.03), Color("1b2430"))
		draw_rect(Rect2(0.44, 0.21, 0.12, 0.12), Color("ffe08a"))
		draw_colored_polygon(PackedVector2Array([Vector2(0.41, 0.21), Vector2(0.5, 0.11), Vector2(0.59, 0.21)]), Color("b8402b"))
		for row in 2:
			var p := PackedVector2Array()
			for i in 25:
				var x := i / 24.0
				p.append(Vector2(x, 0.80 + row * 0.08 + sin(x * TAU * 2 + row * 1.7) * 0.022))
			p.append(Vector2(1, 1))
			p.append(Vector2(0, 1))
			draw_colored_polygon(p, Color("1d4257") if row == 0 else Color("14263a"))


func _initialize() -> void:
	for job: Array in [["icon", 0, 192], ["icon_back", 1, 432], ["icon_front", 2, 432]]:
		var v := SubViewport.new()
		v.size = Vector2i(job[2], job[2])
		v.transparent_bg = true
		v.msaa_2d = Viewport.MSAA_8X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		var a := Art.new()
		a.layer = job[1]
		a.size = v.size
		v.add_child(a)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		v.get_texture().get_image().save_png("res://assets/%s.png" % job[0])
	print("icons saved")
	quit()
