extends Node2D
class_name RoofRenderer

## Capa de techos de los edificios, dibujada por encima de jugadores y NPCs.
## Como en el front web, el techo del edificio en el que está el jugador
## (suelo interior o puerta) se oculta para ver el interior.

const INTERIOR_TILES := [10, 11]

var roof: Array = []
var base: Array = []
var doors: Array = []
var buildings: Array = []  # [{rect: Rect2i, tiles: Array[Vector2i]}]
var hidden_index := -1

func set_layers(layers: Dictionary) -> void:
	roof = layers.get("roof_layer", [])
	base = layers.get("map", [])
	doors = layers.get("door_layer", [])
	buildings = compute_buildings(roof)
	hidden_index = -1
	queue_redraw()

## Agrupa las casillas de techo conectadas en edificios
static func compute_buildings(grid: Array) -> Array:
	var result: Array = []
	var seen := {}
	for y in grid.size():
		for x in grid[y].size():
			if int(grid[y][x]) == 0 or seen.has(Vector2i(x, y)):
				continue
			var tiles: Array = []
			var stack: Array = [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			var rect := Rect2i(x, y, 1, 1)
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				tiles.append(p)
				rect = rect.expand(p).expand(p + Vector2i.ONE)
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q: Vector2i = p + d
					if q.y >= 0 and q.y < grid.size() and q.x >= 0 and q.x < grid[q.y].size() \
							and int(grid[q.y][q.x]) != 0 and not seen.has(q):
						seen[q] = true
						stack.append(q)
			result.append({"rect": rect, "tiles": tiles})
	return result

## Índice del edificio cuyo techo debe ocultarse con el jugador en (x, y), o -1
func building_at(x: int, y: int) -> int:
	var inside := false
	if y >= 0 and y < base.size() and x >= 0 and x < base[y].size():
		inside = INTERIOR_TILES.has(int(base[y][x]))
	if not inside and y >= 0 and y < doors.size() and x >= 0 and x < doors[y].size():
		inside = int(doors[y][x]) > 0
	if not inside:
		return -1
	for i in buildings.size():
		if buildings[i].rect.grow(2).has_point(Vector2i(x, y)):
			return i
	return -1

func update_player(x: int, y: int) -> void:
	var idx := building_at(x, y)
	if idx != hidden_index:
		hidden_index = idx
		queue_redraw()

func _draw() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	for i in buildings.size():
		if i == hidden_index:
			continue
		for p in buildings[i].tiles:
			var rect := Rect2(Vector2(p) * ts, Vector2(ts, ts))
			var col := WorldMaps.tile_color(int(roof[p.y][p.x]))
			draw_rect(rect, col)
			# Tejas: líneas horizontales oscuras
			draw_line(rect.position + Vector2(0, ts * 0.5), rect.position + Vector2(ts, ts * 0.5), col.darkened(0.25), 2)
			if (p.x + p.y) % 2 == 0:
				draw_line(rect.position + Vector2(ts * 0.5, 0), rect.position + Vector2(ts * 0.5, ts * 0.5), col.darkened(0.2), 1)
