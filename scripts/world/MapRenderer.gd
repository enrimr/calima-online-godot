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
			# Suelo con el mismo pixel-art que la web (hierba, agua, camino, arena);
			# el resto de casillas mantienen su color plano con textura
			var ground := CozyTiles.base_texture(tile, x, y)
			if ground != null:
				draw_texture_rect(ground, rect, false)
			if tile == 1:
				_draw_shore(base, x, y, rect)
			if WorldMaps.is_obstacle_decoration(tile):
				if ground == null:
					draw_rect(rect, WorldMaps.tile_color(0))
				# Los árboles (y su copa) los dibuja TreeRenderer, como en la web
				var top := CozyTiles.top_texture(tile)
				if CozyTrees.is_tree(tile):
					pass
				elif top != null:
					draw_texture_rect(top, rect, false)
				else:
					_draw_obstacle(rect, tile)
			elif ground == null:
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
		39:  # drago: tronco gris y copa ancha en paraguas
			draw_rect(Rect2(c + Vector2(-3, 0), Vector2(6, r + 2)), Color("8a8478"))
			for dx in [-8.0, -4.0, 0.0, 4.0, 8.0]:
				draw_circle(c + Vector2(dx, -6), r * 0.35, WorldMaps.tile_color(tile))
		40:  # pino canario: tronco rojizo y copa estrecha
			draw_rect(Rect2(c + Vector2(-1.5, 0), Vector2(3, r + 2)), Color("7a4a2a"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r - 3), c + Vector2(r * 0.6, 2), c + Vector2(-r * 0.6, 2)]), WorldMaps.tile_color(tile))
		41:  # cardón: varios brazos verticales
			for dx in [-8.0, -4.0, 0.0, 4.0, 8.0]:
				var hh: float = r * (1.6 - abs(dx) / 10.0)
				draw_rect(Rect2(c + Vector2(dx - 1.5, r - hh), Vector2(3, hh)), WorldMaps.tile_color(tile))
		42:  # tabaiba: arbusto bajo y redondo
			for p in [Vector2(-5, 3), Vector2(0, 0), Vector2(5, 3)]:
				draw_circle(c + p, r * 0.4, WorldMaps.tile_color(tile))
		_:  # rocas, montañas, muros, columnas
			draw_rect(rect.grow(-2), WorldMaps.tile_color(tile))
			draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(rect.size.x * 0.4, 4)),
				WorldMaps.tile_color(tile).lightened(0.2))

## Orilla como en la web: franja de arena con espuma donde el agua toca tierra
func _draw_shore(base: Array, x: int, y: int, rect: Rect2) -> void:
	var bank := Color("d9bf86")
	var foam := Color("d8ecf7")
	var ts := rect.size.x
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if ny < 0 or ny >= base.size() or nx < 0 or nx >= base[ny].size():
			continue
		var t: int = base[ny][nx]
		if t == 1 or t == 35 or t == 38:  # agua, coral y puentes no hacen orilla
			continue
		var band: Rect2
		var line: Rect2
		match d:
			Vector2i(0, -1):
				band = Rect2(rect.position, Vector2(ts, 4)); line = Rect2(rect.position + Vector2(0, 4), Vector2(ts, 2))
			Vector2i(0, 1):
				band = Rect2(rect.position + Vector2(0, ts - 4), Vector2(ts, 4)); line = Rect2(rect.position + Vector2(0, ts - 6), Vector2(ts, 2))
			Vector2i(-1, 0):
				band = Rect2(rect.position, Vector2(4, ts)); line = Rect2(rect.position + Vector2(4, 0), Vector2(2, ts))
			_:
				band = Rect2(rect.position + Vector2(ts - 4, 0), Vector2(4, ts)); line = Rect2(rect.position + Vector2(ts - 6, 0), Vector2(2, ts))
		draw_rect(band, bank)
		draw_rect(line, foam)
