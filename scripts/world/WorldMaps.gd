extends RefCounted
class_name WorldMaps

## Mapas del mundo compartidos con el servidor.
## Los JSON de res://data/maps/ son copia de calima-online-server/src/data/maps/
## (respaldo offline). En partidas online MapSync descarga del servidor los mapas
## nuevos/modificados a user://server_maps/, que tienen prioridad.
## (misma fuente que usa el MapManager del servidor para validar movimientos).
## Las reglas de colisión replican MapManager.isWalkable para que el servidor
## no rechace movimientos que el cliente da por buenos.

const MAPS_DIR := "res://data/maps"
## Mapas descargados del servidor (maestro). Tienen prioridad sobre los empaquetados.
const SERVER_MAPS_DIR := "user://server_maps"
const DEFAULT_MAP := "newbie_city"

# Igual que MapManager.WALKABLE_TILES / BLOCKED_TILES en el servidor
# Igual que isTileWalkable() del front web (TileTypes.js)
const WALKABLE_BASE := [0, 6, 8, 9, 11, 14, 17, 19, 20, 21, 28, 31, 32, 38]
const BLOCKED_PROPS := [2, 3, 22, 23, 26, 27, 29, 24, 36, 37, 39, 40, 41, 42]

static var _cache: Dictionary = {}

## Devuelve los datos crudos del mapa (o {} si no existe)
static func get_map(map_id: String) -> Dictionary:
	if _cache.has(map_id):
		return _cache[map_id]
	var path := "%s/%s.json" % [SERVER_MAPS_DIR, map_id]
	if not FileAccess.file_exists(path):
		path = "%s/%s.json" % [MAPS_DIR, map_id]
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_warning("Mapa inválido: %s" % path)
		return {}
	_cache[map_id] = parsed
	return parsed

static func has_map(map_id: String) -> bool:
	return not get_map(map_id).is_empty()

static func list_maps() -> Array:
	var ids: Array = []
	for dir_path in [SERVER_MAPS_DIR, MAPS_DIR]:
		var dir := DirAccess.open(dir_path)
		if dir:
			for f in dir.get_files():
				# En exportaciones web los ficheros pueden aparecer con sufijo .remap/.import
				# index.json es el índice de la caché de mapas del servidor, no un mapa
				if f.ends_with(".json") and f != "index.json" and not ids.has(f.get_basename()):
					ids.append(f.get_basename())
	ids.sort()
	return ids

## Invalida la caché en memoria (tras descargar mapas nuevos del servidor)
static func clear_cache(map_id: String = "") -> void:
	if map_id.is_empty():
		_cache.clear()
	else:
		_cache.erase(map_id)

## Convierte los datos del servidor al formato que usa GameState
## (enteros, capas con tamaño uniforme)
static func build_layers(map_id: String) -> Dictionary:
	var data := get_map(map_id)
	if data.is_empty():
		return {}
	var layers: Dictionary = data.get("layers", {})
	var base := _to_int_grid(layers.get("base", []))
	if base.is_empty():
		return {}
	var h := base.size()
	var w: int = base[0].size()
	return {
		"map": base,
		"roof_layer": _to_int_grid(layers.get("roofs", []), w, h),
		"door_layer": _to_int_grid(layers.get("doors", []), w, h),
		"window_layer": _to_int_grid(layers.get("windows", []), w, h),
		"prop_layer": _to_int_grid(layers.get("props", data.get("props", [])), w, h),
		"portals": data.get("portals", []),
		"adjacent_maps": data.get("adjacentMaps", {}),
		"spawn": data.get("playerSpawn", {"x": GameConfig.PlayerConfig.STARTING_X, "y": GameConfig.PlayerConfig.STARTING_Y}),
		"name": str(data.get("name", map_id)),
		"type": str(data.get("type", "field")),
		"safe_zone": bool(data.get("safeZone", false)),
	}

static func _to_int_grid(src: Variant, w: int = -1, h: int = -1) -> Array:
	var grid: Array = []
	var rows: Array = src if src is Array else []
	var height := h if h >= 0 else rows.size()
	for y in range(height):
		var row: Array = rows[y] if y < rows.size() and rows[y] is Array else []
		var width := w if w >= 0 else row.size()
		var out: Array = []
		out.resize(width)
		for x in range(width):
			out[x] = int(row[x]) if x < row.size() and row[x] != null else 0
		grid.append(out)
	return grid

## Regla de colisión idéntica a MapManager.isWalkable (servidor)
## allow_doors: el jugador cruza las puertas (las cerradas se abren al empujarlas);
## los NPCs no (igual que MapManager.isWalkable(..., {allowDoors}) en el servidor).
static func is_walkable(layers: Dictionary, x: int, y: int, allow_doors: bool = false) -> bool:
	var base: Array = layers.get("map", [])
	if y < 0 or y >= base.size() or x < 0 or x >= base[y].size():
		return false
	if not WALKABLE_BASE.has(int(base[y][x])):
		return false
	var props: Array = layers.get("prop_layer", [])
	if y < props.size() and x < props[y].size() and BLOCKED_PROPS.has(int(props[y][x])):
		return false
	var doors: Array = layers.get("door_layer", [])
	if not allow_doors and y < doors.size() and x < doors[y].size() and int(doors[y][x]) > 0:
		return false
	return true

## Puertas cerradas -> abiertas (TileTypes.js: 16 CLOSED_LEFT -> 9 OPEN_LEFT, 18 CLOSED_RIGHT -> 17 OPEN_RIGHT)
const DOOR_OPEN_MAP := {16: 9, 18: 17}

static func door_at(layers: Dictionary, x: int, y: int) -> int:
	var doors: Array = layers.get("door_layer", [])
	if y < 0 or y >= doors.size() or x < 0 or x >= doors[y].size():
		return 0
	return int(doors[y][x])

static func is_closed_door(tile: int) -> bool:
	return DOOR_OPEN_MAP.has(tile)

## Puertas abiertas -> cerradas (inverso de DOOR_OPEN_MAP)
const DOOR_CLOSE_MAP := {9: 16, 17: 18}

## Pone una hoja de puerta abierta o cerrada (estado que manda el servidor online).
## Devuelve true si cambió.
static func set_door_open(layers: Dictionary, x: int, y: int, open: bool) -> bool:
	var tile := door_at(layers, x, y)
	var table: Dictionary = DOOR_OPEN_MAP if open else DOOR_CLOSE_MAP
	if not table.has(tile):
		return false
	layers["door_layer"][y][x] = table[tile]
	return true

## Abre la puerta en (x, y) y la hoja contigua de una puerta doble. Devuelve true si abrió alguna.
static func open_door(layers: Dictionary, x: int, y: int) -> bool:
	var tile := door_at(layers, x, y)
	if not is_closed_door(tile):
		return false
	var doors: Array = layers["door_layer"]
	doors[y][x] = DOOR_OPEN_MAP[tile]
	for ox in [-1, 1]:
		var t := door_at(layers, x + ox, y)
		if is_closed_door(t):
			doors[y][x + ox] = DOOR_OPEN_MAP[t]
	return true

static func get_portal_at(layers: Dictionary, x: int, y: int) -> Dictionary:
	for p in layers.get("portals", []):
		if p is Dictionary and int(p.get("x", -1)) == x and int(p.get("y", -1)) == y:
			return p
	return {}

## Transición por borde (equivale a checkMapEdgeTransition del front web).
## Devuelve {} si no hay mapa adyacente en esa dirección.
static func get_edge_transition(layers: Dictionary, x: int, y: int, dx: int, dy: int) -> Dictionary:
	var base: Array = layers.get("map", [])
	if base.is_empty():
		return {}
	var h := base.size()
	var w: int = base[0].size()
	var adj: Dictionary = layers.get("adjacent_maps", {})
	var dir := ""
	if dy < 0 and y <= 0:
		dir = "north"
	elif dy > 0 and y >= h - 1:
		dir = "south"
	elif dx > 0 and x >= w - 1:
		dir = "east"
	elif dx < 0 and x <= 0:
		dir = "west"
	if dir == "" or not adj.get(dir):
		return {}
	var target := str(adj[dir])
	var tx := x
	var ty := y
	match dir:
		"north": ty = h - 2
		"south": ty = 1
		"east": tx = 1
		"west": tx = w - 2
	return {"targetMap": target, "targetX": tx, "targetY": ty, "direction": dir}

## Mundo continuo: mapas contiguos y su desplazamiento (en casillas) respecto al
## mapa actual. Misma geometría que la regla de llegada de get_edge_transition
## (fila 0 = fila H-2 del mapa norte): los mapas se solapan 2 casillas, así que
## al cruzar el borde el jugador y lo que le rodea quedan en el mismo sitio.
## Devuelve [{ "dir", "map_id", "layers", "offset": Vector2i }].
const EDGE_OVERLAP := 2

static func neighbor_offset(dir: String, cur_w: int, cur_h: int, n_w: int, n_h: int) -> Vector2i:
	match dir:
		"north": return Vector2i(0, -(n_h - EDGE_OVERLAP))
		"south": return Vector2i(0, cur_h - EDGE_OVERLAP)
		"west": return Vector2i(-(n_w - EDGE_OVERLAP), 0)
		"east": return Vector2i(cur_w - EDGE_OVERLAP, 0)
	return Vector2i.ZERO

static func get_neighbors(layers: Dictionary) -> Array:
	var out: Array = []
	var base: Array = layers.get("map", [])
	if base.is_empty():
		return out
	var adj: Dictionary = layers.get("adjacent_maps", {})
	for dir in ["north", "south", "east", "west"]:
		var id = adj.get(dir)
		if not id or not has_map(str(id)):
			continue
		var nl := build_layers(str(id))
		var nb: Array = nl.get("map", [])
		if nb.is_empty():
			continue
		out.append({
			"dir": dir, "map_id": str(id), "layers": nl,
			"offset": neighbor_offset(dir, base[0].size(), base.size(), nb[0].size(), nb.size())
		})
	return out

## Busca la casilla caminable más cercana a (x, y) (para no aparecer dentro de un muro)
static func find_walkable_near(layers: Dictionary, x: int, y: int, max_radius: int = 8) -> Vector2i:
	if is_walkable(layers, x, y):
		return Vector2i(x, y)
	# Por anillos, priorizando las casillas ortogonales (arriba/abajo/izq/der)
	# antes que las diagonales, para no aparecer desplazado en diagonal
	for r in range(1, max_radius + 1):
		var ring: Array = []
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				if abs(ox) == r or abs(oy) == r:
					ring.append(Vector2i(ox, oy))
		ring.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
		for o in ring:
			if is_walkable(layers, x + o.x, y + o.y):
				return Vector2i(x + o.x, y + o.y)
	return Vector2i(x, y)

## Paleta de colores por tipo de tile (TileTypes.js del front web)
static func tile_color(tile: int) -> Color:
	match tile:
		0: return Color("3f8f3a")   # GRASS
		1: return Color("2f5fb5")   # WATER
		2: return Color("7a7a7a")   # STONE
		3: return Color("1f5d1f")   # TREE
		4: return Color("5a4632")   # WALL / borde de montaña
		5: return Color("8a8a8a")   # BUILDING
		6: return Color("b8a586")   # FLOOR
		7: return Color("2d2d2d")   # DUNGEON_WALL
		8: return Color("a68a5b")   # PATH
		9, 17: return Color("8b5a2b")  # puertas abiertas
		10: return Color("4a3b2a")  # WALL_INTERIOR
		11: return Color("c9b18a")  # FLOOR_INTERIOR
		12: return Color("9c3b2f")  # ROOF
		13, 19: return Color("8fc7e8")  # ventanas
		14: return Color("6b5a45")  # DOOR_SHADOW
		15: return Color("a39276")  # FACADE
		16, 18: return Color("5c3a1a")  # puertas cerradas
		20: return Color("e3cf8f")  # SAND
		21: return Color("d6bd73")  # DUNE
		22: return Color("6d6259")  # MOUNTAIN
		23: return Color("6f6f6f")  # ROCK
		24: return Color("2b2626")  # VOLCANIC_ROCK
		25: return Color("e2561d")  # LAVA
		26: return Color("3b8f3b")  # PALM_TREE
		27: return Color("4f7f2f")  # CACTUS
		28: return Color("e8d7b5")  # SEASHELL
		29: return Color("5a1f12")  # VOLCANO
		30: return Color("1b1724")  # OBSIDIAN
		31: return Color("8d8a86")  # ASH
		32: return Color("cfc8b8")  # PUMICE
		33: return Color("b9d3dc")  # GEYSER
		34: return Color("5b4a32")  # DEAD_TREE
		35: return Color("e07a8a")  # CORAL
		36: return Color("7d7468")  # RUINS_WALL
		37: return Color("a8a091")  # COLUMN
		38: return Color("8b6a3e")  # BRIDGE
		39: return Color("4f8a3a")  # DRAGO
		40: return Color("2e5a32")  # CANARY_PINE
		41: return Color("3f7a3a")  # CARDON
		42: return Color("6a9a3a")  # TABAIBA
		_: return Color("ff00ff")

## Tiles que se dibujan como "objeto" encima del suelo (árboles, rocas...)
static func is_obstacle_decoration(tile: int) -> bool:
	return tile in [2, 3, 22, 23, 24, 26, 27, 34, 36, 37, 39, 40, 41, 42]
