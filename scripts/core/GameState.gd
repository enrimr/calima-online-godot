extends Node

## Estado global del juego (Autoload Singleton)
## Portado desde calima-online-client/js/state.js
## Nota: No usa class_name porque es un autoload

# Referencias a nodos del juego
var player: Player = null
var current_map: String = "newbie_city"

# Datos del mapa actual
var map: Array = []  # Array 2D de tiles
var roof_layer: Array = []
var door_layer: Array = []
var window_layer: Array = []
var prop_layer: Array = []
var map_layers: Dictionary = {}  # Datos completos del mapa (portales, adyacentes...) de WorldMaps.build_layers

# Entidades del mundo
var enemies: Array = []  # Array de Enemy
var npcs: Array = []  # Array de NPC
var objects: Array = []  # Array de objetos interactivos
var dropped_items: Array = []  # Array de items dropeados

# Enemigos muertos (para respawn)
var dead_enemies: Array = []

# Sistema de meditación
var is_meditating: bool = false
var meditation_start_time: int = 0

# Modo online
var is_online: bool = false
var player_faction: String = "ciudadano"  # id común (ver GameConfig.FACTIONS)
var online_user: Dictionary = {}
var online_players: Dictionary = {}  # Dict de OnlinePlayer por socketId
var synced_npcs: Dictionary = {}  # Dict de NPCs sincronizados por instanceId

# Datos del personaje pendiente de aplicar al crear el jugador
var pending_character_data: Dictionary = {}

# Visibilidad de techos visitados
var visited_buildings: Dictionary = {}  # Dict de coordenadas de edificios visitados

# Administración
var is_admin: bool = false

# Función para resetear el estado del juego
func reset_game_state() -> void:
	# Recrear el jugador
	if player:
		player.queue_free()
	
	player = Player.new()
	add_child(player)
	
	# Resetear posición del jugador
	player.position = Vector2(
		GameConfig.PlayerConfig.STARTING_X * GameConfig.TILE_SIZE,
		GameConfig.PlayerConfig.STARTING_Y * GameConfig.TILE_SIZE
	)
	
	# Reiniciar stats del jugador
	player.hp = GameConfig.PlayerConfig.STARTING_HP
	player.max_hp = GameConfig.PlayerConfig.STARTING_HP
	player.mana = GameConfig.PlayerConfig.STARTING_MANA
	player.max_mana = GameConfig.PlayerConfig.STARTING_MANA
	player.level = GameConfig.LevelConfig.STARTING_LEVEL
	player.experience = GameConfig.LevelConfig.STARTING_EXP
	player.gold = 0
	
	# Limpiar arrays
	enemies.clear()
	npcs.clear()
	objects.clear()
	dropped_items.clear()
	dead_enemies.clear()
	
	# Limpiar modo online
	is_online = false
	online_user.clear()
	online_players.clear()
	synced_npcs.clear()
	
	# Limpiar edificios visitados
	visited_buildings.clear()
	
	# Resetear mapa actual
	current_map = "newbie_city"
	
	# Resetear meditación
	is_meditating = false
	meditation_start_time = 0
	
	print("🔄 Estado del juego reseteado")

# Función auxiliar para verificar si un tile es caminable
func is_walkable(x: int, y: int, allow_doors: bool = false) -> bool:
	# Mapas del servidor: mismas reglas que MapManager.isWalkable
	if not map_layers.is_empty():
		return WorldMaps.is_walkable(map_layers, x, y, allow_doors)
	if map.is_empty() or y < 0 or y >= map.size() or x < 0 or x >= map[y].size():
		return false
	return WorldMaps.WALKABLE_BASE.has(int(map[y][x]))

# Función auxiliar para verificar colisión con enemigos
func check_enemy_collision(x: int, y: int) -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.grid_x == x and enemy.grid_y == y and enemy.is_alive:
			return true
	return false

# Función auxiliar para verificar colisión con NPCs
func check_npc_collision(x: int, y: int) -> bool:
	for npc in npcs:
		if is_instance_valid(npc) and npc.grid_x == x and npc.grid_y == y:
			return true
	for npc in synced_npcs.values():
		if is_instance_valid(npc) and npc.is_alive and npc.grid_x == x and npc.grid_y == y:
			return true
	return false

# Función auxiliar para verificar colisión con jugadores online
func check_online_player_collision(x: int, y: int) -> bool:
	if not is_online:
		return false
	
	for online_player in online_players.values():
		if is_instance_valid(online_player) and online_player.grid_x == x and online_player.grid_y == y:
			# Los fantasmas (jugadores o bots muertos) se pueden atravesar
			if online_player.is_ghost or not online_player.is_alive:
				continue
			return true
	return false

# Función auxiliar para obtener enemigo en posición
func get_enemy_at(x: int, y: int) -> Node:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.grid_x == x and enemy.grid_y == y and enemy.is_alive:
			return enemy
	return null

# Función auxiliar para obtener NPC en posición
func get_npc_at(x: int, y: int) -> Node:
	for npc in npcs:
		if npc.grid_x == x and npc.grid_y == y:
			return npc
	return null

# Función auxiliar para obtener jugador online en posición
func get_online_player_at(x: int, y: int) -> Node:
	if not is_online:
		return null
	
	for online_player in online_players.values():
		if is_instance_valid(online_player) and online_player.grid_x == x and online_player.grid_y == y:
			return online_player
	return null

func _ready() -> void:
	# NO crear el jugador aquí - se creará cuando se entre al juego
	print("✅ GameState inicializado (player se creará al entrar al juego)")

func create_player() -> void:
	# Crear jugador solo cuando se vaya a jugar
	if player:
		player.queue_free()
	
	player = Player.new()
	player.name = "Player"
	add_child(player)
	
	player.position = Vector2(
		GameConfig.PlayerConfig.STARTING_X * GameConfig.TILE_SIZE,
		GameConfig.PlayerConfig.STARTING_Y * GameConfig.TILE_SIZE
	)
	
	print("✅ Player creado")
