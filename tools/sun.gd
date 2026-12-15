extends SceneTree
# Prints the direction of the brightest point of textures/sky.hdr (main.gd uses it for the sun).
#   godot --headless --path . -s tools/sun.gd

func _init() -> void:
	var im := Image.load_from_file("res://textures/sky.hdr")
	im.resize(512, 256, Image.INTERPOLATE_BILINEAR)
	var best := -1.0
	var p := Vector2i()
	for y in 256:
		for x in 512:
			var l := im.get_pixel(x, y).get_luminance()
			if l > best:
				best = l
				p = Vector2i(x, y)
	var a := (p.x + 0.5) / 512.0 * TAU
	var t := (p.y + 0.5) / 256.0 * PI
	print("SUN ", Vector3(sin(a) * sin(t), cos(t), -cos(a) * sin(t)))
	quit()
