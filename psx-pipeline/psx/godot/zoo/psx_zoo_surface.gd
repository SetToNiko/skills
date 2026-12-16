class_name PsxZooSurface
## Code-made sample textures for the Zoo's material exhibit (surface layers): a flat albedo with a little grain
## and a tangent-space normal map (OpenGL Y+, like the baked <tex>_n.png) from a simple height pattern.


static func albedo(c: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for y in size:
		for x in size:
			var k := 1.0 + rng.randf_range(-0.05, 0.05)
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	return ImageTexture.create_from_image(img)


static func height(kind: String, x: int, y: int, size: int) -> float:
	match kind:
		"bricks":
			var row := y / 8
			var xo := (x + (4 if row % 2 == 1 else 0)) % 16
			return 0.0 if y % 8 == 0 or xo == 0 else 1.0
		"planks":
			return 0.0 if x % 8 == 0 else 0.7 + 0.3 * sin(float(y) * 0.7 + float(x / 8) * 2.0)
		"ribs":
			return 0.5 + 0.5 * sin(float(y) * TAU / 6.0)
		"seams":
			return 0.0 if x % 16 == 0 or y % 16 == 0 else 1.0
		"weave":
			return 1.0 if (x / 2 + y / 2) % 2 == 0 else 0.4
		_:
			var h := hash(Vector2i(x, y)) % 1000
			return float(h) / 1000.0 * 0.6 + (0.4 if (x / 4 + y / 4) % 3 == 0 else 0.0)


static func normal(kind: String, size: int, strength: float = 2.0) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var dx := height(kind, (x + 1) % size, y, size) - height(kind, (x - 1 + size) % size, y, size)
			var dy := height(kind, x, (y + 1) % size, size) - height(kind, x, (y - 1 + size) % size, size)
			# image y runs down; OpenGL Y+ wants green = up: n = (-dh/dx, +dh/dy_down, 1)
			var n := Vector3(-dx * strength, dy * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(img)
