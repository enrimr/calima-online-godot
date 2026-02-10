extends Node
class_name MapGenerator

## Generador de mapas procedurales
## Versión simplificada portada desde calima-online-client/js/world/MapGenerator.js

## Genera un mapa básico procedural
static func generate_map(map_type: String = "field") -> Dictionary:
	print("🗺️ Generando mapa: %s" % map_type)
	
	var result = {
		"map": [],
		"roof_layer": [],
		"door_layer": [],
		"window_layer": [],
		"prop_layer": []
	}
	
	# Generar mapa base
	match map_type:
		"field":
			result.map = _generate_field_map()
		"city":
			result.map = _generate_city_map()
		"dungeon":
			result.map = _generate_dungeon_map()
		_:
			result.map = _generate_field_map()
	
	# Inicializar capas vacías
	result.roof_layer = _create_empty_layer()
	result.door_layer = _create_empty_layer()
	result.window_layer = _create_empty_layer()
	result.prop_layer = _create_empty_layer()
	
	print("✅ Mapa generado: %dx%d" % [result.map.size(), result.map[0].size()])
	return result

## Genera un mapa de campo (praderas con árboles)
static func _generate_field_map() -> Array:
	var map = []
	
	for y in range(GameConfig.MAP_HEIGHT):
		var row = []
		for x in range(GameConfig.MAP_WIDTH):
			# Bordes del mapa son muros
			if x == 0 or x == GameConfig.MAP_WIDTH - 1 or \
			   y == 0 or y == GameConfig.MAP_HEIGHT - 1:
				row.append(GameConfig.TileType.WALL)
			else:
				# Generar césped con árboles ocasionales
				if randf() < GameConfig.MapConfig.TREE_PROBABILITY:
					row.append(GameConfig.TileType.TREE)
				elif randf() < GameConfig.MapConfig.STONE_PROBABILITY:
					row.append(GameConfig.TileType.STONE)
				else:
					row.append(GameConfig.TileType.GRASS)
		map.append(row)
	
	return map

## Genera un mapa de ciudad
static func _generate_city_map() -> Array:
	var map = []
	
	for y in range(GameConfig.MAP_HEIGHT):
		var row = []
		for x in range(GameConfig.MAP_WIDTH):
			# Bordes del mapa son muros
			if x == 0 or x == GameConfig.MAP_WIDTH - 1 or \
			   y == 0 or y == GameConfig.MAP_HEIGHT - 1:
				row.append(GameConfig.TileType.WALL)
			# Caminos en forma de cuadrícula
			elif x % 8 == 0 or y % 8 == 0:
				row.append(GameConfig.TileType.PATH)
			# Edificios en bloques
			elif (x % 8) in [2, 3, 4, 5] and (y % 8) in [2, 3, 4, 5]:
				row.append(GameConfig.TileType.BUILDING)
			else:
				row.append(GameConfig.TileType.GRASS)
		map.append(row)
	
	return map

## Genera un mapa de mazmorra
static func _generate_dungeon_map() -> Array:
	var map = []
	
	for y in range(GameConfig.MAP_HEIGHT):
		var row = []
		for x in range(GameConfig.MAP_WIDTH):
			# Bordes son muros de mazmorra
			if x == 0 or x == GameConfig.MAP_WIDTH - 1 or \
			   y == 0 or y == GameConfig.MAP_HEIGHT - 1:
				row.append(GameConfig.TileType.DUNGEON_WALL)
			# Interior es suelo de mazmorra con muros ocasionales
			elif randf() < 0.2:
				row.append(GameConfig.TileType.DUNGEON_WALL)
			else:
				row.append(GameConfig.TileType.FLOOR)
		map.append(row)
	
	return map

## Crea una capa vacía (sin tiles)
static func _create_empty_layer() -> Array:
	var layer = []
	for y in range(GameConfig.MAP_HEIGHT):
		var row = []
		for x in range(GameConfig.MAP_WIDTH):
			row.append(0)
		layer.append(row)
	return layer

## Verifica si un tile es caminable
static func is_walkable(map: Array, x: int, y: int) -> bool:
	# Verificar límites
	if x < 0 or x >= GameConfig.MAP_WIDTH or y < 0 or y >= GameConfig.MAP_HEIGHT:
		return false
	
	# Verificar si el mapa está inicializado
	if map.is_empty() or y >= map.size() or x >= map[y].size():
		return false
	
	var tile = map[y][x]
	
	# Tiles caminables: GRASS (0), FLOOR (6), PATH (8)
	return tile == GameConfig.TileType.GRASS or \
		   tile == GameConfig.TileType.FLOOR or \
		   tile == GameConfig.TileType.PATH

## Genera un mapa de respaldo en caso de error
static func create_fallback_map() -> Dictionary:
	print("⚠️ Creando mapa de respaldo")
	
	var result = {
		"map": [],
		"roof_layer": [],
		"door_layer": [],
		"window_layer": [],
		"prop_layer": []
	}
	
	# Mapa simple con bordes y césped
	for y in range(GameConfig.MAP_HEIGHT):
		var row = []
		for x in range(GameConfig.MAP_WIDTH):
			if x == 0 or x == GameConfig.MAP_WIDTH - 1 or \
			   y == 0 or y == GameConfig.MAP_HEIGHT - 1:
				row.append(GameConfig.TileType.WALL)
			else:
				row.append(GameConfig.TileType.GRASS)
		result.map.append(row)
	
	# Capas vacías
	result.roof_layer = _create_empty_layer()
	result.door_layer = _create_empty_layer()
	result.window_layer = _create_empty_layer()
	result.prop_layer = _create_empty_layer()
	
	return result
