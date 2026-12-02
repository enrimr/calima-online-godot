extends Node

## Cliente Socket.IO v4 (Engine.IO v4 sobre WebSocket) para Godot.
## Portado desde calima-online-client/js/api/SocketClient.js
## Habla el mismo protocolo que el cliente web (socket.io-client), así que
## usa los mismos handlers del servidor (join_game, player_move, chat_message...).
## NOTA: Este script está configurado como autoload con el nombre "SocketClient"

signal connected()
signal disconnected()
signal error(message: String)
signal message_received(event: String, data: Variant)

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

const MAX_RECONNECT_ATTEMPTS := 5
const RECONNECT_DELAY := 1.0

# URL base del servidor (mismo host/puerto que la API, sin /api)
var server_url: String = "http://localhost:3000"
var socket: WebSocketPeer = null
var socket_id: String = ""

var _auth_token: String = ""
var _ws_open: bool = false       # WebSocket abierto (transporte)
var _sio_connected: bool = false # Handshake Socket.IO completado
var _manual_close: bool = false
var _reconnect_attempts: int = 0
var _reconnect_timer: float = -1.0

# Cola de mensajes pendientes (se envían al conectar)
var pending_messages: Array = []

# Callbacks registrados: event -> Array[Callable]
var event_callbacks: Dictionary = {}

func _ready() -> void:
	socket = WebSocketPeer.new()
	print("✅ SocketClient (Socket.IO) inicializado")

func _process(delta: float) -> void:
	if _reconnect_timer >= 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer < 0.0:
			_open_socket()
		return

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
		_handle_transport_closed()

# ==================== CONEXIÓN ====================

## Conecta al servidor. `url` es la URL base http(s) del servidor (sin /api).
func connect_to_server(url: String = "", token: String = "") -> void:
	if url != "":
		server_url = url
	if token != "":
		_auth_token = token
	_manual_close = false
	_reconnect_attempts = 0
	_open_socket()

func _open_socket() -> void:
	_reconnect_timer = -1.0
	if socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		socket.close()
	socket = WebSocketPeer.new()
	var ws_url = build_ws_url(server_url)
	print("🔌 Conectando a Socket.IO: %s" % ws_url)
	var err = socket.connect_to_url(ws_url)
	if err != OK:
		print("❌ Error al conectar: %d" % err)
		error.emit("Error al conectar al servidor")
		_schedule_reconnect()

## Convierte http(s)://host[:port][/api] en ws(s)://host[:port]/socket.io/?EIO=4&transport=websocket
static func build_ws_url(base: String) -> String:
	var url = base.strip_edges()
	if url.ends_with("/"):
		url = url.substr(0, url.length() - 1)
	if url.ends_with("/api"):
		url = url.substr(0, url.length() - 4)
	if url.begins_with("https://"):
		url = "wss://" + url.substr(8)
	elif url.begins_with("http://"):
		url = "ws://" + url.substr(7)
	elif not (url.begins_with("ws://") or url.begins_with("wss://")):
		url = "ws://" + url
	return url + "/socket.io/?EIO=4&transport=websocket"

func disconnect_from_server() -> void:
	_manual_close = true
	_reconnect_timer = -1.0
	if socket and _ws_open:
		if _sio_connected:
			socket.send_text(EIO_MESSAGE + SIO_DISCONNECT)
		socket.close()
	var was_connected = _sio_connected
	_ws_open = false
	_sio_connected = false
	socket_id = ""
	pending_messages.clear()
	if was_connected:
		print("🔌 Desconectado del servidor")
		disconnected.emit()

func is_connected_to_server() -> bool:
	return _sio_connected

func get_socket_id() -> String:
	return socket_id

func is_my_socket_id(id: String) -> bool:
	return id == socket_id

func _handle_transport_closed() -> void:
	var was_connected = _sio_connected
	_sio_connected = false
	socket_id = ""
	if was_connected:
		print("❌ Desconectado del servidor")
		disconnected.emit()
	if not _manual_close:
		_schedule_reconnect()

func _schedule_reconnect() -> void:
	if _manual_close or _reconnect_attempts >= MAX_RECONNECT_ATTEMPTS:
		if not _manual_close:
			error.emit("No se pudo conectar al servidor")
		return
	_reconnect_attempts += 1
	_reconnect_timer = RECONNECT_DELAY * _reconnect_attempts
	print("🔄 Reintentando conexión (%d/%d)..." % [_reconnect_attempts, MAX_RECONNECT_ATTEMPTS])

# ==================== PROTOCOLO ====================

func _handle_packet(packet: String) -> void:
	if packet.is_empty():
		return
	var eio_type = packet[0]
	var payload = packet.substr(1)

	match eio_type:
		EIO_OPEN:
			# Handshake Engine.IO recibido: conectar al namespace "/" con auth
			var auth = {}
			if not _auth_token.is_empty():
				auth["token"] = _auth_token
			socket.send_text(EIO_MESSAGE + SIO_CONNECT + JSON.stringify(auth))
		EIO_PING:
			socket.send_text(EIO_PONG)
		EIO_CLOSE:
			socket.close()
		EIO_MESSAGE:
			_handle_sio_packet(payload)

func _handle_sio_packet(payload: String) -> void:
	if payload.is_empty():
		return
	var sio_type = payload[0]
	var body = payload.substr(1)
	# Saltar namespace ("/ns,") y ack id numérico si existen
	if body.begins_with("/"):
		var comma = body.find(",")
		body = body.substr(comma + 1) if comma >= 0 else ""
	while not body.is_empty() and body[0] >= "0" and body[0] <= "9":
		body = body.substr(1)

	match sio_type:
		SIO_CONNECT:
			var info = JSON.parse_string(body) if not body.is_empty() else {}
			socket_id = info.get("sid", "") if info is Dictionary else ""
			_sio_connected = true
			_reconnect_attempts = 0
			print("✅ Conectado al servidor (socketId: %s)" % socket_id)
			connected.emit()
			for msg in pending_messages:
				emit_message(msg["event"], msg["data"])
			pending_messages.clear()
		SIO_CONNECT_ERROR:
			var info = JSON.parse_string(body)
			var msg = info.get("message", "Error de conexión") if info is Dictionary else "Error de conexión"
			print("❌ Error de conexión Socket.IO: %s" % msg)
			_manual_close = true  # Error de auth: no reintentar
			error.emit(msg)
			socket.close()
		SIO_DISCONNECT:
			_manual_close = true
			socket.close()
		SIO_EVENT:
			var arr = JSON.parse_string(body)
			if not (arr is Array) or arr.is_empty():
				print("⚠️ Paquete de evento inválido: %s" % body.substr(0, 100))
				return
			var event_name: String = str(arr[0])
			var data = arr[1] if arr.size() > 1 else {}
			_dispatch(event_name, data)

func _dispatch(event_name: String, data: Variant) -> void:
	if event_name == "error" and data is Dictionary:
		error.emit(data.get("message", "Error del servidor"))
	message_received.emit(event_name, data)
	if event_callbacks.has(event_name):
		for callback in event_callbacks[event_name].duplicate():
			if callback.is_valid():
				callback.call(data)

## Codifica un evento como paquete Socket.IO: 42["event",data]
static func encode_event(event_name: String, data: Variant) -> String:
	return EIO_MESSAGE + SIO_EVENT + JSON.stringify([event_name, data])

# ==================== API PÚBLICA ====================

func emit_event(event_name: String, data: Dictionary = {}) -> void:
	emit_message(event_name, data)

func emit_message(event_name: String, data: Dictionary = {}) -> void:
	if not _sio_connected:
		pending_messages.append({"event": event_name, "data": data})
		return
	socket.send_text(encode_event(event_name, data))

func connect_event(event_name: String, callback: Callable) -> void:
	on(event_name, callback)

func on(event_name: String, callback: Callable) -> void:
	if not event_callbacks.has(event_name):
		event_callbacks[event_name] = []
	event_callbacks[event_name].append(callback)

func off(event_name: String, callback: Callable) -> void:
	if event_callbacks.has(event_name):
		event_callbacks[event_name].erase(callback)

## Elimina todos los callbacks cuyo objeto destino sea `target` (al salir de escena)
func off_target(target: Object) -> void:
	for event_name in event_callbacks.keys():
		var kept: Array = []
		for cb in event_callbacks[event_name]:
			if cb.is_valid() and cb.get_object() != target:
				kept.append(cb)
		event_callbacks[event_name] = kept

# ==================== EVENTOS DEL JUEGO (mismo contrato que el front web) ====================

func join_game(character_id: String) -> void:
	emit_message("join_game", {"characterId": character_id})

## type: global | local | private (private requiere target_socket_id)
func send_chat_message(message: String, type: String = "global", target_socket_id: String = "") -> void:
	var data = {"message": message, "type": type}
	if type == "private" and not target_socket_id.is_empty():
		data["targetSocketId"] = target_socket_id
	emit_message("chat_message", data)

func sync_player_position(x: int, y: int, map: String = "") -> void:
	var data = {"x": x, "y": y}
	if not map.is_empty():
		data["map"] = map
	emit_message("player_move", data)

## El servidor lee position.x/position.y sin comprobar: hay que enviarlos siempre
func attack_player(target_socket_id: String, x: int = 0, y: int = 0, weapon_type: String = "melee") -> void:
	emit_message("player_attack", {"targetSocketId": target_socket_id, "weaponType": weapon_type,
		"position": {"x": x, "y": y}})

func attack_npc(npc_instance_id: String, x: int = 0, y: int = 0, weapon_type: String = "melee") -> void:
	emit_message("attack_npc", {"instanceId": npc_instance_id, "weaponType": weapon_type,
		"position": {"x": x, "y": y}})

func resurrect() -> void:
	emit_message("player_resurrect", {})
