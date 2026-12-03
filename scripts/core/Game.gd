extends Node2D

## Orquestador principal del juego
## Portado desde calima-online-client/js/core/Game.js

@onready var game_state  # No tipar explícitamente (es autoload)
var map_renderer: MapRenderer
var roof_renderer: RoofRenderer
var npc_controller: NPCController
var mobile_controls: Control = null
var hud: Control = null
const UIScale = preload("res://scripts/ui/UIScale.gd")
const GameHUDScript = preload("res://scripts/ui/GameHUD.gd")
var _transitioning := false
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
	
	# Controles táctiles (móvil / tablet / navegador móvil)
	_setup_mobile_controls()
	
	# Modo online: conectar por Socket.IO y sincronizar jugadores
	if game_state.is_online:
		_setup_multiplayer()
	
	print("✅ Juego inicializado correctamente")

func _setup_nodes() -> void:
	# Renderizador de los mapas del servidor (un solo nodo, dibujado con _draw)
	map_renderer = MapRenderer.new()
	map_renderer.name = "MapRenderer"
	add_child(map_renderer)

	# NPCs de ciudad, enemigos (offline) y NPCs del servidor (online)
	npc_controller = NPCController.new()
	npc_controller.name = "NPCs"
	add_child(npc_controller)

	# Techos de los edificios por encima del jugador (z 10)
	roof_renderer = RoofRenderer.new()
	roof_renderer.name = "Roofs"
	roof_renderer.z_index = 15
	add_child(roof_renderer)
	
	# Crear cámara
	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)
	
	# Crear capa de UI
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	add_child(ui_layer)
	npc_controller.setup(ui_layer)
	npc_controller.message.connect(_system_message)

func _generate_initial_map() -> void:
	var map_id: String = game_state.current_map
	if not WorldMaps.has_map(map_id):
		map_id = WorldMaps.DEFAULT_MAP
	var spawn_at_default: bool = not game_state.is_online
	load_map(map_id, -1, -1, spawn_at_default)
	if game_state.player:
		game_state.player.moved.connect(_on_player_moved)
		game_state.player.map_edge_reached.connect(_on_map_edge_reached)

## Carga un mapa del servidor (res://data/maps) y coloca al jugador.
## x/y < 0 => usar playerSpawn del mapa si use_spawn, o mantener posición.
func load_map(map_id: String, x: int = -1, y: int = -1, use_spawn: bool = false) -> bool:
	var layers := WorldMaps.build_layers(map_id)
	if layers.is_empty():
		push_warning("Mapa no disponible en el cliente: %s" % map_id)
		return false
	game_state.current_map = map_id
	game_state.map_layers = layers
	game_state.map = layers.map
	game_state.roof_layer = layers.roof_layer
	game_state.door_layer = layers.door_layer
	game_state.window_layer = layers.window_layer
	game_state.prop_layer = layers.prop_layer
	map_renderer.set_layers(layers)
	roof_renderer.set_layers(layers)
	_update_camera_limits()

	var player = game_state.player
	if player:
		if x < 0 or y < 0:
			if use_spawn:
				x = int(layers.spawn.get("x", GameConfig.PlayerConfig.STARTING_X))
				y = int(layers.spawn.get("y", GameConfig.PlayerConfig.STARTING_Y))
			else:
				x = player.grid_x
				y = player.grid_y
		var pos := WorldMaps.find_walkable_near(layers, x, y)
		player.set_grid_position(pos.x, pos.y)
		roof_renderer.update_player(pos.x, pos.y)
		if camera:
			camera.position = player.position
			camera.reset_smoothing()
	npc_controller.reload(map_id)
	print("🗺️ Mapa cargado: %s (%s) %dx%d" % [map_id, layers.name, layers.map[0].size(), layers.map.size()])
	return true

## Cambia de mapa (portal o borde) y lo notifica al servidor como hace el front web
func change_map(target_map: String, tx: int, ty: int) -> void:
	if _transitioning or target_map == game_state.current_map and tx < 0:
		return
	if not WorldMaps.has_map(target_map):
		_system_message("%s aún no está disponible." % target_map, "warning")
		return
	_transitioning = true
	if load_map(target_map, tx, ty):
		_system_message("Has llegado a %s" % game_state.map_layers.name, "info")
		var socket_client = get_node_or_null("/root/SocketClient")
		if game_state.is_online and socket_client and socket_client.is_connected_to_server():
			socket_client.sync_player_position(game_state.player.grid_x, game_state.player.grid_y, target_map)
	_transitioning = false

func _on_player_moved(x: int, y: int) -> void:
	roof_renderer.update_player(x, y)
	npc_controller.on_player_moved(x, y)
	var portal := WorldMaps.get_portal_at(game_state.map_layers, x, y)
	if not portal.is_empty():
		# Diferido: primero se sincroniza el paso al portal en el mapa actual
		change_map.call_deferred(str(portal.get("targetMap", "")),
			int(portal.get("targetX", -1)), int(portal.get("targetY", -1)))

func _on_map_edge_reached(dx: int, dy: int) -> void:
	var p = game_state.player
	var t := WorldMaps.get_edge_transition(game_state.map_layers, p.grid_x, p.grid_y, dx, dy)
	if not t.is_empty():
		change_map(t.targetMap, t.targetX, t.targetY)

func _system_message(text: String, type: String = "info") -> void:
	var chat_box = ui_layer.get_node_or_null("ChatBox") if ui_layer else null
	if chat_box:
		chat_box.add_message("Sistema", text, type)

func _update_camera_limits() -> void:
	if not camera or game_state.map.is_empty():
		return
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = game_state.map[0].size() * GameConfig.TILE_SIZE
	camera.limit_bottom = game_state.map.size() * GameConfig.TILE_SIZE

func _setup_camera() -> void:
	# La cámara sigue al jugador
	camera.enabled = true
	camera.zoom = Vector2(2.5, 2.5)  # Zoom in para ver elementos más grandes
	
	# Centrar en el jugador si existe
	if game_state.player:
		camera.position = game_state.player.position

func _setup_ui() -> void:
	# HUD con barras de vida/maná, nivel, oro y mapa (escalado para móvil)
	hud = GameHUDScript.new()
	hud.name = "HUD"
	ui_layer.add_child(hud)
	
	# Ayuda de teclado (solo escritorio; se oculta con controles táctiles)
	var controls_label = Label.new()
	controls_label.name = "ControlsLabel"
	controls_label.position = Vector2(10, hud.bottom_y() + 6)
	controls_label.text = "Controles: WASD/Flechas para mover · Espacio atacar · E hablar · Enter chat"
	controls_label.add_theme_font_size_override("font_size", 12)
	ui_layer.add_child(controls_label)
	get_viewport().size_changed.connect(_layout_ui)

## Zona libre entre el HUD (arriba) y los controles táctiles (abajo) para chat y diálogos
func free_ui_area() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var m := UIScale.MARGIN * UIScale.factor(vp)
	var top: float = (hud.bottom_y() if hud else 0.0) + m
	if not mobile_controls:
		return Rect2(m, top, vp.x - 2.0 * m, maxf(vp.y - m - top, 0.0))
	# Opción A: franja a todo el ancho por encima de los controles (vertical)
	var band := Rect2(m, top, vp.x - 2.0 * m, maxf(mobile_controls.controls_top() - m - top, 0.0))
	# Opción B: columna central entre cruceta y botones hasta abajo (horizontal)
	var gap: Vector2 = mobile_controls.center_gap()
	var col := Rect2(gap.x + m, top, maxf(gap.y - gap.x - 2.0 * m, 0.0), maxf(vp.y - m - top, 0.0))
	return band if band.get_area() >= col.get_area() else col

## Recolocar HUD, botón de menú, chat y diálogo (al cambiar tamaño/orientación)
func _layout_ui() -> void:
	if hud:
		hud._layout()
	var vp := get_viewport().get_visible_rect().size
	var f := UIScale.factor(vp)
	var menu_button = ui_layer.get_node_or_null("MenuButton")
	if menu_button:
		menu_button.add_theme_font_size_override("font_size", UIScale.font(16, f))
		menu_button.size = Vector2(110, 40) * f
		menu_button.position = Vector2(vp.x - menu_button.size.x - UIScale.MARGIN * f, UIScale.MARGIN * f)
	var area := free_ui_area()
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box and chat_box.mobile_mode:
		chat_box.set_mobile_area(area)
	if npc_controller:
		npc_controller.set_dialog_area(area)

func _process(_delta: float) -> void:
	# Actualizar cámara para seguir al jugador
	if game_state and game_state.player:
		camera.position = game_state.player.position
		
		# Actualizar UI
		_update_ui()

func _update_ui() -> void:
	if not game_state or not game_state.player or not hud:
		return
	var player = game_state.player
	hud.update_stats(player.hp, player.max_hp, player.mana, player.max_mana, player.level,
		player.gold, str(game_state.current_map), Vector2i(player.grid_x, player.grid_y))

func _setup_chat() -> void:
	# Cargar script de chat
	# Instanciar la escena (ChatBox.gd necesita sus nodos hijos: lista, input, botón)
	var chat = load("res://scenes/ChatBox.tscn").instantiate()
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
	# El servidor manda el mapa/posición guardados: recargar ese mapa
	multiplayer_manager.game_joined.connect(_on_online_game_joined)
	multiplayer_manager.setup(self, _online_character_id)
	print("🌐 Multijugador inicializado")

## Al entrar online: sincronizar mapas con el servidor (maestro) y cargar el mapa guardado
func _on_online_game_joined(data: Dictionary) -> void:
	await _sync_server_maps(str(data.get("mapsVersion", "")))
	if not load_map(game_state.current_map):
		_system_message("El mapa %s no está disponible en este cliente." % game_state.current_map, "warning")

func _sync_server_maps(expected_version: String) -> void:
	var api = get_node_or_null("/root/ApiClient")
	var base_url: String = api.get_base_url() if api else "http://localhost:3000/api"
	var map_sync := MapSync.new()
	map_sync.name = "MapSync"
	add_child(map_sync)
	var result: Dictionary = await map_sync.sync_maps(base_url, expected_version)
	map_sync.queue_free()
	if result.has("error"):
		_system_message("No se pudieron comprobar los mapas del servidor; se usan los locales.", "warning")
	elif not result.downloaded.is_empty():
		_system_message("%d mapa(s) actualizado(s) desde el servidor." % result.downloaded.size(), "info")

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
	menu_button.text = "MENÚ"
	menu_button.pressed.connect(_on_menu_button_pressed)
	ui_layer.add_child(menu_button)
	_layout_ui()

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

func _setup_mobile_controls(force: bool = false) -> void:
	if mobile_controls or (not force and not MobileControls.should_show()):
		return
	mobile_controls = MobileControls.new()
	mobile_controls.name = "MobileControls"
	mobile_controls.chat_requested.connect(_on_mobile_chat_requested)
	ui_layer.add_child(mobile_controls)
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box:
		chat_box.chat_state_changed.connect(mobile_controls.set_chat_state)
		chat_box.set_mobile_mode(true)
	if npc_controller and not npc_controller.dialog_opened.is_connected(_on_npc_dialog_opened):
		npc_controller.dialog_opened.connect(_on_npc_dialog_opened)
	_layout_ui()
	var controls_label = ui_layer.get_node_or_null("ControlsLabel")
	if controls_label:
		controls_label.visible = false
	print("📱 Controles táctiles activados")

func _on_mobile_chat_requested() -> void:
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box:
		# El botón CHAT abre y cierra el panel; para escribir se toca el campo de texto
		chat_box.toggle_chat()
		if chat_box.is_visible_chat and npc_controller:
			npc_controller.close_dialog()

## En móvil no caben chat y diálogo a la vez en la zona libre: cerrar el chat
func _on_npc_dialog_opened() -> void:
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if mobile_controls and chat_box and chat_box.is_visible_chat:
		chat_box.hide_chat()

## Si el navegador no anunció pantalla táctil, mostrar los controles al primer toque
func _input(event: InputEvent) -> void:
	if mobile_controls == null and event is InputEventScreenTouch and event.pressed:
		_setup_mobile_controls(true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_attack_in_front()
	elif event.is_action_pressed("interact"):
		var p = game_state.player if game_state else null
		if p:
			var t: Vector2 = Vector2(p.grid_x, p.grid_y) + p.heading_to_vector()
			if not npc_controller.interact(int(t.x), int(t.y)):
				_system_message("No hay nadie con quien hablar.", "info")

## Ataque cuerpo a cuerpo a la casilla de enfrente (jugadores online y NPCs del servidor)
func _attack_in_front() -> void:
	var player = game_state.player if game_state else null
	if not player or not player.is_alive:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - player.last_attack_time < GameConfig.Combat.ATTACK_COOLDOWN:
		return
	var target: Vector2 = Vector2(player.grid_x, player.grid_y) + player.heading_to_vector()
	if player.is_ghost:
		return
	var socket_client = get_node_or_null("/root/SocketClient")
	var online: bool = game_state.is_online and socket_client and socket_client.is_connected_to_server()
	if online:
		for sid in game_state.online_players:
			var op = game_state.online_players[sid]
			if is_instance_valid(op) and op.grid_x == int(target.x) and op.grid_y == int(target.y):
				player.last_attack_time = now
				socket_client.attack_player(str(sid), player.grid_x, player.grid_y)
				_system_message("Atacas a %s" % op.username, "combat")
				return
	elif game_state.is_online:
		_system_message("Sin conexión con el servidor.", "warning")
		return
	if npc_controller.attack_at(int(target.x), int(target.y)):
		player.last_attack_time = now
		return
	_system_message("No hay nadie a quien atacar.", "info")
