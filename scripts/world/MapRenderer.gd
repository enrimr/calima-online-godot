extends Node2D
class_name MapRenderer

## Dibuja las capas del mapa (base, puertas, ventanas, props, portales) en un solo
## nodo con _draw(): mucho más barato que un ColorRect por tile (importante en móvil).

var layers: Dictionary = {}

func set_layers(p_layers: Dictionary) -> void:
	layers = p_layers
	queue_redraw()

func _draw() -> void:
	var base: Array = layers.get("map", [])
	var ts := float(GameConfig.TILE_SIZE)
	var doors: Array = layers.get("door_layer", [])
	var windows: Array = layers.get("window_layer", [])
	var props: Array = layers.get("prop_layer", [])
	for y in range(base.size()):
		var row: Array = base[y]
		for x in range(row.size()):
			var tile: int = row[x]
			var rect := Rect2(x * ts, y * ts, ts, ts)
			if WorldMaps.is_obstacle_decoration(tile):
				# Suelo de hierba bajo el obstáculo, y el obstáculo encima
				draw_rect(rect, WorldMaps.tile_color(0))
				_draw_obstacle(rect, tile)
			else:
				draw_rect(rect, WorldMaps.tile_color(tile))
				# Pequeña variación determinista para dar textura
				if ((x * 73856093) ^ (y * 19349663)) % 5 == 0:
					draw_rect(Rect2(rect.position + Vector2(ts * 0.3, ts * 0.4), Vector2(3, 3)),
						WorldMaps.tile_color(tile).darkened(0.15))
			if y < doors.size() and x < doors[y].size() and doors[y][x] > 0:
				var door: int = doors[y][x]
				if WorldMaps.is_closed_door(door):
					draw_rect(rect.grow(-4), WorldMaps.tile_color(16))
					draw_circle(rect.position + Vector2(ts * (0.7 if door == 16 else 0.3), ts * 0.5), 2.0, Color("d4af37"))
				else:
					# Puerta abierta: hueco oscuro y la hoja plegada a un lado
					draw_rect(rect.grow(-4), Color(0.12, 0.09, 0.06))
					var leaf_x := rect.position.x + (4.0 if door == 9 else ts - 9.0)
					draw_rect(Rect2(leaf_x, rect.position.y + 4, 5, ts - 8), WorldMaps.tile_color(9))
			if y < windows.size() and x < windows[y].size() and windows[y][x] > 0:
				draw_rect(rect.grow(-8), WorldMaps.tile_color(13))
			if y < props.size() and x < props[y].size() and props[y][x] > 0:
				_draw_obstacle(rect, props[y][x])
	for p in layers.get("portals", []):
		if p is Dictionary:
			var c := Vector2(float(p.get("x", 0)) + 0.5, float(p.get("y", 0)) + 0.5) * ts
			draw_circle(c, ts * 0.45, Color(0.55, 0.3, 0.95, 0.55))
			draw_circle(c, ts * 0.25, Color(0.85, 0.7, 1.0, 0.8))

func _draw_obstacle(rect: Rect2, tile: int) -> void:
	var c := rect.get_center()
	var r := rect.size.x * 0.45
	match tile:
		3, 26, 34:  # árboles
			draw_rect(Rect2(c + Vector2(-3, 2), Vector2(6, r)), Color("5b3a1e"))
			draw_circle(c - Vector2(0, 3), r, WorldMaps.tile_color(tile))
			draw_circle(c - Vector2(4, 6), r * 0.4, WorldMaps.tile_color(tile).lightened(0.15))
		27:  # cactus
			draw_rect(Rect2(c - Vector2(3, r), Vector2(6, r * 2)), WorldMaps.tile_color(tile))
		_:  # rocas, montañas, muros, columnas
			draw_rect(rect.grow(-2), WorldMaps.tile_color(tile))
			draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(rect.size.x * 0.4, 4)),
				WorldMaps.tile_color(tile).lightened(0.2))
