class_name PaletteAtlas
extends RefCounted
## CC0 voxel palette → texture atlas with hand-built per-cell mip chain.
## Base 288x288 = 16x16 cells, 18px stride (16px inner + 1px gutter).
## Mips are resampled inside each cell only, so high mip levels never mix
## colors of neighbouring palette entries.

const CELLS: int = 16
const STRIDE: int = 18
const INNER: int = 16
const BASE_SIZE: int = CELLS * STRIDE
const MAX_ATLASES: int = 8

static var cache: Dictionary = {}


static func get_atlas(palette: PackedByteArray) -> ImageTexture:
	var key: String = str(_hash_bytes(palette))
	if cache.has(key):
		cache[key]["last_used"] = Time.get_ticks_msec()
		return cache[key]["texture"] as ImageTexture
	var texture: ImageTexture = build(palette)
	cache[key] = {"texture": texture, "last_used": Time.get_ticks_msec()}
	_evict()
	return texture


static func build(palette: PackedByteArray) -> ImageTexture:
	var base := Image.create(BASE_SIZE, BASE_SIZE, true, Image.FORMAT_RGBA8)
	for index in range(1, 256):
		var o: int = index * 4
		var color := Color(0.6, 0.6, 0.62, 1.0)
		if palette.size() >= o + 4:
			color = Color(palette[o] / 255.0, palette[o + 1] / 255.0,
					palette[o + 2] / 255.0, 1.0)
		_fill_cell(base, index, color)
	base.generate_mipmaps()
	var chain: Array[Image] = build_mip_chain(base)
	var data: PackedByteArray = base.get_data()
	for level in range(1, chain.size()):
		var offset: int = base.get_mipmap_offset(level)
		var mip_data: PackedByteArray = chain[level].get_data()
		for i in range(mip_data.size()):
			if offset + i < data.size():
				data[offset + i] = mip_data[i]
	base.set_data(base.get_width(), base.get_height(), true, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(base)


static func build_mip_chain(base: Image) -> Array[Image]:
	var chain: Array[Image] = []
	var w: int = base.get_width()
	var h: int = base.get_height()
	while w > 0 and h > 0:
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for cy in range(CELLS):
			for cx in range(CELLS):
				var x0: int = int(floor(float(cx * w) / float(CELLS)))
				var x1: int = maxi(x0 + 1, int(floor(float((cx + 1) * w) / float(CELLS))))
				var y0: int = int(floor(float(cy * h) / float(CELLS)))
				var y1: int = maxi(y0 + 1, int(floor(float((cy + 1) * h) / float(CELLS))))
				var sx0: int = cx * STRIDE
				var sy0: int = cy * STRIDE
				for y in range(y0, mini(y1, h)):
					var sy: int = sx_clamp(sy0, int(round(float(y - y0) * float(STRIDE) / float(y1 - y0))), STRIDE)
					for x in range(x0, mini(x1, w)):
						var sx: int = sx_clamp(sx0, int(round(float(x - x0) * float(STRIDE) / float(x1 - x0))), STRIDE)
						img.set_pixel(x, y, base.get_pixel(sx, sy))
		chain.append(img)
		w = w / 2
		h = h / 2
	return chain


static func sx_clamp(start: int, offset: int, span: int) -> int:
	return start + clampi(offset, 0, span - 1)


static func _fill_cell(img: Image, index: int, color: Color) -> void:
	var cell: int = index % CELLS
	var row: int = index / CELLS
	var ox: int = cell * STRIDE + 1
	var oy: int = row * STRIDE + 1
	for y in range(INNER):
		for x in range(INNER):
			img.set_pixel(ox + x, oy + y, color)
	# 1px gutter: replicate cell edge, never neighbour cell.
	for x in range(INNER):
		img.set_pixel(ox + x, oy - 1, img.get_pixel(ox + x, oy))
		img.set_pixel(ox + x, oy + INNER, img.get_pixel(ox + x, oy + INNER - 1))
	for y in range(-1, INNER + 1):
		img.set_pixel(ox - 1, oy + y, img.get_pixel(ox, oy + clampi(y, 0, INNER - 1)))
		img.set_pixel(ox + INNER, oy + y, img.get_pixel(ox + INNER - 1, oy + clampi(y, 0, INNER - 1)))


static func _hash_bytes(data: PackedByteArray) -> int:
	var h: int = 0
	for b in data:
		h = (h * 31 + b) & 0x7FFFFFFF
	return h


static func palette_key(palette: PackedByteArray) -> String:
	return str(_hash_bytes(palette))


static func clear_cache() -> void:
	cache.clear()


static func _evict() -> void:
	if cache.size() <= MAX_ATLASES:
		return
	var oldest_key: String = ""
	var oldest: int = INT64_MAX
	for key in cache.keys():
		var t: int = int(cache[key]["last_used"])
		if t < oldest:
			oldest = t
			oldest_key = String(key)
	if not oldest_key.is_empty():
		cache.erase(oldest_key)
