extends RefCounted
class_name CozyTrees

## Árboles grandes (1,5 × 2 casillas) con el mismo pixel-art que el cliente web
## (portado de calima-online-client/js/graphics/sprites/CozyObjects.js):
## 3 robles con paletas distintas + 1 roble extra, un pino y 2 árboles secos.
## Misma elección determinista por casilla (hash2) y mismo desplazamiento, para
## que un bosque se vea igual en web y en Godot.

const PX := CozyTiles.PX
const ART_W := 24
const ART_H := 32

## Paletas de copa: [contorno, oscuro, medio, claro, brillo]
const LEAF_PALETTES := [
	["244a26", "2f6430", "4c8f3c", "6fb04f", "97cf6a"],  # roble
	["1f3f2a", "2a5a37", "3f7d45", "5d9e55", "82bd6a"],  # verde profundo
	["3a4a1e", "56702a", "7d9a36", "a3bd4c", "c9db74"],  # verde amarillento
]
const PINE_PALETTE := ["173a2c", "1f5039", "2e6b47", "46895a", "6aa877"]
const TRUNK := {"outline": "3e2716", "dark": "5e3b22", "mid": "7f5232", "light": "a0703f"}
const SHADOW := Color(0, 0, 0, 0.25)

const TREE := 3
const DEAD_TREE := 34

static var _cache: Dictionary = {}

static func _hash(x: int, y: int, seed: int) -> float:
	return CozyTiles.hash2(x, y, seed)

## Math.round() de JS (las mitades redondean hacia +∞)
static func _jsround(v: float) -> int:
	return int(floor(v + 0.5))

static func _grid() -> Array:
	var g: Array = []
	for y in ART_H:
		var row: Array = []
		row.resize(ART_W)
		g.append(row)
	return g

static func _bool_grid() -> Array:
	var g: Array = []
	for y in ART_H:
		var row: Array = []
		row.resize(ART_W)
		row.fill(false)
		g.append(row)
	return g

static func _inside(m: Array, x: int, y: int) -> bool:
	return y >= 0 and y < m.size() and x >= 0 and x < m[y].size() and m[y][x]

static func _to_image(g: Array) -> Image:
	var img := Image.create(ART_W * PX, ART_H * PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in ART_H:
		for x in ART_W:
			var c = g[y][x]
			if c != null:
				img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), c)
	return img

static func _shadow_ellipse(g: Array, cx: float, cy: float, rx: float, ry: float) -> void:
	for y in ART_H:
		for x in ART_W:
			if pow((x + 0.5 - cx) / rx, 2) + pow((y + 0.5 - cy) / ry, 2) <= 1.0:
				g[y][x] = SHADOW

static func _outline(g: Array, inside: Array, col: Color) -> void:
	for y in ART_H:
		for x in ART_W:
			if not inside[y][x]:
				continue
			if not (_inside(inside, x, y - 1) and _inside(inside, x + 1, y) \
					and _inside(inside, x, y + 1) and _inside(inside, x - 1, y)):
				g[y][x] = col

## Copa formada por "bultos": cada píxel toma el bulto que más lo contiene
static func _paint_canopy(g: Array, blobs: Array, pal: Array, seed: int) -> void:
	var outline := Color(pal[0]); var dark := Color(pal[1]); var mid := Color(pal[2])
	var light := Color(pal[3]); var shine := Color(pal[4])
	var inside := _bool_grid()
	for y in ART_H:
		for x in ART_W:
			var best_score := -INF
			var bdx := 0.0
			var bdy := 0.0
			for b in blobs:
				var dx: float = x + 0.5 - b[0]
				var dy: float = y + 0.5 - b[1]
				var score: float = b[2] - Vector2(dx, dy).length() + (_hash(x, y, seed) - 0.5) * 0.8
				if score > best_score:
					best_score = score
					bdx = dx / b[2]
					bdy = dy / b[2]
			if best_score < 0:
				continue
			inside[y][x] = true
			var t := bdx * 0.6 + bdy  # luz desde arriba-izquierda
			var c := mid
			if t > 0.45:
				c = dark
			elif t < -0.55:
				c = shine if _hash(x, y, seed + 1) > 0.35 else light
			elif t < -0.15:
				c = light
			elif _hash(x, y, seed + 2) < 0.07:
				c = dark
			g[y][x] = c
	_outline(g, inside, outline)

## Tronco con raíces y contorno (coordenadas en art px)
static func _paint_trunk(g: Array, x0: int, x1: int, y0: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		var flare := 1 if y >= y1 - 1 else 0
		for x in range(x0 - flare, x1 + flare + 1):
			var c := Color(TRUNK.mid)
			if x <= x0 - flare or x >= x1 + flare:
				c = Color(TRUNK.outline)
			elif x == x0 - flare + 1:
				c = Color(TRUNK.light)
			elif x >= x1 + flare - 1:
				c = Color(TRUNK.dark)
			g[y][x] = c
	for x in range(x0 - 1, x1 + 2):
		g[y1][x] = Color(TRUNK.outline)

static func paint_oak(pal: Array, seed: int) -> Image:
	var g := _grid()
	_shadow_ellipse(g, 12.5, 29.5, 8, 2.3)
	_paint_trunk(g, 10, 14, 19, 30)
	var j := func(i: int) -> float: return (_hash(i, seed, 5) - 0.5) * 1.6
	_paint_canopy(g, [
		[12 + j.call(0), 11 + j.call(1), 8.2],
		[6.5 + j.call(2), 15 + j.call(3), 5.2],
		[17.5 + j.call(4), 15 + j.call(5), 5.2],
		[12 + j.call(6), 5.5 + j.call(7), 5.2],
		[12.0, 17.5, 5.5],
	], pal, seed)
	return _to_image(g)

static func paint_pine(seed: int) -> Image:
	var g := _grid()
	_shadow_ellipse(g, 12.5, 29.5, 6.5, 2)
	_paint_trunk(g, 11, 13, 24, 30)
	var outline := Color(PINE_PALETTE[0]); var dark := Color(PINE_PALETTE[1])
	var mid := Color(PINE_PALETTE[2]); var light := Color(PINE_PALETTE[3]); var shine := Color(PINE_PALETTE[4])
	var inside := _bool_grid()
	# Tres pisos triangulares, de abajo arriba: [base y, alto, semiancho]
	for tier in [[26, 10, 9.5], [19, 9, 7.5], [12, 8, 5.5]]:
		var by: int = tier[0]
		var hgt: int = tier[1]
		var hw: float = tier[2]
		for y in range(by - hgt, by):
			var k := float(y - (by - hgt) + 1) / hgt
			var half := hw * k + (_hash(y, seed, 3) - 0.5) * 0.8
			for x in ART_W:
				var dx := x + 0.5 - 12
				if absf(dx) > half:
					continue
				inside[y][x] = true
				var c := mid
				if dx > half * 0.35 or y >= by - 1:
					c = dark
				elif dx < -half * 0.3:
					c = light if _hash(x, y, seed) > 0.4 else shine
				elif _hash(x, y, seed + 1) < 0.08:
					c = dark
				g[y][x] = c
	g[0][11] = null; g[0][12] = null
	inside[0][11] = false; inside[0][12] = false
	_outline(g, inside, outline)
	return _to_image(g)

## Árbol seco: tronco retorcido con ramas desnudas
static func paint_dead_tree(seed: int) -> Image:
	var g := _grid()
	_shadow_ellipse(g, 12.5, 29.5, 6, 2)
	_paint_trunk(g, 10, 13, 12, 30)
	var mid := Color(TRUNK.mid)
	var outline := Color(TRUNK.outline)
	var branch := func(x: float, y: float, dx: float, dy: float, length: int) -> void:
		for i in length:
			var bx := _jsround(x + dx * i)
			var by := _jsround(y + dy * i)
			if by < 0 or by >= ART_H or bx < 1 or bx >= ART_W - 1:
				break
			g[by][bx] = mid
			if by + 1 < ART_H and g[by + 1][bx] != mid:
				g[by + 1][bx] = outline
			if by - 1 >= 0 and g[by - 1][bx] == null:
				g[by - 1][bx] = outline
	var v := func(i: int) -> float: return _hash(i, seed, 11) - 0.5
	branch.call(11, 13, -0.8, -1, 8 + _jsround(v.call(0) * 3))
	branch.call(12, 12, 0.9, -1, 9 + _jsround(v.call(1) * 3))
	branch.call(12, 12, 0.1, -1, 10)
	branch.call(10, 18, -1, -0.5, 6 + _jsround(v.call(2) * 2))
	branch.call(13, 16, 1, -0.6, 6 + _jsround(v.call(3) * 2))
	branch.call(7, 9, -0.4, -1, 4)
	branch.call(17, 8, 0.5, -1, 4)
	return _to_image(g)

static func _ensure() -> void:
	if not _cache.is_empty():
		return
	var big: Array = []
	for i in LEAF_PALETTES.size():
		big.append(ImageTexture.create_from_image(paint_oak(LEAF_PALETTES[i], 900 + i)))
	big.append(ImageTexture.create_from_image(paint_oak(LEAF_PALETTES[0], 950)))
	big.append(ImageTexture.create_from_image(paint_pine(960)))
	_cache.big = big
	_cache.dead = [0, 1].map(func(i): return ImageTexture.create_from_image(paint_dead_tree(970 + i)))

static func is_tree(tile: int) -> bool:
	return tile == TREE or tile == DEAD_TREE

## Igual que pickTreeSprite() de la web: ~1 de cada 6 es pino
static func pick_texture(tile: int, x: int, y: int) -> Texture2D:
	_ensure()
	if tile == TREE:
		var r := _hash(x, y, 21)
		if r < 0.16:
			return _cache.big[4]
		if r > 0.9:
			return _cache.big[2]
		return _cache.big[[0, 1, 3][int(_hash(x, y, 22) * 3)]]
	if tile == DEAD_TREE:
		return _cache.dead[0 if _hash(x, y, 23) < 0.5 else 1]
	return null

## Igual que treeDrawOffset() de la web: el pie del tronco en la parte baja de
## la casilla y la copa sobresaliendo una casilla hacia arriba
static func draw_offset(x: int, y: int, ts: int) -> Vector2:
	var jitter := _jsround((_hash(x, y, 24) - 0.5) * ts * 0.12)
	return Vector2(-_jsround(ts * 0.25) + jitter, -ts)
