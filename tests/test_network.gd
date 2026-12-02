extends SceneTree

## Tests headless del protocolo Socket.IO y del modo online.
## Ejecutar: godot --headless --path . -s res://tests/test_network.gd

var failures := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ ", msg)
	else:
		failures += 1
		printerr("  ✗ ", msg)

func _initialize() -> void:
	# Compilar todos los scripts del juego (detecta errores de parseo)
	for path in [
		"res://scripts/network/SocketClient.gd", "res://scripts/network/ApiClient.gd",
		"res://scripts/core/MultiplayerManager.gd", "res://scripts/core/Game.gd",
		"res://scripts/core/GameState.gd", "res://scripts/entities/OnlineEntity.gd",
		"res://scripts/entities/Player.gd", "res://scripts/ui/ChatBox.gd",
		"res://scripts/ui/LoginScreen.gd",
	]:
		var script = load(path)
		_check(script != null and script.can_instantiate(), "compila " + path)

	var SC = load("res://scripts/network/SocketClient.gd")
	_check(SC.build_socket_url("http://localhost:3000") == "ws://localhost:3000/socket.io/?EIO=4&transport=websocket", "URL ws")
	_check(SC.build_socket_url("https://x.up.railway.app/") == "wss://x.up.railway.app/socket.io/?EIO=4&transport=websocket", "URL wss")
	_check(SC.encode_event("player_move", {"x": 1, "y": 2}) == '42["player_move",{"x":1,"y":2}]', "codifica evento")
	var ev = SC.parse_event('["npc_moved",{"instanceId":"a","position":{"x":3,"y":4}}]')
	_check(ev.event == "npc_moved" and ev.data.position.x == 3, "decodifica evento")
	_check(SC.parse_event('12["error",{"message":"x"}]').event == "error", "decodifica evento con ack id")

	_run_online_scenario(SC)

func _run_online_scenario(SC) -> void:
	# Simular paquetes del servidor contra el cliente + MultiplayerManager
	var client = SC.new()
	root.add_child(client)
	var gs = root.get_node_or_null("GameState")
	if gs == null:
		gs = load("res://scripts/core/GameState.gd").new()
		gs.name = "GameState"
		root.add_child(gs)
	gs.is_online = true
	gs.create_player()
	var mm = load("res://scripts/core/MultiplayerManager.gd").new()
	root.add_child(mm)
	await process_frame  # _ready de los nodos añadidos
	mm.socket_client = client  # usar este cliente en vez del autoload
	mm.game_state = gs
	for event in mm.SERVER_EVENTS:
		client.on(event, Callable(mm, "_on_" + event))

	client.socket = null  # sin red real: los envíos quedan en cola
	client._handle_socketio_packet('0{"sid":"me"}')
	_check(client.is_connected and client.socket_id == "me", "CONNECT asigna socketId")
	client.is_connected = false
	client._handle_socketio_packet('2' + JSON.stringify(["game_joined", {
		"characterData": {"name": "Hero", "stats": {"hp": 80, "maxHp": 100, "level": 3, "gold": 7}},
		"startPosition": {"x": 50, "y": 60, "map": "newbie_city"},
		"onlinePlayers": [{"socketId": "p2", "username": "Otro", "position": {"x": 51, "y": 60}}],
		"npcs": [{"instanceId": "n1", "name": "Rata", "position": {"x": 52, "y": 60}, "stats": {"hp": 10, "maxHp": 10}}],
	}]))
	_check(mm.joined and gs.current_map == "newbie_city", "game_joined fija mapa")
	_check(gs.player.grid_x == 50 and gs.player.hp == 80 and gs.player.level == 3, "game_joined aplica posición y stats")
	_check(gs.online_players.has("p2") and gs.synced_npcs.has("n1"), "game_joined crea jugadores y NPCs")
	_check(gs.check_online_player_collision(51, 60) and gs.check_npc_collision(52, 60), "colisiones online")
	_check(gs.is_walkable(80, 80), "online: fuera del mapa local se delega al servidor")

	client._handle_socketio_packet('2["npc_moved",{"instanceId":"n1","position":{"x":53,"y":61}}]')
	_check(gs.synced_npcs.n1.grid_x == 53, "npc_moved")
	client._handle_socketio_packet('2["npc_hp_changed",{"instanceId":"n1","hp":4,"maxHp":10,"damage":6}]')
	_check(gs.synced_npcs.n1.hp == 4, "npc_hp_changed")
	client._handle_socketio_packet('2["npc_died",{"instanceId":"n1","npcName":"Rata"}]')
	_check(not gs.synced_npcs.n1.is_alive and not gs.check_npc_collision(53, 61), "npc_died")
	client._handle_socketio_packet('2["player_moved",{"socketId":"p2","position":{"x":55,"y":62}}]')
	_check(gs.online_players.p2.grid_x == 55, "player_moved")
	client._handle_socketio_packet('2["movement_rejected",{"correctPosition":{"x":49,"y":60}}]')
	_check(gs.player.grid_x == 49, "movement_rejected corrige posición")
	client._handle_socketio_packet('2["stats_update",{"gold":99,"experience":10,"level":4}]')
	_check(gs.player.gold == 99 and gs.player.level == 4, "stats_update")
	client._handle_socketio_packet('2["player_left",{"socketId":"p2"}]')
	_check(not gs.online_players.has("p2"), "player_left")

	# Los envíos sin conexión quedan en cola con el payload del cliente web
	client.send_player_move(10, 11)
	client.attack_npc("n1", {"x": 1, "y": 2})
	_check(client.pending_messages[-2] == {"event": "player_move", "data": {"x": 10, "y": 11}}, "payload player_move")
	_check(client.pending_messages[-1].data.instanceId == "n1" and client.pending_messages[-1].data.weaponType == "melee", "payload attack_npc")

	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "FALLÓ", failures])
	quit(1 if failures > 0 else 0)
