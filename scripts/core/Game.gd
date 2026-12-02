extends Node2D

## Orquestador principal del juego
## Portado desde calima-online-client/js/core/Game.js

@onready var game_state  # No tipar explícitamente (es autoload)
@onready var tile_map: TileMap
@onready var camera: Camera2D
@onready var ui_layer: CanvasLayer
@onready var game_menu: CanvasLayer
var multiplayer_manager: MultiplayerManager = null
var _online_character_id: String = ""

func _ready() -> void:
	print("🎮 Inicializando Calima Online...")
	
	# Obtener GameState
	game_state = get_node_or_null("/root/GameState")
	if not game_state:
		print("⚠️ GameState no encontrado como autoload")
		return
	
	# Crear el jugador ahora que estamos en el juego
	game_state.create_player()
	
	# Guardar el id del personaje antes de consumir pending_character_data
	_online_character_id = str(game_state.pending_character_data.get("id", ""))
	
	# Aplicar datos del personaje si existen
	_apply_character_appearance()
	
	# Crear nodos necesarios
	_setup_nodes()
	
	# Generar mapa inicial
	_generate_initial_map()
	
	# Configurar cámara
	_setup_camera()
	
	# Crear UI básica
	_setup_ui()
	
	# Crear sistema de chat
	_setup_chat()
	
	# Crear menú del juego
	_setup_game_menu()
	
	# Modo online: conectar por Socket.IO y sincronizar jugadores
	if game_state.is_online:
		_setup_multiplayer()
	
	print("✅ Juego inicializado correctamente")

func _setup_nodes() -> void:
	# Crear TileMap para renderizar el mapa
	tile_map = TileMap.new()
	tile_map.name = "TileMap"
	add_child(tile_map)
	
	# Configurar el TileSet (lo crearemos después)
	_setup_tileset()
	
	# Crear cámara
	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)
	
	# Crear capa de UI
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	add_child(ui_layer)

func _setup_tileset() -> void:
	# Por ahora, crear un tileset básico con colores
	var tile_set = TileSet.new()
	tile_map.tile_set = tile_set
	
	# TODO: Aquí se configurarían los tiles con texturas reales
	# Por ahora dejamos el tileset vacío y renderizaremos con ColorRect

func _generate_initial_map() -> void:
	print("🗺️ Generando mapa inicial...")
	
	# Generar mapa usando MapGenerator
	var map_data = MapGenerator.generate_map(game_state.current_map)
	
	# Asignar al game_state
	game_state.map = map_data.map
	game_state.roof_layer = map_data.roof_layer
	game_state.door_layer = map_data.door_layer
	game_state.window_layer = map_data.window_layer
	game_state.prop_layer = map_data.prop_layer
	
	# Renderizar el mapa
	_render_map()
	
	print("✅ Mapa cargado: %dx%d" % [game_state.map.size(), game_state.map[0].size()])

func _render_map() -> void:
	# Limpiar renderizado anterior
	for child in get_children():
		if child.name.begins_with("Tile_"):
			child.queue_free()
	
	# Renderizar cada tile como un ColorRect con bordes
	for y in range(game_state.map.size()):
		for x in range(game_state.map[y].size()):
			var tile_type = game_state.map[y][x]
			var tile_colors = _get_tile_colors(tile_type)
			
			# Tile base
			var rect = ColorRect.new()
			rect.name = "Tile_%d_%d" % [x, y]
			rect.position = Vector2(x * GameConfig.TILE_SIZE, y * GameConfig.TILE_SIZE)
			rect.size = Vector2(GameConfig.TILE_SIZE, GameConfig.TILE_SIZE)
			rect.color = tile_colors.base
			add_child(rect)
			
			# Añadir borde/detalle si existe
			if tile_colors.has("border"):
				var border = ColorRect.new()
				border.name = "Border"
				border.size = Vector2(GameConfig.TILE_SIZE - 2, GameConfig.TILE_SIZE - 2)
				border.position = Vector2(1, 1)
				border.color = tile_colors.border
				rect.add_child(border)
			
			# Añadir efecto de variación para dar textura
			if tile_colors.has("variation"):
				_add_tile_variation(rect, tile_type)
			
			# Añadir animación de agua
			if tile_type == GameConfig.TileType.WATER:
				_animate_water_tile(rect)

func _get_tile_colors(tile_type: int) -> Dictionary:
	match tile_type:
		GameConfig.TileType.GRASS:
			return {
				"base": Color(0.2, 0.8, 0.2),
				"border": Color(0.15, 0.6, 0.15),
				"variation": true
			}
		GameConfig.TileType.WATER:
			return {
				"base": Color(0.2, 0.4, 0.8),
				"border": Color(0.1, 0.3, 0.6),
				"variation": true
			}
		GameConfig.TileType.STONE:
			return {
				"base": Color(0.5, 0.5, 0.5),
				"border": Color(0.3, 0.3, 0.3)
			}
		GameConfig.TileType.TREE:
			return {
				"base": Color(0.1, 0.5, 0.1),
				"border": Color(0.05, 0.3, 0.05)
			}
		GameConfig.TileType.WALL:
			return {
				"base": Color(0.3, 0.2, 0.1),
				"border": Color(0.2, 0.1, 0.05)
			}
		GameConfig.TileType.BUILDING:
			return {
				"base": Color(0.6, 0.6, 0.6),
				"border": Color(0.4, 0.4, 0.4)
			}
		GameConfig.TileType.FLOOR:
			return {
				"base": Color(0.7, 0.7, 0.7),
				"border": Color(0.5, 0.5, 0.5)
			}
		GameConfig.TileType.DUNGEON_WALL:
			return {
				"base": Color(0.2, 0.2, 0.2),
				"border": Color(0.1, 0.1, 0.1)
			}
		GameConfig.TileType.PATH:
			return {
				"base": Color(0.6, 0.5, 0.3),
				"border": Color(0.4, 0.35, 0.2),
				"variation": true
			}
		_:
			return {"base": Color.WHITE}

func _add_tile_variation(tile_rect: ColorRect, tile_type: int) -> void:
	# Añadir pequeños rectángulos de variación para dar textura
	var num_variations = randi() % 3  # 0-2 variaciones
	
	for i in range(num_variations):
		var variation = ColorRect.new()
		variation.name = "Variation_%d" % i
		variation.size = Vector2(
			randf_range(2, 6),
			randf_range(2, 6)
		)
		variation.position = Vector2(
			randf_range(0, GameConfig.TILE_SIZE - variation.size.x),
			randf_range(0, GameConfig.TILE_SIZE - variation.size.y)
		)
		
		# Color de variación ligeramente más oscuro o claro
		var base_color = tile_rect.color
		var brightness_offset = randf_range(-0.1, 0.1)
		variation.color = Color(
			clamp(base_color.r + brightness_offset, 0, 1),
			clamp(base_color.g + brightness_offset, 0, 1),
			clamp(base_color.b + brightness_offset, 0, 1),
			0.5  # Semi-transparente
		)
		
		tile_rect.add_child(variation)

func _setup_camera() -> void:
	# La cámara sigue al jugador
	camera.enabled = true
	camera.zoom = Vector2(2.5, 2.5)  # Zoom in para ver elementos más grandes
	
	# Centrar en el jugador si existe
	if game_state.player:
		camera.position = game_state.player.position

func _setup_ui() -> void:
	# Crear label de stats básico
	var stats_label = Label.new()
	stats_label.name = "StatsLabel"
	stats_label.position = Vector2(10, 10)
	stats_label.add_theme_font_size_override("font_size", 14)
	ui_layer.add_child(stats_label)
	
	# Crear label de posición
	var pos_label = Label.new()
	pos_label.name = "PosLabel"
	pos_label.position = Vector2(10, 40)
	pos_label.add_theme_font_size_override("font_size", 12)
	ui_layer.add_child(pos_label)
	
	# Crear label de controles
	var controls_label = Label.new()
	controls_label.name = "ControlsLabel"
	controls_label.position = Vector2(10, 60)
	controls_label.text = "Controles: WASD/Flechas para mover"
	controls_label.add_theme_font_size_override("font_size", 12)
	ui_layer.add_child(controls_label)

func _process(_delta: float) -> void:
	# Actualizar cámara para seguir al jugador
	if game_state and game_state.player:
		camera.position = game_state.player.position
		
		# Actualizar UI
		_update_ui()

func _update_ui() -> void:
	if not game_state or not game_state.player:
		return
	
	var stats_label = ui_layer.get_node_or_null("StatsLabel")
	if stats_label:
		var player = game_state.player
		stats_label.text = "HP: %d/%d | Mana: %d/%d | Nivel: %d | Oro: %d" % [
			player.hp, player.max_hp,
			player.mana, player.max_mana,
			player.level,
			player.gold
		]
	
	var pos_label = ui_layer.get_node_or_null("PosLabel")
	if pos_label:
		var player = game_state.player
		pos_label.text = "Pos: (%d, %d) | Mapa: %s" % [
			player.grid_x, player.grid_y,
			game_state.current_map
		]

func _setup_chat() -> void:
	# Cargar script de chat
	var chat_script = load("res://scripts/ui/ChatBox.gd")
	var chat = chat_script.new()
	chat.name = "ChatBox"
	
	# Conectar señal para enviar mensajes al servidor
	chat.message_sent.connect(_on_chat_message_sent)
	
	ui_layer.add_child(chat)
	print("💬 Chat system added")

func _on_chat_message_sent(text: String) -> void:
	print("📤 Chat message: %s" % text)
	
	# Mostrar burbuja sobre el jugador
	if game_state and game_state.player:
		game_state.player.show_chat_bubble(text, 3.0)
	
	# Añadir al historial del chat (ya se hace en ChatBox.send_message)
	# pero asegurar que se ve
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box:
		# El mensaje ya está en el historial porque ChatBox.send_message() 
		# llama a add_message() antes de emitir la señal
		pass
	
	# En modo online, ChatBox ya envía el mensaje al servidor (evento chat_message)

func _setup_multiplayer() -> void:
	multiplayer_manager = MultiplayerManager.new()
	multiplayer_manager.name = "MultiplayerManager"
	add_child(multiplayer_manager)
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box:
		multiplayer_manager.system_message.connect(
			func(text: String, type: String): chat_box.add_message("Sistema", text, type))
		chat_box.multiplayer_manager = multiplayer_manager
	multiplayer_manager.setup(self, _online_character_id)
	print("🌐 Multijugador inicializado")

func _setup_game_menu() -> void:
	# Cargar script del menú
	var menu_script = load("res://scripts/ui/GameMenu.gd")
	game_menu = menu_script.new()
	game_menu.name = "GameMenu"
	game_menu.process_mode = Node.PROCESS_MODE_ALWAYS  # Funciona incluso cuando el juego está pausado
	
	# Conectar señal para salir de la partida
	game_menu.quit_to_login_requested.connect(_on_quit_to_login_requested)
	
	add_child(game_menu)
	print("📋 Game menu added")
	
	# Añadir botón de menú a la UI
	_add_menu_button()

func _add_menu_button() -> void:
	# Crear botón de menú en la esquina superior derecha
	var menu_button = Button.new()
	menu_button.name = "MenuButton"
	menu_button.text = "☰ MENÚ"
	menu_button.position = Vector2(get_viewport().size.x - 120, 10)
	menu_button.custom_minimum_size = Vector2(110, 40)
	menu_button.add_theme_font_size_override("font_size", 16)
	menu_button.pressed.connect(_on_menu_button_pressed)
	ui_layer.add_child(menu_button)

func _on_menu_button_pressed() -> void:
	if game_menu:
		game_menu.open_menu()

func _apply_character_appearance() -> void:
	if not game_state or not game_state.player:
		return
	
	var char_data = game_state.pending_character_data
	if char_data.is_empty():
		return
	
	print("🎨 Aplicando apariencia del personaje...")
	
	# Aplicar datos básicos del personaje
	if char_data.has("name"):
		game_state.player.character_name = char_data.name
	if char_data.has("class"):
		game_state.player.character_class = char_data["class"]
	if char_data.has("race"):
		# Convertir raza a String si es necesario
		game_state.player.race = str(char_data.race)
	if char_data.has("level"):
		game_state.player.level = char_data.level
	
	# Aplicar colores visuales si el jugador tiene un sprite visual
	if char_data.has("tunic_color") and char_data.has("skin_color"):
		var tunic_color = char_data.tunic_color
		var skin_color = char_data.skin_color
		
		# Si el Player tiene un método para configurar colores, usarlo
		if game_state.player.has_method("set_appearance_colors"):
			game_state.player.set_appearance_colors(tunic_color, skin_color)
			print("✅ Colores aplicados al jugador")
		else:
			# Guardar colores en el jugador para uso futuro
			game_state.player.set_meta("tunic_color", tunic_color)
			game_state.player.set_meta("skin_color", skin_color)
			print("✅ Colores guardados en metadata del jugador")
	
	# Limpiar datos pendientes
	game_state.pending_character_data = {}

func _on_quit_to_login_requested() -> void:
	print("🚪 Saliendo de la partida y volviendo a selección de personajes...")
	
	# NO limpiar la sesión guardada - el usuario puede volver a entrar
	# NO resetear el game_state completamente - solo limpiar el jugador y entidades
	
	# Cerrar la sesión online (el servidor guarda la posición al desconectar)
	var socket_client = get_node_or_null("/root/SocketClient")
	if socket_client and game_state and game_state.is_online:
		socket_client.disconnect_from_server()
	
	# Eliminar el jugador del juego
	if game_state and game_state.player:
		game_state.player.queue_free()
		game_state.player = null
	
	# Limpiar entidades del mundo
	if game_state:
		for enemy in game_state.enemies:
			if enemy:
				enemy.queue_free()
		game_state.enemies.clear()
		
		for npc in game_state.npcs:
			if npc:
				npc.queue_free()
		game_state.npcs.clear()
		
		for op in game_state.online_players.values():
			if is_instance_valid(op):
				op.queue_free()
		game_state.online_players.clear()
		game_state.synced_npcs.clear()
	
	# Volver a la pantalla de login (que detectará sesión y mostrará personajes)
	get_tree().change_scene_to_file("res://scenes/LoginScreen.tscn")

func _animate_water_tile(water_tile: ColorRect) -> void:
	# Añadir overlay de ondas sobre el agua
	var wave_overlay = ColorRect.new()
	wave_overlay.name = "WaveOverlay"
	wave_overlay.size = water_tile.size
	wave_overlay.color = Color(0.4, 0.6, 1.0, 0.3)
	water_tile.add_child(wave_overlay)
	
	# Animar el overlay con efecto de ola
	var random_delay = randf_range(0, 2.0)
	await get_tree().create_timer(random_delay).timeout
	
	var tween = create_tween()
	tween.set_loops()  # Loop infinito
	
	# Animar opacidad para efecto de ola
	tween.tween_property(wave_overlay, "color:a", 0.5, 1.5)
	tween.tween_property(wave_overlay, "color:a", 0.1, 1.5)
	
	# Animar posición para efecto de movimiento
	var original_y = wave_overlay.position.y
	tween.parallel().tween_property(wave_overlay, "position:y", original_y - 2, 1.5)
	tween.tween_property(wave_overlay, "position:y", original_y, 1.5)
