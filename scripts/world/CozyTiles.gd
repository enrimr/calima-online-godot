extends RefCounted
class_name CozyTiles

## Texturas de terreno con el mismo estilo "cozy" pixel-art que el cliente web
## (portado de calima-online-client/js/graphics/sprites/CozyTerrain.js):
## misma paleta, mismo hash determinista y mismas variantes por casilla, para
## que un mapa se vea igual en web y en Godot. Se generan una vez y se cachean.

const PX := 2  # tamaño del "píxel" del pixel-art (en píxeles reales)

const PALETTE := {
	"grass": "6aa84f", "grassDark": "5a9442", "grassLight": "82bf5e", "grassBlade": "4f8638",
	"flowerWhite": "f4f1de", "flowerYellow": "f2d36b", "flowerLilac": "c3a6d8", "pebble": "9a9a8e",
	"water": "4a7fc8", "waterDark": "3f6fb5", "waterLight": "8db8ec", "foam": "d8ecf7",
	"dirt": "c19a6b", "dirtDark": "a98258", "dirtLight": "d4b085",
	"leaf": "4c8f3c", "leafDark": "2f6430", "leafLight": "6fb04f", "leafOutline": "244a26",
	"rock": "a3a6a0", "rockDark": "7c7f7a", "rockLight": "c9cbc4",
	"wood": "9c6a3c", "woodDark": "6e4526", "woodLight": "c08a52",
	"sand": "e6d29c", "sandDark": "d4bd84", "sandLight": "f3e6bd",
}

const M32 := 0xFFFFFFFF

static var _cache: Dictionary = {}

## Multiplicación de 32 bits con desbordamiento (Math.imul de JS, sin signo)
static func _imul(a: int, b: int) -> int:
	a &= M32
	b &= M32
	var lo := (a * (b & 0xFFFF)) & M32
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & M32

## Igual que hash2() de CozyTerrain.js → [0, 1)
static func hash2(x: int, y: int, seed: int = 0) -> float:
	var h := (_imul(x, 374761393) + _imul(y, 668265263) + _imul(seed, 2147483647)) & M32
	h = _imul(h ^ (h >> 13), 1274126177)
	h ^= h >> 16
	return float(h) / 4294967296.0

static func _c(key: String) -> Color:
	return Color(PALETTE[key])

static func _px(img: Image, cx: int, cy: int, col: Color) -> void:
	img.fill_rect(Rect2i(cx * PX, cy * PX, PX, PX), col)

static func _blend_px(img: Image, cx: int, cy: int, col: Color) -> void:
	for yy in PX:
		for xx in PX:
			var p := Vector2i(cx * PX + xx, cy * PX + yy)
			img.set_pixelv(p, img.get_pixelv(p).blend(col))

static func _new_image(fill: Color = Color(0, 0, 0, 0)) -> Image:
	var ts := GameConfig.TILE_SIZE
	var img := Image.create(ts, ts, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	return img

# ── Casillas base ────────────────────────────────────────────────────────────

static func paint_grass(seed: int, decor: String) -> Image:
	var img := _new_image(_c("grass"))
	var n := GameConfig.TILE_SIZE / PX
	for cy in n:
		for cx in n:
			var r := hash2(cx, cy, seed)
			if r < 0.06:
				_px(img, cx, cy, _c("grassDark"))
			elif r > 0.97:
				_px(img, cx, cy, _c("grassLight"))
	for i in 9:
		var cx := int(hash2(i, 1, seed) * n)
		var cy := int(hash2(i, 2, seed) * (n - 2))
		var light := hash2(i, 3, seed) > 0.4
		var col := _c("grassLight") if light else _c("grassBlade")
		_px(img, cx, cy, col)
		_px(img, cx, cy + 1, col)
		if light:
			_px(img, cx, cy + 2, _c("grassBlade"))
	if decor == "flowers":
		var colors := [_c("flowerWhite"), _c("flowerYellow"), _c("flowerLilac")]
		var col: Color = colors[int(hash2(7, 7, seed) * colors.size())]
		for i in 3:
			var cx := 3 + int(hash2(i, 11, seed) * (n - 6))
			var cy := 3 + int(hash2(i, 12, seed) * (n - 6))
			_px(img, cx, cy, col)
			_px(img, cx, cy + 1, _c("grassBlade"))
	elif decor == "pebbles":
		for i in 2:
			_px(img, 2 + int(hash2(i, 21, seed) * (n - 4)), 2 + int(hash2(i, 22, seed) * (n - 4)), _c("pebble"))
	return img

static func paint_speckled(seed: int, base: Color, dark: Color, light: Color) -> Image:
	var img := _new_image(base)
	var n := GameConfig.TILE_SIZE / PX
	for cy in n:
		for cx in n:
			var r := hash2(cx, cy, seed)
			if r < 0.14:
				_px(img, cx, cy, dark)
			elif r > 0.93:
				_px(img, cx, cy, light)
	return img

static func paint_water(seed: int) -> Image:
	var img := _new_image(_c("water"))
	var n := GameConfig.TILE_SIZE / PX
	for cy in n:
		for cx in n:
			if hash2(cx, cy, seed) < 0.05:
				_px(img, cx, cy, _c("waterDark"))
	for i in 2:
		if hash2(i, 31, seed) < 0.35:
			continue
		var cx := 2 + int(hash2(i, 32, seed) * (n - 6))
		var cy := 2 + int(hash2(i, 33, seed) * (n - 4))
		var diag := hash2(i, 34, seed) > 0.5
		for k in 3:
			_px(img, cx + k, cy + (k if diag else 0), _c("waterLight"))
	return img

## Árbol redondo con contorno, sombra y luz (transparente fuera de la copa)
static func paint_tree() -> Image:
	var img := _new_image()
	var n := GameConfig.TILE_SIZE / PX
	var s := n / 16.0
	var cxc := 7.5 * s
	var cyc := 6.5 * s
	var r := 6.6 * s
	for cy in n:
		for cx in n:
			if pow((cx - 8.5 * s) / (5.5 * s), 2) + pow((cy - 13.5 * s) / (2 * s), 2) <= 1.0:
				_blend_px(img, cx, cy, Color(0, 0, 0, 0.22))
	for cy in range(int(floor(11 * s)), int(floor(14.5 * s))):
		for cx in range(int(floor(6.5 * s)), int(ceil(9 * s))):
			_px(img, cx, cy, _c("woodLight") if cx == int(floor(6.5 * s)) else _c("woodDark"))
	for cy in n:
		for cx in n:
			var dx := cx + 0.5 - cxc
			var dy := cy + 0.5 - cyc
			var dist := Vector2(dx, dy).length() + (hash2(cx, cy, 77) - 0.5) * 0.9
			if dist > r:
				continue
			var col := _c("leaf")
			if dist > r - 1:
				col = _c("leafOutline")
			elif dx + dy > r * 0.55:
				col = _c("leafDark")
			elif dx + dy < -r * 0.45 and hash2(cx, cy, 78) > 0.25:
				col = _c("leafLight")
			elif hash2(cx, cy, 79) < 0.08:
				col = _c("leafDark")
			_px(img, cx, cy, col)
	return img

## Roca redondeada con sombra (transparente alrededor)
static func paint_boulder(base_key: String = "rock") -> Image:
	var img := _new_image()
	var n := GameConfig.TILE_SIZE / PX
	var s := n / 16.0
	var base := _c(base_key)
	var dark := _c(base_key + "Dark") if PALETTE.has(base_key + "Dark") else base.darkened(0.25)
	var light := _c(base_key + "Light") if PALETTE.has(base_key + "Light") else base.lightened(0.25)
	for cy in n:
		for cx in n:
			var dx := (cx + 0.5 - 8 * s) / (5.5 * s)
			var dy := (cy + 0.5 - 9 * s) / (4.2 * s)
			var e := dx * dx + dy * dy + (hash2(cx, cy, 88) - 0.5) * 0.15
			if e > 1.0:
				if pow((cx + 0.5 - 8.8 * s) / (5.8 * s), 2) + pow((cy + 0.5 - 12.5 * s) / (2 * s), 2) <= 1.0:
					_blend_px(img, cx, cy, Color(0, 0, 0, 0.2))
				continue
			var col := base
			if e > 0.78:
				col = dark
			elif dy < -0.3 and dx < 0.2:
				col = light
			elif dy > 0.45:
				col = dark
			_px(img, cx, cy, col)
	return img

static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

static func _ensure() -> void:
	if not _cache.is_empty():
		return
	var grass: Array = []
	for i in 6:
		grass.append(_tex(paint_grass(100 + i, "")))
	for i in 3:
		grass.append(_tex(paint_grass(200 + i, "flowers")))
	grass.append(_tex(paint_grass(300, "pebbles")))
	_cache.grass = grass
	_cache.water = [0, 1, 2, 3].map(func(i): return _tex(paint_water(400 + i)))
	_cache.path = [0, 1, 2].map(func(i): return _tex(paint_speckled(500 + i, _c("dirt"), _c("dirtDark"), _c("dirtLight"))))
	_cache.sand = [0, 1, 2].map(func(i): return _tex(paint_speckled(600 + i, _c("sand"), _c("sandDark"), _c("sandLight"))))
	_cache.tree = _tex(paint_tree())
	_cache.boulder = _tex(paint_boulder())

## Igual que pickVariant() de la web: hierba 88% lisa, 9% flores, 3% piedras
static func pick_variant(variants: Array, x: int, y: int) -> Texture2D:
	if variants.is_empty():
		return null
	if variants.size() >= 10:
		var r := hash2(x, y, 9)
		if r < 0.88:
			return variants[int(hash2(x, y, 1) * 6)]
		if r < 0.97:
			return variants[6 + int(hash2(x, y, 2) * 3)]
		return variants[9]
	return variants[int(hash2(x, y, 3) * variants.size())]

## Textura de suelo para la casilla, o null si se dibuja con color plano.
## Igual que en la web: árboles, rocas y murallas llevan hierba debajo; palmeras y
## cactus, arena.
static func base_texture(tile: int, x: int, y: int) -> Texture2D:
	_ensure()
	match tile:
		0, 2, 3, 34, 39, 40: return pick_variant(_cache.grass, x, y)
		1: return pick_variant(_cache.water, x, y)
		8: return pick_variant(_cache.path, x, y)
		20, 21, 26, 27, 28, 41, 42: return pick_variant(_cache.sand, x, y)
		_: return null

## Objeto que va encima del suelo (árbol / roca), o null
static func top_texture(tile: int) -> Texture2D:
	_ensure()
	match tile:
		3: return _cache.tree
		2: return _cache.boulder
		_: return null
