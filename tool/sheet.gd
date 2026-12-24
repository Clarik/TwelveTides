extends SceneTree
## Puts pictures side by side: godot --headless --path . -s tool/sheet.gd -- out.png height a.png b.png ...

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var h := a[1].to_int()
	var list: Array[Image] = []
	var w := 0
	for f in a.slice(2):
		var i := Image.load_from_file(f)
		i.convert(Image.FORMAT_RGB8)
		i.resize(int(float(i.get_width()) * h / i.get_height()), h, Image.INTERPOLATE_LANCZOS)
		list.append(i)
		w += i.get_width() + 8
	var out := Image.create(w - 8, h, false, Image.FORMAT_RGB8)
	out.fill(Color.WHITE)
	var x := 0
	for i in list:
		out.blit_rect(i, Rect2i(Vector2i.ZERO, i.get_size()), Vector2i(x, 0))
		x += i.get_width() + 8
	out.save_png(a[0])
	quit()
