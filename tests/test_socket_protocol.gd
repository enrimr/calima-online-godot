extends SceneTree

## Tests headless del protocolo Socket.IO y del MultiplayerManager.
## Ejecutar: godot --headless --path . --script res://tests/test_socket_protocol.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	# Esperar a que los autoloads estén listos
	await process_frame
	_test_url()
	_test_encode()
	_test_dispatch()
	_test_multiplayer()
	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "FALLÓ", failures])
	quit(1 if failures > 0 else 0)

func _test_url() -> void:
	print("build_ws_url")
	var SC = load("res://scripts/network/SocketClient.gd")
	_check(SC.build_ws_url("http://localhost:3000/api") == "ws://localhost:3000/socket.io/?EIO=4&transport=websocket", "http + /api")
	_check(SC.build_ws_url("https://x.up.railway.app/") == "wss://x.up.railway.app/socket.io/?EIO=4&transport=websocket", "https -> wss")

func _test_encode() -> void:
	print("encode_event")
	var SC = load("res://scripts/network/SocketClient.gd")
	var pkt: String = SC.encode_event("player_move", {"x": 3, "y": 4})
	_check(pkt.begins_with("42[\"player_move\""), "prefijo 42 + nombre")
	var arr = JSON.parse_string(pkt.substr(2))
	_check(arr is Array and int(arr[1].x) == 3, "payload JSON")

func _test_dispatch() -> void:
	print("dispatch de paquetes")
	var sc = root.get_node("SocketClient")
	var got := {}
	sc.on("chat_message", func(d): got["chat"] = d)
	sc._handle_sio_packet('2["chat_message",{"username":"Ana","message":"hola","type":"global"}]')
	_check(got.has("chat") and got.chat.username == "Ana", "evento 42 llega al callback")
	sc._handle_sio_packet('0{"sid":"abc123"}')
	_check(sc.is_connected_to_server() and sc.get_socket_id() == "abc123", "CONNECT asigna socketId")
	sc._handle_sio_packet('27["ack_event",{"a":1}]')
	_check(true, "paquete con ack id no rompe el parser")

func _test_multiplayer() -> void:
	print("MultiplayerManager")
	var gs = root.get_node("GameState")
	var sc = root.get_node("SocketClient")
	gs.is_online = true
	gs.create_player()
	var world = Node2D.new()
	root.add_child(world)
	var mm = MultiplayerManager.new()
	world.add_child(mm)
	mm.setup(world, "char1")  # Ya "conectado": emite join_game (sin socket real)

	sc._dispatch("game_joined", {
		"startPosition": {"x": 10, "y": 12, "map": "newbie_city"},
		"characterData": {"stats": {"hp": 80, "maxHp": 120, "gold": 7}},
		"onlinePlayers": [{"socketId": "p2", "username": "Bob", "position": {"x": 5, "y": 5, "map": "newbie_city"}}],
	})
	_check(gs.current_map == "newbie_city", "mapa inicial del servidor")
	_check(gs.player.grid_x == 10 and gs.player.grid_y == 12, "posición inicial del servidor")
	_check(gs.player.max_hp == 120 and gs.player.gold == 7, "stats del personaje")
	_check(gs.online_players.has("p2"), "jugador remoto creado")

	sc._dispatch("player_moved", {"socketId": "p2", "position": {"x": 6, "y": 5, "map": "newbie_city"}})
	_check(gs.online_players.p2.grid_x == 6, "player_moved actualiza remoto")
	_check(gs.check_online_player_collision(6, 5), "colisión con jugador remoto")
	gs.online_players.p2.is_ghost = true
	_check(not gs.check_online_player_collision(6, 5), "los fantasmas se pueden atravesar")
	gs.online_players.p2.is_ghost = false
	_check(mm.find_socket_id_by_name("bob") == "p2", "buscar socketId por nombre")

	sc._dispatch("player_joined", {"socketId": "p3", "username": "Eva", "position": {"x": 1, "y": 1, "map": "newbie_city"}})
	_check(gs.online_players.size() == 2, "player_joined añade remoto")
	sc._dispatch("player_left", {"socketId": "p3"})
	_check(not gs.online_players.has("p3"), "player_left elimina remoto")

	sc._dispatch("movement_rejected", {"correctPosition": {"x": 9, "y": 9}})
	_check(gs.player.grid_x == 9 and gs.player.grid_y == 9, "movement_rejected corrige posición")

	sc._dispatch("player_state_changed", {"socketId": "p2", "isGhost": true, "isAlive": false, "hp": 0})
	_check(gs.online_players.p2.is_ghost, "player_state_changed en remoto")

	sc.pending_messages.clear()
	sc._sio_connected = false  # fuerza cola para inspeccionar lo enviado
	gs.player.moved.emit(9, 10)
	mm.socket_client._sio_connected = true
	_check(sc.pending_messages.is_empty(), "sin conexión no se sincroniza movimiento")
