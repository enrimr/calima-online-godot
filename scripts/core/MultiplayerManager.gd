extends Node2D
class_name MultiplayerManager

## Gestiona el modo online: conexión Socket.IO, join_game, sincronización de
## jugadores, NPCs, movimiento, combate y stats con el servidor.
## Portado desde calima-online-client/js/core/MultiplayerManager.js y js/api/SocketClient.js

## Mensaje para mostrar en el chat (type: info | combat | error | system)
signal system_message(text: String, type: String)

const SERVER_EVENTS := [
	"connect", "disconnect", "connect_error", "error", "force_disconnect",
	"game_joined", "player_joined", "player_moved", "player_left", "map_changed",
	"movement_rejected", "player_state_changed", "resurrect_result", "stats_updated",
	"npc_spawned", "npc_moved", "npc_hp_changed", "npc_died", "npc_respawned",
	"npc_reward", "level_up", "stats_update", "npc_attacked_player", "attack_npc_result",
	"player_attacked", "player_attack_result", "chat_message",
]

var socket_client: Node
var game_state: Node
var character_id: String = ""
var joined: bool = false
var last_attack_time: float = 0.0

func _ready() -> void:
	socket_client = get_node_or_null("/root/SocketClient")
	game_state = get_node_or_null("/root/GameState")
	if not socket_client or not game_state:
		push_warning("MultiplayerManager: faltan autoloads SocketClient/GameState")
		return
	for event in SERVER_EVENTS:
		socket_client.on(event, Callable(self, "_on_" + event))
	if game_state.player:
		game_state.player.moved.connect(_on_local_player_moved)

func _exit_tree() -> void:
	if socket_client:
		socket_client.off_target(self)

## Conecta con el token JWT y entra al juego con el personaje indicado
func start(token: String, p_character_id: String) -> void:
	character_id = p_character_id
	if token == "" or character_id == "":
		system_message.emit("No hay sesión o personaje válido para jugar online", "error")
		return
	if socket_client.is_connected_to_server():
		socket_client.join_game(character_id)
	else:
		socket_client.connect_to_server(token)
	system_message.emit("Conectando al servidor...", "info")

func leave() -> void:
	joined = false
	if socket_client:
		socket_client.disconnect_from_server()
	_clear_entities()

# ---------------------------------------------------------------------------
# Entrada local
# ---------------------------------------------------------------------------

func _on_local_player_moved(x: int, y: int) -> void:
	if joined:
		socket_client.send_player_move(x, y)

func _unhandled_input(event: InputEvent) -> void:
	if not joined or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_CTRL:
		_try_attack()
	elif event.keycode == KEY_R and game_state.player and game_state.player.is_ghost:
		socket_client.resurrect()

func _try_attack() -> void:
	var player = game_state.player
	if not player or not player.is_alive or player.is_ghost:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_attack_time < GameConfig.Combat.ATTACK_COOLDOWN:
		return
	last_attack_time = now
	var dir: Vector2 = player.heading_to_vector()
	var tx = player.grid_x + int(dir.x)
	var ty = player.grid_y + int(dir.y)
	var pos = {"x": player.grid_x, "y": player.grid_y}
	var npc = _entity_at(game_state.synced_npcs, tx, ty)
	if npc:
		socket_client.attack_npc(npc.entity_id, pos)
		return
	var other = _entity_at(game_state.online_players, tx, ty)
	if other:
		socket_client.attack_player(other.entity_id, pos)

func _entity_at(dict: Dictionary, x: int, y: int) -> OnlineEntity:
	for e in dict.values():
		if e.grid_x == x and e.grid_y == y and e.is_alive:
			return e
	return null

# ---------------------------------------------------------------------------
# Conexión
# ---------------------------------------------------------------------------

func _on_connect(_data: Dictionary) -> void:
	socket_client.join_game(character_id)

func _on_disconnect(_data: Dictionary) -> void:
	joined = false
	system_message.emit("Desconectado del servidor", "error")

func _on_connect_error(data: Dictionary) -> void:
	system_message.emit("Error de conexión: %s" % data.get("message", ""), "error")

func _on_error(data: Dictionary) -> void:
	system_message.emit("Servidor: %s" % data.get("message", "error"), "error")

func _on_force_disconnect(data: Dictionary) -> void:
	system_message.emit("Desconectado: %s" % data.get("reason", data.get("message", "")), "error")
	leave()

# ---------------------------------------------------------------------------
# Jugadores
# ---------------------------------------------------------------------------

func _on_game_joined(data: Dictionary) -> void:
	joined = true
	var start: Dictionary = data.get("startPosition", {})
	var character: Dictionary = data.get("characterData", {})
	if start.has("map"):
		game_state.current_map = str(start.map)
	_apply_stats(character.get("stats", {}))
	var player = game_state.player
	if player:
		player.character_name = str(character.get("name", player.character_name))
		_snap_player(int(start.get("x", player.grid_x)), int(start.get("y", player.grid_y)))
	_populate(data.get("onlinePlayers", []), data.get("npcs", []))
	system_message.emit("Conectado a %s (%d jugadores, %d NPCs)" % [
		game_state.current_map, game_state.online_players.size(), game_state.synced_npcs.size()
	], "info")

func _on_map_changed(data: Dictionary) -> void:
	game_state.current_map = str(data.get("newMap", game_state.current_map))
	_populate(data.get("playersInMap", []), data.get("npcs", []))

func _on_player_joined(data: Dictionary) -> void:
	_add_player(data)
	system_message.emit("%s entró al mapa" % data.get("username", "?"), "info")

func _on_player_moved(data: Dictionary) -> void:
	var p = game_state.online_players.get(str(data.get("socketId", "")))
	var pos: Dictionary = data.get("position", {})
	if p and pos.has("x"):
		p.set_grid_position(int(pos.x), int(pos.y))

func _on_player_left(data: Dictionary) -> void:
	var id = str(data.get("socketId", ""))
	var p = game_state.online_players.get(id)
	if p:
		p.queue_free()
		game_state.online_players.erase(id)

func _on_movement_rejected(data: Dictionary) -> void:
	var pos: Dictionary = data.get("correctPosition", {})
	if pos.has("x"):
		_snap_player(int(pos.x), int(pos.y))

func _on_player_state_changed(data: Dictionary) -> void:
	var id = str(data.get("socketId", ""))
	if socket_client.is_my_socket_id(id):
		var player = game_state.player
		if not player:
			return
		player.hp = int(data.get("hp", player.hp))
		player.is_alive = bool(data.get("isAlive", player.is_alive))
		player.is_ghost = bool(data.get("isGhost", player.is_ghost))
		player.modulate.a = 0.45 if player.is_ghost else 1.0
		player.hp_changed.emit(player.hp, player.max_hp)
		return
	var p = game_state.online_players.get(id)
	if p:
		p.set_hp(int(data.get("hp", p.hp)))
		p.set_alive(bool(data.get("isAlive", p.is_alive)), bool(data.get("isGhost", p.is_ghost)))
	if data.get("reason", "") == "death":
		system_message.emit("%s murió a manos de %s" % [data.get("username", "?"), data.get("killedBy", "?")], "combat")

func _on_resurrect_result(data: Dictionary) -> void:
	if data.get("success", false):
		system_message.emit("Has resucitado", "info")
	else:
		system_message.emit(str(data.get("message", data.get("reason", "No puedes resucitar"))), "error")

func _on_chat_message(data: Dictionary) -> void:
	var p = game_state.online_players.get(str(data.get("socketId", "")))
	if p:
		p.show_chat_bubble(str(data.get("message", "")))

# ---------------------------------------------------------------------------
# NPCs
# ---------------------------------------------------------------------------

func _on_npc_spawned(data: Dictionary) -> void:
	_add_npc(data)

func _on_npc_respawned(data: Dictionary) -> void:
	_add_npc(data)

func _on_npc_moved(data: Dictionary) -> void:
	var npc = game_state.synced_npcs.get(str(data.get("instanceId", "")))
	var pos: Dictionary = data.get("position", {})
	if npc and pos.has("x"):
		npc.set_grid_position(int(pos.x), int(pos.y))

func _on_npc_hp_changed(data: Dictionary) -> void:
	var npc = game_state.synced_npcs.get(str(data.get("instanceId", "")))
	if npc:
		npc.set_hp(int(data.get("hp", npc.hp)), int(data.get("maxHp", npc.max_hp)))
		npc.flash_damage(int(data.get("damage", 0)))

func _on_npc_died(data: Dictionary) -> void:
	var npc = game_state.synced_npcs.get(str(data.get("instanceId", "")))
	if npc:
		npc.set_hp(0)
		npc.set_alive(false)
	system_message.emit("%s ha muerto" % data.get("npcName", "NPC"), "combat")

func _on_npc_reward(data: Dictionary) -> void:
	system_message.emit("Recompensa por %s: +%d exp, +%d oro" % [
		data.get("npcName", "NPC"), int(data.get("experience", 0)), int(data.get("gold", 0))
	], "info")

func _on_attack_npc_result(data: Dictionary) -> void:
	if not data.get("success", false):
		system_message.emit(str(data.get("reason", "Ataque fallido")), "combat")
	elif data.has("damage"):
		system_message.emit("Golpeas por %d de daño" % int(data.damage), "combat")

func _on_npc_attacked_player(data: Dictionary) -> void:
	var dmg = int(data.get("damage", 0))
	if game_state.player:
		game_state.player.take_damage(dmg, str(data.get("npcName", "")))
	system_message.emit("%s te golpea por %d" % [data.get("npcName", "NPC"), dmg], "combat")

# ---------------------------------------------------------------------------
# Combate PvP y stats
# ---------------------------------------------------------------------------

func _on_player_attacked(data: Dictionary) -> void:
	var player = game_state.player
	if player and data.has("newHp"):
		player.hp = int(data.newHp)
		player.hp_changed.emit(player.hp, player.max_hp)
		if data.get("died", false):
			player.is_alive = false
			player.is_ghost = true
			player.modulate.a = 0.45
			system_message.emit("Has muerto. Pulsa R para resucitar", "error")
	system_message.emit("%s te golpea por %d" % [data.get("attackerUsername", "?"), int(data.get("damage", 0))], "combat")

func _on_player_attack_result(data: Dictionary) -> void:
	if not data.get("success", false):
		system_message.emit(str(data.get("reason", data.get("message", "Ataque fallido"))), "combat")
	elif data.has("damage"):
		system_message.emit("Golpeas por %d de daño" % int(data.damage), "combat")

func _on_stats_update(data: Dictionary) -> void:
	_apply_stats(data)

func _on_stats_updated(data: Dictionary) -> void:
	_apply_stats(data.get("stats", data))

func _on_level_up(data: Dictionary) -> void:
	_apply_stats({
		"level": data.get("newLevel"), "experience": data.get("currentExp"),
		"maxHp": data.get("newMaxHp"), "maxMana": data.get("newMaxMana"), "hp": data.get("currentHp"),
	})
	system_message.emit("¡Subes a nivel %d!" % int(data.get("newLevel", 0)), "info")

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _apply_stats(stats: Dictionary) -> void:
	var player = game_state.player
	if not player or stats.is_empty():
		return
	var mapping = {"hp": "hp", "maxHp": "max_hp", "mana": "mana", "maxMana": "max_mana",
		"level": "level", "experience": "experience", "gold": "gold"}
	for key in mapping:
		if stats.get(key) != null:
			player.set(mapping[key], int(stats[key]))
	player.hp_changed.emit(player.hp, player.max_hp)

func _snap_player(x: int, y: int) -> void:
	var player = game_state.player
	if not player:
		return
	player.grid_x = x
	player.grid_y = y
	player.position = Vector2(x * GameConfig.TILE_SIZE, y * GameConfig.TILE_SIZE)

func _populate(players: Array, npcs: Array) -> void:
	_clear_entities()
	for p in players:
		if p is Dictionary:
			_add_player(p)
	for n in npcs:
		if n is Dictionary:
			_add_npc(n)

func _add_player(data: Dictionary) -> void:
	var id = str(data.get("socketId", ""))
	if id == "" or socket_client.is_my_socket_id(id):
		return
	_on_player_left({"socketId": id})
	var e = OnlineEntity.new()
	e.name = "OnlinePlayer_%s" % id
	e.setup(OnlineEntity.Kind.PLAYER, id, data)
	add_child(e)
	game_state.online_players[id] = e

func _add_npc(data: Dictionary) -> void:
	var id = str(data.get("instanceId", ""))
	if id == "":
		return
	var old = game_state.synced_npcs.get(id)
	if old:
		old.queue_free()
	var e = OnlineEntity.new()
	e.name = "NPC_%s" % id
	e.setup(OnlineEntity.Kind.NPC, id, data)
	add_child(e)
	game_state.synced_npcs[id] = e

func _clear_entities() -> void:
	for e in game_state.online_players.values():
		if is_instance_valid(e):
			e.queue_free()
	for e in game_state.synced_npcs.values():
		if is_instance_valid(e):
			e.queue_free()
	game_state.online_players.clear()
	game_state.synced_npcs.clear()
