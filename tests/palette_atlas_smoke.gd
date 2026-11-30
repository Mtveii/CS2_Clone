extends SceneTree
## Atlas 288x288, hand-built per-cell mips, explicit filter path and LRU.

const Atlas = preload("res://shared/voxel/palette_atlas.gd")

var failures: int = 0


func _check(c: bool, m: String) -> void:
	if c:
		print("[ok]   ", m)
	else:
		failures += 1
		push_error("[fail] " + m)


func _chessboard_palette() -> PackedByteArray:
	var p := PackedByteArray()
	for i in range(256):
		p.append(50); p.append(50); p.append(50); p.append(255)
	p[4] = 220; p[5] = 30; p[6] = 50
	p[8] = 30; p[9] = 220; p[10] = 50
	return p


func _mip_image(img: Image, level: int) -> Image:
	var w: int = maxi(1, img.get_width() >> level)
	var h: int = maxi(1, img.get_height() >> level)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var src: PackedByteArray = img.get_data()
	var off: int = img.get_mipmap_offset(level)
	var data: PackedByteArray = out.get_data()
	for i in range(mini(data.size(), src.size() - off)):
		data[i] = src[off + i]
	out.set_data(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8, data)
	return out


func _init() -> void:
	Atlas.clear_cache()
	var palette := _chessboard_palette()
	var tex: ImageTexture = Atlas.get_atlas(palette)
	var img := tex.get_image()
	_check(img.get_size() == Vector2i(288, 288), "base atlas 288x288")
	_check(img.get_mipmap_count() >= 3, "mip chain present (%d)" % img.get_mipmap_count())
	var mip1 := _mip_image(img, 1)
	_check(mip1.get_size() == Vector2i(144, 144), "mip1 144x144")
	var mip2 := _mip_image(img, 2)
	_check(mip2.get_size() == Vector2i(72, 72), "mip2 72x72")
	# Per-cell no bleeding: cell 0 (red) center must be closer to red than blue,
	# cell 1 (blue) center must be closer to blue; both checked on mip1/mip2.
	for level in [1, 2]:
		var m := mip1 if level == 1 else mip2
		for cell in [1, 2]:
			var cx: int = int((float(cell) + 0.5) * float(m.get_width()) / 16.0)
			var cy: int = int(0.5 * float(m.get_height()) / 16.0)
			var c := m.get_pixel(cx, cy)
			var red := Color(220 / 255.0, 30 / 255.0, 50 / 255.0)
			var blue := Color(30 / 255.0, 220 / 255.0, 50 / 255.0)
			var own := red if cell == 1 else blue
			var other := blue if cell == 1 else red
			var d_own: float = absf(c.r - own.r) + absf(c.g - own.g) + absf(c.b - own.b)
			var d_other: float = absf(c.r - other.r) + absf(c.g - other.g) + absf(c.b - other.b)
			_check(d_own < d_other,
				"mip%d cell%d no neighbour bleed" % [level, cell])
	# LRU: 10 distinct palettes → at most MAX_ATLASES cached.
	for i in range(10):
		var p := _chessboard_palette()
		p[0] = i
		Atlas.get_atlas(p)
	_check(Atlas.cache.size() <= Atlas.MAX_ATLASES,
		"LRU evicts old atlases (%d/%d)" % [Atlas.cache.size(), Atlas.MAX_ATLASES])
	Atlas.clear_cache()
	print("RESULT: PASS" if failures == 0 else "RESULT: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
