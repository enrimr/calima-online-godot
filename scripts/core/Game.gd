extends Node2D

## Orquestador principal del juego
## Portado desde calima-online-client/js/core/Game.js

@onready var game_state  # No tipar explícitamente (es autoload)
var map_renderer: MapRenderer
var neighbor_root: Node2D  # mundo continuo: mapas contiguos pintados junto al borde
var cloud_sea: CloudSea
var roof_renderer: RoofRenderer
var tree_renderer: TreeRenderer
var canopy_renderer: TreeRenderer
var npc_controller: NPCController
var ground_items: GroundItems
var neighbor_view: NeighborView
var mobile_controls: Control = null
var hud: Control = null
const UIScale = preload("res://scripts/ui/UIScale.gd")
const GameHUDScript = preload("res://scripts/ui/GameHUD.gd")
const GamePanelsScript = preload("res://scripts/ui/GamePanels.gd")
const QuickBarsScript = preload("res://scripts/ui/QuickBars.gd")
const MinimapScript = preload("res://scripts/ui/Minimap.gd")
var panels: Control = null  # Inventario / Equipo / Hechizos / Comercio
var minimap: Control = null
var quick_bars: Control = null  # Barras fijas de inventario y hechizos (como el web)
var _last_spell := ""
var _save_pending := false
var _next_save_ms := 0
var _transitioning := false
var _map_banner: Label = null
var _map_banner_tween: Tween = null
@onready var camera: Camera2D
@onready var ui_layer: CanvasLayer
## Borde inferior de la barra superior (HUD + botones), ver _layout_ui
var _top_bar_bottom := 0.0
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
	if game_menu:
		game_menu.set_controls_shown(mobile_controls != null)
	
	# Modo online: conectar por Socket.IO y sincronizar jugadores
	if game_state.is_online:
		_setup_multiplayer()
	
	print("✅ Juego inicializado correctamente")

func _setup_nodes() -> void:
	# Renderizador de los mapas del servidor (un solo nodo, dibujado con _draw)
	# Mapas contiguos detrás del actual (el actual tapa las 2 casillas de solape)
	neighbor_root = Node2D.new()
	neighbor_root.name = "NeighborMaps"
	add_child(neighbor_root)
	map_renderer = MapRenderer.new()
	map_renderer.name = "MapRenderer"
	add_child(map_renderer)

	# Árboles grandes como en la web: el árbol bajo las entidades y la copa
	# por encima (z 12: sobre jugador y NPCs, bajo los techos), para que quien
	# pase por detrás quede oculto
	tree_renderer = TreeRenderer.new(false)
	tree_renderer.name = "Trees"
	add_child(tree_renderer)
	canopy_renderer = TreeRenderer.new(true)
	canopy_renderer.name = "TreeCanopies"
	canopy_renderer.z_index = 12
	add_child(canopy_renderer)

	# NPCs de ciudad, enemigos (offline) y NPCs del servidor (online)
	npc_controller = NPCController.new()
	npc_controller.name = "NPCs"
	add_child(npc_controller)
	ground_items = GroundItems.new()
	ground_items.name = "GroundItems"
	add_child(ground_items)
	move_child(ground_items, npc_controller.get_index())
	# Mundo continuo: lo que hay al otro lado del borde (solo se ve)
	neighbor_view = NeighborView.new()
	neighbor_view.name = "NeighborView"
	add_child(neighbor_view)

	# Techos de los edificios por encima del jugador (z 10)
	roof_renderer = RoofRenderer.new()
	roof_renderer.name = "Roofs"
	roof_renderer.z_index = 15
	add_child(roof_renderer)
	
	# Crear cámara
	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)
	
	# Mar de nubes de los mapas altos (pantalla, por debajo de la UI)
	var clouds_layer := CanvasLayer.new()
	clouds_layer.name = "CloudSeaLayer"
	add_child(clouds_layer)
	cloud_sea = CloudSea.new()
	cloud_sea.camera = camera
	cloud_sea.visible = false
	clouds_layer.add_child(cloud_sea)

	# Crear capa de UI
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	add_child(ui_layer)
	npc_controller.setup(ui_layer)
	npc_controller.message.connect(_system_message)
	ground_items.message.connect(_system_message)
	ground_items.changed.connect(_mark_dirty)
	npc_controller.loot_on_ground.connect(func(drops: Array):
		for d in drops:
			if d is Dictionary:
				ground_items.add_server_drop(d))

func _generate_initial_map() -> void:
	var map_id: String = game_state.current_map
	if not WorldMaps.has_map(map_id):
		map_id = WorldMaps.DEFAULT_MAP
	var spawn_at_default: bool = not game_state.is_online
	load_map(map_id, -1, -1, spawn_at_default)
	if game_state.player:
		game_state.player.moved.connect(_on_player_moved)
		game_state.player.map_edge_reached.connect(_on_map_edge_reached)
		game_state.player.door_opened.connect(func(_x, _y): map_renderer.queue_redraw())
		game_state.player.died.connect(_on_player_died)
		game_state.player.hp_changed.connect(_on_player_hp_sfx)
		game_state.player.level_up.connect(func(_l): _sfx("pickup", 1.5))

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
	tree_renderer.set_layers(layers)
	canopy_renderer.set_layers(layers)
	roof_renderer.set_layers(layers)
	if cloud_sea:
		cloud_sea.set_map(map_id)
	_update_neighbors(layers)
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
	# Online: puertas abiertas/cerradas según el servidor
	if multiplayer_manager:
		multiplayer_manager.apply_doors()
	if ground_items:
		ground_items.refresh()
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
		show_map_banner(str(game_state.map_layers.name))
		var socket_client = get_node_or_null("/root/SocketClient")
		if game_state.is_online and socket_client and socket_client.is_connected_to_server():
			socket_client.sync_player_position(game_state.player.grid_x, game_state.player.grid_y, target_map)
	_transitioning = false

## Como en el web (dropAllPlayerItems): al morir se tiran todos los objetos al suelo
func _on_player_died() -> void:
	if ground_items and game_state.player and ground_items.drop_all(game_state.player) > 0:
		_mark_dirty()

func _on_player_moved(x: int, y: int) -> void:
	roof_renderer.update_player(x, y)
	npc_controller.on_player_moved(x, y)
	if ground_items and not game_state.player.is_ghost:  # los fantasmas no recogen objetos
		var items_before: int = game_state.dropped_items.size()
		ground_items.pick_up_at(game_state.player, x, y)
		if game_state.dropped_items.size() < items_before:
			_sfx("pickup")
	if panels:
		panels.on_player_moved(x, y)
		panels.near_water = Boat.near_water(game_state, x, y)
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

var _neighbor_dirs: Dictionary = {}

## Mundo continuo: pinta los mapas contiguos (suelo y árboles) alrededor del actual
func _update_neighbors(layers: Dictionary) -> void:
	_neighbor_dirs.clear()
	if not neighbor_root:
		return
	for c in neighbor_root.get_children():
		c.queue_free()
	var ts := float(GameConfig.TILE_SIZE)
	for n in WorldMaps.get_neighbors(layers):
		_neighbor_dirs[n.dir] = true
		var holder := Node2D.new()
		holder.name = "Neighbor_%s" % n.dir
		holder.position = Vector2(n.offset) * ts
		var mr := MapRenderer.new()
		mr.set_layers(n.layers)
		holder.add_child(mr)
		var tr := TreeRenderer.new(false)
		tr.set_layers(n.layers)
		holder.add_child(tr)
		# Tejados de sus casas (siempre cerrados: no se entra desde aquí)
		if n.layers.has("roof_layer"):
			var rr := RoofRenderer.new()
			rr.z_index = 15
			rr.set_layers(n.layers)
			holder.add_child(rr)
		neighbor_root.add_child(holder)

func _update_camera_limits() -> void:
	if not camera or game_state.map.is_empty():
		return
	# Por los lados con mapa contiguo la cámara no se frena: se ve el mapa vecino
	var far := 1000000
	camera.limit_left = -far if _neighbor_dirs.has("west") else 0
	camera.limit_top = -far if _neighbor_dirs.has("north") else 0
	camera.limit_right = far if _neighbor_dirs.has("east") else game_state.map[0].size() * GameConfig.TILE_SIZE
	camera.limit_bottom = far if _neighbor_dirs.has("south") else game_state.map.size() * GameConfig.TILE_SIZE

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
	controls_label.text = "Controles: WASD/Flechas mover · Espacio atacar · E hablar · I inventario · K hechizos · Q lanzar · M minimapa · Enter chat"
	controls_label.add_theme_font_size_override("font_size", 12)
	ui_layer.add_child(controls_label)
	# Inventario, equipo, hechizos y comercio
	panels = GamePanelsScript.new()
	panels.name = "GamePanels"
	panels.player = game_state.player if game_state else null
	ui_layer.add_child(panels)
	panels.message.connect(_system_message)
	panels.changed.connect(_mark_dirty)
	panels.cast_requested.connect(_cast_spell)
	panels.drop_requested.connect(func(id, qty):
		var res: Dictionary = ground_items.drop(game_state.player, id, qty)
		_system_message(str(res.message), "info" if res.ok else "warning"))
	panels.build_boat_requested.connect(_build_boat)
	npc_controller.trade_requested.connect(func(npc): panels.open_trade(npc))
	# Barras fijas de inventario y hechizos (barra inferior del web)
	quick_bars = QuickBarsScript.new()
	quick_bars.name = "QuickBars"
	quick_bars.player = game_state.player if game_state else null
	ui_layer.add_child(quick_bars)
	quick_bars.use_requested.connect(_use_item_from_bar)
	quick_bars.cast_requested.connect(func(key): _cast_spell(key, false))
	quick_bars.layout_changed.connect(_layout_ui)
	for b in [["InventoryButton", "Inventario (I)", "inventory", "bag"], ["SpellsButton", "Hechizos (K)", "spells", "spell"]]:
		var btn := Button.new()
		btn.name = b[0]
		GameHUDScript.style_top_button(btn, b[3], b[1])
		btn.pressed.connect(func(): _toggle_panel(b[2]))
		ui_layer.add_child(btn)
	minimap = MinimapScript.new()
	minimap.name = "Minimap"
	ui_layer.add_child(minimap)
	get_viewport().size_changed.connect(_layout_ui)
	var settings = get_node_or_null("/root/Settings")
	if settings:  # al cambiar el tamaño de los botones táctiles se recoloca la UI
		settings.changed.connect(_layout_ui)

## Cartel temporal con el nombre del mapa al llegar (aparece, se mantiene y se desvanece)
func show_map_banner(map_name: String) -> void:
	if not ui_layer or map_name == "":
		return
	if not _map_banner:
		_map_banner = Label.new()
		_map_banner.name = "MapBanner"
		_map_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_map_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_map_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
		_map_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		ui_layer.add_child(_map_banner)
	var vp := get_viewport().get_visible_rect().size
	var f := UIScale.factor(vp)
	_map_banner.text = map_name
	_map_banner.add_theme_font_size_override("font_size", UIScale.font(30, f))
	_map_banner.add_theme_constant_override("outline_size", int(round(6 * f)))
	_map_banner.position = Vector2(0, vp.y * 0.22)
	_map_banner.size = Vector2(vp.x, 60 * f)
	_map_banner.modulate.a = 0.0
	_map_banner.visible = true
	if _map_banner_tween and _map_banner_tween.is_valid():
		_map_banner_tween.kill()
	_map_banner_tween = create_tween()
	_map_banner_tween.tween_property(_map_banner, "modulate:a", 1.0, 0.3)
	_map_banner_tween.tween_interval(1.8)
	_map_banner_tween.tween_property(_map_banner, "modulate:a", 0.0, 0.6)
	_map_banner_tween.tween_callback(func(): _map_banner.visible = false)

## Zona libre entre el HUD (arriba) y los controles táctiles (abajo) para chat y diálogos
func free_ui_area() -> Rect2:
	var a := _base_free_area()
	if quick_bars and quick_bars.visible:
		var gap := 6.0 * UIScale.factor(get_viewport().get_visible_rect().size)
		a.size.y = maxf(a.size.y - quick_bars.height() - gap, 0.0)
	return a

## Zona libre sin descontar las barras de inventario/hechizos (que van pegadas a su borde inferior)
func _base_free_area() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var m := UIScale.MARGIN * UIScale.factor(vp)
	var top: float = maxf(_top_bar_bottom, hud.bottom_y() if hud else 0.0) + m
	if not mobile_controls or not mobile_controls.visible:
		return Rect2(m, top, vp.x - 2.0 * m, maxf(vp.y - m - top, 0.0))
	# Opción A: franja a todo el ancho por encima de los controles (vertical)
	var band := Rect2(m, top, vp.x - 2.0 * m, maxf(mobile_controls.controls_top() - m - top, 0.0))
	# Opción B: columna central entre cruceta y botones hasta abajo (horizontal)
	var gap: Vector2 = mobile_controls.center_gap()
	var col := Rect2(gap.x + m, top, maxf(gap.y - gap.x - 2.0 * m, 0.0), maxf(vp.y - m - top, 0.0))
	return band if band.get_area() >= col.get_area() else col

## Recolocar HUD, botón de menú, chat y diálogo (al cambiar tamaño/orientación)
## Si HUD y botones (inventario, hechizos, menú) no caben en una fila (móvil en vertical),
## el HUD ocupa todo el ancho y los botones van en una segunda fila, sin solaparse.
func _layout_ui() -> void:
	var vp := get_viewport().get_visible_rect().size
	var f := UIScale.factor(vp)
	var m := UIScale.MARGIN * f
	var gap := 6.0 * f
	var menu_button = ui_layer.get_node_or_null("MenuButton")
	var buttons: Array = []
	for n in ["InventoryButton", "SpellsButton"]:
		var b = ui_layer.get_node_or_null(n)
		if b:
			buttons.append(b)
	if menu_button:
		buttons.append(menu_button)
	# Botones cuadrados con icono, como .hud-quick-btn del web
	var base_w := {"InventoryButton": 40.0, "SpellsButton": 40.0, "MenuButton": 40.0}
	var row_w := 0.0
	for b in buttons:
		row_w += base_w.get(String(b.name), 110.0) * f
	row_w += gap * maxf(buttons.size() - 1, 0)
	# HUD a la izquierda de los botones si cabe con un ancho mínimo; si no, dos filas
	var hud_w := minf(GameHUDScript.BASE_WIDTH * f, vp.x - 2.0 * m - gap - row_w)
	var stacked := hud_w < GameHUDScript.MIN_WIDTH * f
	if hud:
		hud.width_override = vp.x - 2.0 * m if stacked else hud_w
		hud._layout()
	var row_y := m
	var row_h := 40.0 * f
	if stacked:
		row_y = (hud.bottom_y() if hud else 0.0) + gap
		# Repartir el ancho completo entre los botones
		var each := (vp.x - 2.0 * m - gap * maxf(buttons.size() - 1, 0)) / maxf(buttons.size(), 1)
		var x := m
		for b in buttons:
			b.size = Vector2(each, row_h)
			b.position = Vector2(x, row_y)
			x += each + gap
	else:
		var right: float = vp.x - m
		for i in range(buttons.size() - 1, -1, -1):
			var b = buttons[i]
			b.size = Vector2(base_w.get(String(b.name), 110.0) * f, row_h)
			right -= b.size.x
			b.position = Vector2(right, row_y)
			right -= gap
	for b in buttons:
		b.add_theme_font_size_override("font_size", UIScale.font(16 if b == menu_button else 14, f))
	_top_bar_bottom = maxf(hud.bottom_y() if hud else 0.0, row_y + row_h if not buttons.is_empty() else 0.0)
	if minimap:
		var side: float = minimap.side()
		minimap.size = Vector2.ONE * side
		minimap.position = Vector2(vp.x - side - m, row_y + row_h + gap)
	if quick_bars:
		quick_bars.player = game_state.player if game_state else null
		var bars_area := _base_free_area()
		var chat_node = ui_layer.get_node_or_null("ChatBox")
		if chat_node and not chat_node.mobile_mode and chat_node.visible:
			# Escritorio: el chat ocupa la esquina inferior izquierda; las barras van a su derecha
			var cut: float = chat_node.get_global_rect().end.x + m - bars_area.position.x
			bars_area.position.x += cut
			bars_area.size.x = maxf(bars_area.size.x - cut, 0.0)
		quick_bars.place(bars_area, f)
	var area := free_ui_area()
	var chat_box = ui_layer.get_node_or_null("ChatBox")
	if chat_box and chat_box.mobile_mode:
		chat_box.set_mobile_area(area)
	if npc_controller:
		npc_controller.set_dialog_area(area)
	if panels:
		panels.set_area(area)

func _process(_delta: float) -> void:
	# Actualizar cámara para seguir al jugador
	if game_state and game_state.player:
		camera.position = game_state.player.position
		# Con inventario/hechizos abiertos, el jugador se ve en el hueco libre y no debajo de la ventana
		var target := Vector2.ZERO
		if panels and panels.is_open():
			target = (get_viewport().get_visible_rect().size * 0.5 - panels.view_point()) / camera.zoom
		camera.offset = target
		
		# Actualizar UI
		_update_ui()
		for msg in Criminality.decay(game_state.player, Time.get_ticks_msec()):
			_system_message(msg, "warning")
			_mark_dirty()
	if _save_pending and Time.get_ticks_msec() >= _next_save_ms:
		_save_character()

func _update_ui() -> void:
	if not game_state or not game_state.player or not hud:
		return
	var player = game_state.player
	hud.update_stats(player.hp, player.max_hp, player.mana, player.max_mana, player.level,
		player.gold, str(game_state.current_map), Vector2i(player.grid_x, player.grid_y),
		player.experience, player.calculate_exp_needed(player.level))
	if mobile_controls and mobile_controls.set_spell_available(can_cast_spells()):
		_layout_ui()
	if minimap:
		var chat_box = ui_layer.get_node_or_null("ChatBox")
		var dialog = npc_controller.get_dialog() if npc_controller else null
		minimap.covered = (panels != null and panels.is_open()) \
			or (chat_box != null and chat_box.mobile_mode and chat_box.visible) \
			or (dialog != null and is_instance_valid(dialog) and dialog.visible)
	if quick_bars:
		var hide_bars: bool = panels != null and panels.is_open()
		if quick_bars.suppressed != hide_bars:
			quick_bars.suppressed = hide_bars
			quick_bars.refresh()
			_layout_ui()
			if hide_bars:
				panels.refresh()  # vuelve a medir la ventana con la zona libre ya ampliada
		if quick_bars.player != player:
			quick_bars.player = player
			_layout_ui()
		quick_bars.refresh()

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
	var socket_client = get_node_or_null("/root/SocketClient")
	if socket_client:
		socket_client.on("player_attack_result", _on_player_attack_result)
		socket_client.on("player_attacked", _on_player_attacked)
		socket_client.on("boat_built", _on_boat_built)
		socket_client.on("boat_build_failed", func(data): _system_message(Boat.failure_message(data if data is Dictionary else {}), "warning"))
	print("🌐 Multijugador inicializado")

## Al entrar online: sincronizar mapas con el servidor (maestro) y cargar el mapa guardado
func _on_online_game_joined(data: Dictionary) -> void:
	var char_data = data.get("characterData", {})
	if char_data is Dictionary and game_state.player:
		ItemSystem.load_from(game_state.player, char_data)
		if game_state.player.criminal_points > 0:
			_system_message("⚖️ Status: %s (%d puntos)" % [Criminality.status_text(game_state.player.criminal_points),
				game_state.player.criminal_points], "info")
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

func _on_faction_requested(faction_id: String) -> void:
	if multiplayer_manager:
		multiplayer_manager.request_faction(faction_id)

func _setup_game_menu() -> void:
	# Cargar script del menú
	var menu_script = load("res://scripts/ui/GameMenu.gd")
	game_menu = menu_script.new()
	game_menu.name = "GameMenu"
	game_menu.process_mode = Node.PROCESS_MODE_ALWAYS  # Funciona incluso cuando el juego está pausado
	
	# Conectar señal para salir de la partida
	game_menu.quit_to_login_requested.connect(_on_quit_to_login_requested)
	game_menu.faction_requested.connect(_on_faction_requested)
	game_menu.action_requested.connect(_on_menu_action)
	
	add_child(game_menu)
	print("📋 Game menu added")
	
	# Añadir botón de menú a la UI
	_add_menu_button()

## Opciones del menú (las mismas que el menú del web)
func _on_menu_action(action: String) -> void:
	if action.begins_with("notify:"):
		_system_message(action.substr(7), "info")
		return
	match action:
		"minimap":
			if minimap:
				minimap.visible = not minimap.visible
		"spells":
			_toggle_panel("spells")
		"controls":
			set_touch_controls_shown(mobile_controls == null or not mobile_controls.visible)
		"manual":
			var url: String = game_menu.manual_url() if game_menu else ""
			if not url.is_empty():
				OS.shell_open(url)

## Mostrar/ocultar la cruceta y los botones táctiles (como toggleTouchControls del web)
func set_touch_controls_shown(shown: bool) -> void:
	if shown and mobile_controls == null:
		_setup_mobile_controls(true)
	elif mobile_controls:
		if not shown:
			mobile_controls.release_all()
		mobile_controls.visible = shown
		var controls_label = ui_layer.get_node_or_null("ControlsLabel")
		if controls_label:
			controls_label.visible = not shown
		_layout_ui()
	if game_menu:
		game_menu.set_controls_shown(shown)

func _add_menu_button() -> void:
	# Crear botón de menú en la esquina superior derecha
	var menu_button = Button.new()
	menu_button.name = "MenuButton"
	GameHUDScript.style_top_button(menu_button, "menu", "Menú")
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
	mobile_controls.spell_requested.connect(_on_mobile_spell_requested)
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
		if game_menu:
			game_menu.set_controls_shown(true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_I:
				_toggle_panel("inventory")
				return
			KEY_K:
				_toggle_panel("spells")
				return
			KEY_M:
				if minimap:
					minimap.visible = not minimap.visible
				return
			KEY_Q:
				if _last_spell != "":
					_cast_spell(_last_spell, false)
				else:
					_system_message("Elige un hechizo en el panel de hechizos (K).", "info")
				return
			KEY_ESCAPE:
				if panels and panels.is_open():
					panels.close()
					get_viewport().set_input_as_handled()
					return
	if event.is_action_pressed("attack"):
		_attack_in_front()
	elif event.is_action_pressed("interact"):
		var p = game_state.player if game_state else null
		if p:
			var t: Vector2 = Vector2(p.grid_x, p.grid_y) + p.heading_to_vector()
			if not npc_controller.interact(int(t.x), int(t.y)):
				if p.is_ghost:
					_system_message("👻 Como fantasma solo puedes hablar con NPCs. Busca un sacerdote.", "info")
				else:
					_system_message("No hay nadie con quien hablar.", "info")

var _last_hp_sfx := -1
func _on_player_hp_sfx(new_hp: int, _max_hp: int) -> void:
	if _last_hp_sfx >= 0 and new_hp < _last_hp_sfx:
		_sfx("hurt")
	_last_hp_sfx = new_hp

## Efecto de sonido (AudioManager); `delay` en segundos para encadenar sonidos
func _sfx(sfx_name: String, pitch: float = 1.0, delay: float = 0.0) -> void:
	var audio = get_node_or_null("/root/AudioManager")
	if not audio:
		return
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(audio.play_sfx.bind(sfx_name, pitch))
	else:
		audio.play_sfx(sfx_name, pitch)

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
				# Como en el web: aviso antes del primer ataque a un ciudadano (te volverías criminal)
				if Criminality.needs_warning(player, op.faction == "criminal"):
					_system_message("⚠️ ADVERTENCIA: Atacar a %s te convertirá en criminal! Ataca de nuevo para confirmar." % op.username, "warning")
					return
				player.last_attack_time = now
				socket_client.attack_player(str(sid), player.grid_x, player.grid_y)
				_sfx("attack")
				_system_message("Atacas a %s" % op.username, "combat")
				return
	elif game_state.is_online:
		_system_message("Sin conexión con el servidor.", "warning")
		return
	if npc_controller.attack_at(int(target.x), int(target.y)):
		player.last_attack_time = now
		_sfx("attack")
		_sfx("hit", 1.0, 0.08)
		return
	_system_message("No hay nadie a quien atacar.", "info")

# ==================== INVENTARIO / HECHIZOS / CRIMINALIDAD ====================

func _toggle_panel(tab: String) -> void:
	if not panels:
		return
	panels.player = game_state.player
	panels.toggle(tab)
	if panels.is_open():
		npc_controller.close_dialog()
		_layout_ui()

## ¿Mostrar el botón HECHIZO? Clase con magia y algún hechizo aprendido
func can_cast_spells() -> bool:
	var p = game_state.player if game_state else null
	return p != null and not p.spells.is_empty() and CharacterCustomization.can_cast_spells(str(p.character_class))

## Botón HECHIZO: lanza el último hechizo elegido en el panel (o el primero que conozcas)
func _on_mobile_spell_requested() -> void:
	if not can_cast_spells():
		return
	var p = game_state.player
	var key := _last_spell
	if key == "" or not ItemSystem.has_spell(p, key):
		key = str(p.spells[0].spellId)
	_cast_spell(key, false)

func _cast_spell(key: String, free: bool) -> void:
	if not free:
		_last_spell = key
		if quick_bars:
			quick_bars.selected_spell = key
	if npc_controller.cast_spell(key, free):
		_sfx("spell")
		_mark_dirty()

## Tocar un objeto en la barra de inventario: usar/equipar (toggleEquipItem del web)
func _use_item_from_bar(id: String) -> void:
	var p = game_state.player if game_state else null
	if not p:
		return
	var res: Dictionary = ItemSystem.use_item(p, id)
	_system_message(str(res.message), "info" if res.ok else "warning")
	if res.ok:
		_mark_dirty()
	if str(res.get("cast_spell", "")) != "":
		_cast_spell(str(res.cast_spell), true)
	if panels and panels.is_open():
		panels.refresh()

## Guardado (online) del inventario, equipo, hechizos, oro y criminalidad, agrupando cambios seguidos
func _mark_dirty() -> void:
	if not _save_pending:
		_next_save_ms = Time.get_ticks_msec() + 1500
	_save_pending = true

func _save_character() -> void:
	_save_pending = false
	var socket_client = get_node_or_null("/root/SocketClient")
	if not game_state.is_online or not socket_client or not game_state.player:
		return
	var data := ItemSystem.save_data(game_state.player)
	data["criminalStatus"] = game_state.player.criminal_points
	socket_client.emit_message("update_stats", data)

## Resultado de nuestros ataques PvP (el servidor decide los puntos criminales)
func _on_player_attack_result(data: Dictionary) -> void:
	if not data.get("success", false):
		if data.has("reason"):
			_system_message(str(data.reason), "warning")
		return
	_system_message("Golpeas a %s por %d de daño." % [str(data.get("targetUsername", "?")), int(data.get("damage", 0))], "combat")
	if data.get("targetDied", false):
		_system_message("¡Has matado a %s!" % str(data.get("targetUsername", "?")), "combat")
	var gained := int(data.get("criminalityGained", 0))
	if gained > 0 and game_state.player:
		for msg in Criminality.change(game_state.player, gained):
			_system_message(msg, "warning")

func _on_player_attacked(data: Dictionary) -> void:
	var who := str(data.get("attackerUsername", data.get("attackerName", "Alguien")))
	_system_message("%s te ha golpeado por %d de daño." % [who, int(data.get("damage", 0))], "combat")
	if game_state.player and data.has("newHp"):
		game_state.player.hp = int(data.newHp)

## ⛵ Construir la barca: serrucho + Carpintería 10 + madera, junto al agua (online la valida el servidor)
func _build_boat() -> void:
	var p = game_state.player if game_state else null
	if not p:
		return
	var chk := Boat.check_build(p, Boat.near_water(game_state, p.grid_x, p.grid_y))
	if not chk.ok:
		_system_message(chk.message, "warning")
		return
	var socket_client = get_node_or_null("/root/SocketClient")
	if game_state.is_online and socket_client:
		socket_client.emit_message("build_boat", {"inventory": p.inventory.duplicate(true), "carpentry": Boat.carpentry_level(p)})
		_system_message("🔨 Construyendo la barca...", "info")
		return
	Boat.build_local(p)
	_on_boat_built({"hasBoat": true, "alreadyHad": true})
	_mark_dirty()

func _on_boat_built(data) -> void:
	var p = game_state.player if game_state else null
	if not p:
		return
	if not p.has_boat and data is Dictionary and not data.get("alreadyHad", false):
		ItemSystem.remove_item(p, "WOOD", Boat.BOAT_WOOD_COST)
	p.has_boat = true
	if ItemSystem.count(p, "BOAT") == 0:
		ItemSystem.add_item(p, "BOAT", 1)
	_system_message("⛵ ¡Has construido una barca! Está en tu inventario: equípala al borde del agua para montarte y desequípala junto a la orilla para bajarte.", "info")
	if panels:
		panels.refresh()

func _exit_tree() -> void:
	var socket_client = get_node_or_null("/root/SocketClient")
	if socket_client:
		socket_client.off_target(self)
