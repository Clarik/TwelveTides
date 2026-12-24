extends SceneTree
## Makes assets/noise.png, the seamless soft noise behind clouds, water and sparks.
## godot --headless --path . -s tool/make_noise.gd

func _initialize() -> void:
	var n := FastNoiseLite.new()
	n.seed = 12
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.022
	n.fractal_octaves = 4
	var i := n.get_seamless_image(256, 256)
	i.convert(Image.FORMAT_L8)
	i.save_png("res://assets/noise.png")
	quit()
