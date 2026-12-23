extends SceneTree
## Draws every beast and suit symbol on one sheet: shots/gallery.png
## godot --path . -s tool/gallery.gd   (needs a display)

const Art := preload("res://ui/beast_art.gd")
const Icon := preload("res://ui/suit_icon.gd")
const Palette := preload("res://ui/palette.gd")
const Beasts := preload("res://engine/beasts.gd")


class Sheet extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.DEEP)
		for id in 12:
			draw_set_transform(Vector2(200 + (id % 4) * 390, 210 + (id / 4) * 380))
			Art.draw(self, id, 0.8)
			draw_string(ThemeDB.fallback_font, Vector2(-90, 196), Beasts.NAMES[id], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.PAPER)
		for k in 5:
			draw_set_transform(Vector2(100 + k * 310, 1210))
			draw_rect(Rect2(-60, -60, 120, 120), Palette.PAPER)
			Icon.draw(self, k, Vector2.ZERO, 84, Palette.SUIT[k] if k < 4 else Palette.INK)
			Icon.draw(self, k, Vector2(110, 0), 34, Palette.SUIT_LIGHT[k] if k < 4 else Palette.GOLD)


func _initialize() -> void:
	var v := SubViewport.new()
	v.size = Vector2i(1570, 1290)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var s := Sheet.new()
	s.size = v.size
	v.add_child(s)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("res://shots/gallery.png")
	print("saved")
	quit()
