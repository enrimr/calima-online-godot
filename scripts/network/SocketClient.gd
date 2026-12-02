extends Node

## Cliente Socket.IO v4 (Engine.IO v4 sobre WebSocket) para el servidor de Calima Online.
## Portado desde calima-online-client/js/api/SocketClient.js
## Habla el mismo protocolo que el navegador (socket.io-client), por lo que usa los
## mismos handlers del servidor (join_game, player_move, chat_message, attack_npc...).
## NOTA: Este script está configurado como autoload con el nombre "SocketClient"

signal connected()
signal disconnected()
signal error(message: String)
signal message_received(event: String, data: Dictionary)

# Señal de chat (evento 'chat_message' del servidor)
signal chat_message_received(data: Dictionary)

# Tipos de paquete Engine.IO
const EIO_OPEN := "0"
const EIO_CLOSE := "1"
const EIO_PING := "2"
const EIO_PONG := "3"
const EIO_MESSAGE := "4"
# Tipos de paquete Socket.IO (van tras el "4" de Engine.IO)
const SIO_CONNECT := "0"
const SIO_DISCONNECT := "1"
const SIO_EVENT := "2"
const SIO_CONNECT_ERROR := "4"

# Estado de la conexión
var is_connected: bool = false
var socket: WebSocketPeer = null
var server_url: String = ""
var socket_id: String = ""
var auth_token: String = ""
var _ws_open: bool = false

# Cola de mensajes pendientes (se envían al conectar)
var pending_messages: Array = []

# Callbacks registrados por evento
var event_callbacks: Dictionary = {}

func _ready() -> void:
	socket = WebSocketPeer.new()
	server_url = GameConfig.get_server_url()

func _process(_delta: float) -> void:
	if not socket:
		return
	socket.poll()
	var state = socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_ws_open = true
		while socket.get_available_packet_count() > 0:
			_handle_packet(socket.get_packet().get_string_from_utf8())
	elif state == WebSocketPeer.STATE_CLOSED and _ws_open:
		_ws_open = false
		if is_connected:
			is_connected = false
			_on_disconnected()

## Construye la URL WebSocket de Socket.IO a partir de una URL http(s)/ws(s)
static func build_socket_url(base_url: String) -> String:
	var url = base_url.strip_edges().trim_suffix("/")
	if url.begins_with("https://"):
		url = "wss://" + url.substr(8)
	elif url.begins_with("http://"):
		url = "ws://" + url.substr(7)
	elif not (url.begins_with("ws://") or url.begins_with("wss://")):
		url = "ws://" + url
	return url + "/socket.io/?EIO=4&transport=websocket"

# Conectar al servidor con el token JWT (auth.token, igual que el cliente web)
func connect_to_server(token: String = "", url: String = "") -> void:
	if url != "":
		server_url = url
	if token != "":
		auth_token = token
	if is_connected or socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		return
	socket = WebSocketPeer.new()
	var ws_url = build_socket_url(server_url)
	print("🔌 Conectando a servidor: %s" % ws_url)
	var err = socket.connect_to_url(ws_url)
	if err != OK:
		print("❌ Error al conectar: %d" % err)
		error.emit("Error al conectar al servidor")

func disconnect_from_server() -> void:
	if socket and _ws_open:
		socket.send_text(EIO_MESSAGE + SIO_DISCONNECT)
		socket.close()
	var was_connected = is_connected
	is_connected = false
	_ws_open = false
	socket_id = ""
	pending_messages.clear()
	if was_connected:
		_on_disconnected()

func is_connected_to_server() -> bool:
	return is_connected

# Alias para compatibilidad
func emit_event(event: String, data: Dictionary = {}) -> void:
	emit_message(event, data)

func emit_message(event: String, data: Dictionary = {}) -> void:
	if not is_connected or socket == null:
		pending_messages.append({"event": event, "data": data})
		return
	socket.send_text(encode_event(event, data))

## Codifica un evento Socket.IO: 42["evento",{...}]
static func encode_event(event: String, data: Dictionary) -> String:
	return EIO_MESSAGE + SIO_EVENT + JSON.stringify([event, data])

func connect_event(event: String, callback: Callable) -> void:
	on(event, callback)

func on(event: String, callback: Callable) -> void:
	if not event_callbacks.has(event):
		event_callbacks[event] = []
	if not event_callbacks[event].has(callback):
		event_callbacks[event].append(callback)

func off(event: String, callback: Callable) -> void:
	if event_callbacks.has(event):
		event_callbacks[event].erase(callback)

## Elimina todos los callbacks cuyo objeto destino sea `target` (al cambiar de escena)
func off_target(target: Object) -> void:
	for event in event_callbacks.keys():
		var kept: Array = []
		for cb in event_callbacks[event]:
			if cb.is_valid() and cb.get_object() != target:
				kept.append(cb)
		event_callbacks[event] = kept

func get_socket_id() -> String:
	return socket_id

func is_my_socket_id(id: String) -> bool:
	return id == socket_id

# ---------------------------------------------------------------------------
# Protocolo
# ---------------------------------------------------------------------------

func _handle_packet(packet: String) -> void:
	if packet.is_empty():
		return
	var eio_type = packet.substr(0, 1)
	var payload = packet.substr(1)
	match eio_type:
		EIO_OPEN:
			# Handshake de Engine.IO -> conectar al namespace "/" con auth
			socket.send_text(EIO_MESSAGE + SIO_CONNECT + JSON.stringify({"token": auth_token}))
		EIO_PING:
			socket.send_text(EIO_PONG)
		EIO_CLOSE:
			socket.close()
		EIO_MESSAGE:
			_handle_socketio_packet(payload)

func _handle_socketio_packet(payload: String) -> void:
	if payload.is_empty():
		return
	var sio_type = payload.substr(0, 1)
	var body = payload.substr(1)
	match sio_type:
		SIO_CONNECT:
			var info = JSON.parse_string(body) if body != "" else {}
			socket_id = info.get("sid", "") if info is Dictionary else ""
			is_connected = true
			_on_connected()
		SIO_CONNECT_ERROR:
			var err_info = JSON.parse_string(body)
			var msg = err_info.get("message", "Error de conexión") if err_info is Dictionary else "Error de conexión"
			print("❌ connect_error: %s" % msg)
			error.emit(msg)
			_dispatch("connect_error", {"message": msg})
			socket.close()
		SIO_DISCONNECT:
			socket.close()
		SIO_EVENT:
			var parsed = parse_event(body)
			if not parsed.is_empty():
				_dispatch(parsed.event, parsed.data)

## Decodifica el cuerpo de un paquete EVENT: ["evento", data] (ignora ack ids/namespace)
static func parse_event(body: String) -> Dictionary:
	var start = body.find("[")
	if start == -1:
		return {}
	var arr = JSON.parse_string(body.substr(start))
	if not (arr is Array) or arr.is_empty():
		return {}
	var data = arr[1] if arr.size() > 1 else {}
	if not (data is Dictionary):
		data = {"value": data}
	return {"event": str(arr[0]), "data": data}

func _dispatch(event: String, data: Dictionary) -> void:
	if event == "chat_message":
		chat_message_received.emit(data)
	message_received.emit(event, data)
	if event_callbacks.has(event):
		for callback in event_callbacks[event].duplicate():
			if callback.is_valid():
				callback.call(data)

func _on_connected() -> void:
	print("✅ Conectado al servidor (socketId: %s)" % socket_id)
	connected.emit()
	_dispatch("connect", {"socketId": socket_id})
	var queued = pending_messages.duplicate()
	pending_messages.clear()
	for msg in queued:
		emit_message(msg["event"], msg["data"])

func _on_disconnected() -> void:
	print("❌ Desconectado del servidor")
	disconnected.emit()
	_dispatch("disconnect", {})

# ---------------------------------------------------------------------------
# API del juego (mismos payloads que el cliente web)
# ---------------------------------------------------------------------------

func join_game(character_id: String) -> void:
	emit_message("join_game", {"characterId": character_id})

func send_chat_message(message: String, type: String = "global", target_socket_id: String = "") -> void:
	var data = {"message": message, "type": type}
	if type == "private" and target_socket_id != "":
		data["targetSocketId"] = target_socket_id
	emit_message("chat_message", data)

func send_player_move(x: int, y: int, map: String = "") -> void:
	var data = {"x": x, "y": y}
	if map != "":
		data["map"] = map
	emit_message("player_move", data)

func update_stats(stats: Dictionary) -> void:
	emit_message("update_stats", {"stats": stats})

func attack_npc(instance_id: String, position: Dictionary, weapon_type: String = "melee") -> void:
	emit_message("attack_npc", {
		"instanceId": instance_id,
		"weaponType": weapon_type,
		"position": position
	})

func attack_player(target_socket_id: String, position: Dictionary, weapon_type: String = "melee") -> void:
	emit_message("player_attack", {
		"targetSocketId": target_socket_id,
		"weaponType": weapon_type,
		"position": position
	})

func resurrect() -> void:
	emit_message("player_resurrect", {})
