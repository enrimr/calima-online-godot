extends Node

## Cliente de WebSocket para conexión con el servidor
## Portado desde calima-online-client/js/api/SocketClient.js
## NOTA: Este script está configurado como autoload con el nombre "SocketClient"

signal connected()
signal disconnected()
signal error(message: String)
signal message_received(event: String, data: Dictionary)

# Señales específicas de chat
signal chat_message_received(data: Dictionary)
signal chat_whisper_received(data: Dictionary)
signal chat_info_received(data: Dictionary)
signal chat_combat_received(data: Dictionary)
signal console_message_received(data: Dictionary)

# Estado de la conexión
var is_connected: bool = false
var socket: WebSocketPeer = null
var server_url: String = "ws://localhost:3001"
var socket_id: String = ""

# Cola de mensajes pendientes
var pending_messages: Array = []

# Callbacks registrados
var event_callbacks: Dictionary = {}

func _ready() -> void:
	# Crear instancia del WebSocket
	socket = WebSocketPeer.new()
	print("✅ SocketClient inicializado")

func _process(_delta: float) -> void:
	if socket:
		socket.poll()
		
		var state = socket.get_ready_state()
		
		if state == WebSocketPeer.STATE_OPEN:
			if not is_connected:
				is_connected = true
				_on_connected()
			
			# Procesar mensajes recibidos
			while socket.get_available_packet_count():
				var packet = socket.get_packet()
				var message = packet.get_string_from_utf8()
				_handle_message(message)
		
		elif state == WebSocketPeer.STATE_CLOSED:
			if is_connected:
				is_connected = false
				_on_disconnected()

# Conectar al servidor
func connect_to_server(url: String = "") -> void:
	if url != "":
		server_url = url
	
	print("🔌 Conectando a servidor: %s" % server_url)
	
	var err = socket.connect_to_url(server_url)
	if err != OK:
		print("❌ Error al conectar: %d" % err)
		error.emit("Error al conectar al servidor")

# Desconectar del servidor
func disconnect_from_server() -> void:
	if socket:
		socket.close()
		is_connected = false
		print("🔌 Desconectado del servidor")

# Verificar si está conectado al servidor
func is_connected_to_server() -> bool:
	return is_connected

# Enviar mensaje al servidor (alias para compatibilidad)
func emit_event(event: String, data: Dictionary = {}) -> void:
	emit_message(event, data)

# Enviar mensaje al servidor
func emit_message(event: String, data: Dictionary = {}) -> void:
	if not is_connected:
		print("⚠️ No conectado, mensaje pendiente: %s" % event)
		pending_messages.append({"event": event, "data": data})
		return
	
	var message = {
		"event": event,
		"data": data
	}
	
	var json = JSON.stringify(message)
	socket.send_text(json)
	print("📤 Mensaje enviado: %s" % event)

# Conectar evento (alias para registrar callback)
func connect_event(event: String, callback: Callable) -> void:
	on(event, callback)

# Registrar callback para un evento
func on(event: String, callback: Callable) -> void:
	if not event_callbacks.has(event):
		event_callbacks[event] = []
	
	event_callbacks[event].append(callback)
	print("📝 Callback registrado para evento: %s" % event)

# Obtener el socket ID
func get_socket_id() -> String:
	return socket_id

# Verificar si un socketId es el propio
func is_my_socket_id(id: String) -> bool:
	return id == socket_id

# Manejadores internos
func _on_connected() -> void:
	print("✅ Conectado al servidor")
	connected.emit()
	
	# Enviar mensajes pendientes
	for msg in pending_messages:
		emit_message(msg["event"], msg["data"])
	pending_messages.clear()

func _on_disconnected() -> void:
	print("❌ Desconectado del servidor")
	disconnected.emit()

func _handle_message(message: String) -> void:
	var json = JSON.new()
	var parse_error = json.parse(message)
	
	if parse_error != OK:
		print("❌ Error al parsear mensaje JSON: %s" % message)
		return
	
	var data = json.data
	
	if not data is Dictionary:
		print("⚠️ Mensaje no es un diccionario: %s" % message)
		return
	
	var event = data.get("event", "")
	var event_data = data.get("data", {})
	
	if event == "":
		print("⚠️ Mensaje sin evento: %s" % message)
		return
	
	print("📥 Mensaje recibido: %s" % event)
	
	# Evento especial: asignación de socketId
	if event == "socket_id":
		socket_id = event_data.get("id", "")
		print("🔑 Socket ID asignado: %s" % socket_id)
	
	# Emitir señales específicas de chat
	match event:
		"chat:message":
			chat_message_received.emit(event_data)
		"chat:whisper":
			chat_whisper_received.emit(event_data)
		"chat:info":
			chat_info_received.emit(event_data)
		"chat:combat":
			chat_combat_received.emit(event_data)
		"console:message":
			console_message_received.emit(event_data)
	
	# Emitir señal general
	message_received.emit(event, event_data)
	
	# Ejecutar callbacks registrados
	if event_callbacks.has(event):
		for callback in event_callbacks[event]:
			callback.call(event_data)

# Funciones específicas del juego (convenientes)
func join_game(character_id: String) -> void:
	emit_message("join_game", {"characterId": character_id})

func send_chat_message(message: String, type: String = "global", to: String = "") -> void:
	var data = {
		"message": message,
		"type": type
	}
	
	# Agregar destinatario si es mensaje privado
	if type == "private" and not to.is_empty():
		data["to"] = to
	
	emit_message("chat:message", data)

func send_whisper(to: String, message: String) -> void:
	emit_message("chat:whisper", {
		"to": to,
		"message": message
	})

func sync_player_position(x: int, y: int, heading: int, map: String) -> void:
	emit_message("player_move", {
		"position": {
			"x": x,
			"y": y,
			"heading": heading,
			"map": map
		}
	})

func attack_player(target_socket_id: String) -> void:
	emit_message("attack_player", {
		"targetSocketId": target_socket_id
	})

func attack_npc(npc_instance_id: String) -> void:
	emit_message("attack_npc", {
		"instanceId": npc_instance_id
	})

func change_map(new_map: String, x: int, y: int) -> void:
	emit_message("change_map", {
		"map": new_map,
		"x": x,
		"y": y
	})