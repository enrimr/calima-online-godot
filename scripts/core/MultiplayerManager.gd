extends Node
class_name MultiplayerManager

## Gestiona la sesión online: join_game, jugadores remotos, sincronización de
## movimiento y eventos de estado. Portado desde
## calima-online-client/js/core/MultiplayerManager.js
## Contrato de eventos: ver calima-online-server/src/server.js

signal game_joined(data: Dictionary)
signal system_message(text: String, type: String)

const OnlinePlayerScript = preload("res://scripts/entities/OnlinePlayer.gd")

var game_state: Node
var socket_client: Node
var world: Node  # Nodo donde se instancian los jugadores remotos
var character_id: String = ""
## Puertas online (las controla el servidor): mapa -> { Vector2i: abierta }
var door_states: Dictionary = {}

func setup(p_world: Node, p_character_id: String) -> void:
	world = p_world
	character_id = p_character_id
	game_state = get_node_or_null("/root/GameState")
	socket_client = get_node_or_null("/root/SocketClient")
	if not socket_client or not game_state:
		push_warning("MultiplayerManager: faltan autoloads")
		return

	var handlers = {
		"game_joined": _on_game_joined,
		"player_joined": _on_player_joined,
		"player_moved": _on_player_moved,
		"player_left": _on_player_left,
		"map_changed": _on_map_changed,
		"movement_rejected": _on_movement_rejected,
		"player_state_changed": _on_player_state_changed,
		"stats_update": _on_stats_update,
		"level_up": _on_level_up,
		"force_disconnect": _on_force_disconnect,
		"chat_message": _on_chat_message,
		"faction_changed": _on_faction_changed,
		"player_faction_changed": _on_player_faction_changed,
		"doors_state": _on_doors_state,
		"door_state": _on_door_state,
	}
	for event_name in handlers:
		socket_client.on(event_name, handlers[event_name])

	socket_client.connected.connect(_on_connected)
	socket_client.disconnected.connect(_on_disconnected)
	socket_client.error.connect(_on_error)

	if game_state.player:
		game_state.player.moved.connect(_on_local_player_moved)
		game_state.player.door_opened.connect(_on_local_door_opened)

	if socket_client.is_connected_to_server():
		_join()
	else:
		var api = get_node_or_null("/root/ApiClient")
		var base_url: String = api.get_base_url() if api else "http://localhost:3000/api"
		var token: String = api.get_token() if api else ""
		socket_client.connect_to_server(base_url, token)

func _exit_tree() -> void:
	if socket_client:
		socket_client.off_target(self)
		for sig in [socket_client.connected, socket_client.disconnected, socket_client.error]:
			for c in sig.get_connections():
				if c.callable.get_object() == self:
					sig.disconnect(c.callable)

func _join() -> void:
	if character_id.is_empty():
		system_message.emit("No hay personaje seleccionado para el modo online.", "error")
		return
	socket_client.join_game(character_id)

# ==================== CONEXIÓN ====================

func _on_connected() -> void:
	system_message.emit("Conectado al servidor.", "info")
	_join()

func _on_disconnected() -> void:
	system_message.emit("Desconectado del servidor.", "warning")
	_clear_online_players()

func _on_error(message: String) -> void:
	system_message.emit("Error: %s" % message, "error")

# ==================== JUGADOR LOCAL ====================

func _on_game_joined(data: Dictionary) -> void:
	var start: Dictionary = data.get("startPosition", {})
	if start.has("map"):
		game_state.current_map = str(start.map)
	if game_state.player and start.has("x") and start.has("y"):
		game_state.player.set_grid_position(int(start.x), int(start.y))

	var char_data = data.get("characterData", {})
	if char_data is Dictionary:
		game_state.player_faction = str(char_data.get("faction", "ciudadano"))
	if char_data is Dictionary and game_state.player:
		_apply_stats(char_data.get("stats", {}))

	_clear_online_players()
	for p in data.get("onlinePlayers", []):
		if p is Dictionary:
			_spawn_online_player(p)

	system_message.emit("Has entrado en %s (%d jugadores online en el mapa)." % [
		game_state.current_map, game_state.online_players.size()], "info")
	game_joined.emit(data)

func _on_local_player_moved(x: int, y: int) -> void:
	if socket_client and socket_client.is_connected_to_server():
		socket_client.sync_player_position(x, y, game_state.current_map)

# ==================== PUERTAS ====================

## Empujar una puerta cerrada la abre: se pide al servidor (antes del player_move del paso)
func _on_local_door_opened(x: int, y: int) -> void:
	if socket_client and socket_client.is_connected_to_server():
		socket_client.emit_message("toggle_door", {"x": x, "y": y, "open": true})

func _on_doors_state(data: Dictionary) -> void:
	var map_id := str(data.get("map", ""))
	var doors := {}
	for d in data.get("doors", []):
		if d is Dictionary:
			doors[Vector2i(int(d.get("x", -1)), int(d.get("y", -1)))] = bool(d.get("open", false))
	door_states[map_id] = doors
	apply_doors()

func _on_door_state(data: Dictionary) -> void:
	var map_id := str(data.get("map", ""))
	if not door_states.has(map_id):
		door_states[map_id] = {}
	door_states[map_id][Vector2i(int(data.get("x", -1)), int(data.get("y", -1)))] = bool(data.get("open", false))
	apply_doors()

## Aplica el estado del servidor a la capa de puertas del mapa actual (también tras recargarlo)
func apply_doors() -> void:
	if not game_state or game_state.map_layers.is_empty():
		return
	var changed := false
	for pos in door_states.get(game_state.current_map, {}):
		if WorldMaps.set_door_open(game_state.map_layers, pos.x, pos.y, door_states[game_state.current_map][pos]):
			changed = true
	if changed and world and "map_renderer" in world and world.map_renderer:
		world.map_renderer.queue_redraw()

func _on_movement_rejected(data: Dictionary) -> void:
	var pos: Dictionary = data.get("correctPosition", {})
	if not (game_state.player and pos.has("x") and pos.has("y")):
		return
	# Cambio de mapa rechazado por el servidor: volver al mapa en el que nos tiene
	# (un rechazo antiguo de un paso en el mapa anterior se ignora)
	if pos.has("map") and str(pos.map) != game_state.current_map:
		if data.get("mapChangeRejected", false) and world and world.has_method("change_map"):
			world.change_map(str(pos.map), int(pos.x), int(pos.y))
		return
	game_state.player.set_grid_position(int(pos.x), int(pos.y))

func _on_stats_update(data: Dictionary) -> void:
	_apply_stats(data.get("stats", data))

func _on_level_up(data: Dictionary) -> void:
	if game_state.player and data.has("newLevel"):
		game_state.player.level = int(data.newLevel)
	if game_state.player and data.has("newMaxHp"):
		game_state.player.max_hp = int(data.newMaxHp)
	if game_state.player and data.has("newMaxMana"):
		game_state.player.max_mana = int(data.newMaxMana)
	system_message.emit("¡Has subido al nivel %s!" % str(data.get("newLevel", "?")), "info")

func _apply_stats(stats: Variant) -> void:
	if not (stats is Dictionary) or not game_state.player:
		return
	var player = game_state.player
	var mapping = {"hp": "hp", "maxHp": "max_hp", "mana": "mana", "maxMana": "max_mana",
		"level": "level", "experience": "experience", "gold": "gold"}
	for key in mapping:
		if stats.has(key) and stats[key] != null:
			player.set(mapping[key], int(stats[key]))

func _on_force_disconnect(data: Dictionary) -> void:
	system_message.emit(str(data.get("message", "Desconectado por el servidor.")), "error")
	socket_client.disconnect_from_server()

# ==================== JUGADORES REMOTOS ====================

func _spawn_online_player(data: Dictionary) -> void:
	var sid = str(data.get("socketId", ""))
	if sid.is_empty() or socket_client.is_my_socket_id(sid):
		return
	var existing = game_state.online_players.get(sid)
	if is_instance_valid(existing):
		existing.setup(data)
		return
	var op = OnlinePlayerScript.new()
	op.name = "OnlinePlayer_%s" % sid.validate_node_name()
	op.setup(data)
	world.add_child(op)
	game_state.online_players[sid] = op

func _on_player_joined(data: Dictionary) -> void:
	var pos = data.get("position", {})
	if pos is Dictionary and pos.has("map") and str(pos.map) != game_state.current_map:
		return
	_spawn_online_player(data)
	system_message.emit("%s ha entrado al mapa." % str(data.get("username", "Un jugador")), "info")

func _on_player_moved(data: Dictionary) -> void:
	var op = game_state.online_players.get(str(data.get("socketId", "")))
	var pos = data.get("position", {})
	if not is_instance_valid(op) or not (pos is Dictionary):
		return
	if pos.has("map") and str(pos.map) != game_state.current_map:
		_remove_online_player(op.socket_id)
		return
	op.set_grid_position(int(pos.get("x", op.grid_x)), int(pos.get("y", op.grid_y)))

func _on_player_left(data: Dictionary) -> void:
	_remove_online_player(str(data.get("socketId", "")))

func _on_map_changed(data: Dictionary) -> void:
	if data.has("newMap"):
		game_state.current_map = str(data.newMap)
	_clear_online_players()
	for p in data.get("playersInMap", []):
		if p is Dictionary:
			_spawn_online_player(p)

func _on_player_state_changed(data: Dictionary) -> void:
	var sid = str(data.get("socketId", ""))
	if socket_client.is_my_socket_id(sid):
		if game_state.player:
			if data.has("hp"):
				game_state.player.hp = int(data.hp)
			if data.has("isGhost"):
				game_state.player.is_ghost = bool(data.isGhost)
			if data.has("isAlive"):
				game_state.player.is_alive = bool(data.isAlive)
		return
	var op = game_state.online_players.get(sid)
	if is_instance_valid(op):
		op.update_state(data)

func _on_chat_message(data: Dictionary) -> void:
	# Burbuja sobre el jugador remoto que habla (el chat lo pinta ChatBox)
	var op = game_state.online_players.get(str(data.get("socketId", "")))
	if is_instance_valid(op) and data.get("type", "global") != "private":
		op.show_chat_bubble(str(data.get("message", "")))

func _remove_online_player(sid: String) -> void:
	var op = game_state.online_players.get(sid)
	if is_instance_valid(op):
		op.queue_free()
	game_state.online_players.erase(sid)

func _clear_online_players() -> void:
	for op in game_state.online_players.values():
		if is_instance_valid(op):
			op.queue_free()
	game_state.online_players.clear()

## Busca el socketId de un jugador online por nombre (para susurros)
func find_socket_id_by_name(username: String) -> String:
	for sid in game_state.online_players:
		var op = game_state.online_players[sid]
		if is_instance_valid(op) and op.username.to_lower() == username.to_lower():
			return sid
	return ""

## Pide al servidor cambiar de facción (respuesta: faction_changed)
func request_faction(faction_id: String) -> void:
	if socket_client and socket_client.is_connected_to_server():
		socket_client.emit_message("set_faction", {"faction": faction_id})

func _on_faction_changed(data: Dictionary) -> void:
	game_state.player_faction = str(data.get("faction", game_state.player_faction))
	# El servidor comprueba los requisitos y cobra la cuota: su oro manda
	if game_state.player and data.has("gold") and data.gold != null:
		game_state.player.gold = int(data.gold)
	if bool(data.get("success", false)):
		var info: Dictionary = GameConfig.FACTIONS.get(game_state.player_faction, {})
		system_message.emit("%s Ahora perteneces a: %s" % [str(data.get("message", "")), str(info.get("name", game_state.player_faction))], "info")
	else:
		system_message.emit(str(data.get("message", "No se pudo cambiar de facción")), "warning")

func _on_player_faction_changed(data: Dictionary) -> void:
	var op = game_state.online_players.get(str(data.get("socketId", "")))
	if is_instance_valid(op):
		op.update_state({"faction": str(data.get("faction", "neutral"))})
