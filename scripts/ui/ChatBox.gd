extends Control

# Referencias a nodos de UI
@onready var messages_container = $ChatContainer/VBoxContainer/ScrollContainer/MessagesList
@onready var scroll_container = $ChatContainer/VBoxContainer/ScrollContainer
@onready var chat_input = $ChatContainer/VBoxContainer/InputContainer/ChatInput
@onready var send_button = $ChatContainer/VBoxContainer/InputContainer/SendButton

# Configuración del chat
const MAX_MESSAGES = 100
const SPAM_COOLDOWN = 0.5 # segundos
const AUTO_SCROLL_THRESHOLD = 50 # píxeles desde el fondo

# Colores por tipo de mensaje
const COLORS = {
	"global": Color(1.0, 1.0, 1.0),      # Blanco
	"whisper_sent": Color(1.0, 0.41, 0.71), # Rosa
	"whisper_received": Color(1.0, 0.84, 0.0), # Dorado
	"info": Color(0.0, 0.75, 1.0),       # Azul claro
	"combat": Color(1.0, 0.27, 0.27),    # Rojo
	"console": Color(0.67, 0.67, 0.67),  # Gris
	"error": Color(1.0, 0.0, 0.0),       # Rojo brillante
	"warning": Color(1.0, 0.65, 0.0),    # Naranja
	"success": Color(0.0, 1.0, 0.0)      # Verde
}

# Estado del chat
var last_message_time = 0.0
var last_whisper_from = ""
var command_history = []
var history_index = -1
var is_visible_chat = true

# Referencia al SocketClient
var socket_client = null

# Señales
signal message_sent(message: String)
signal whisper_sent(to: String, message: String)
signal command_executed(command: String, args: Array)

func _ready():
	# Obtener referencia al SocketClient (autoload)
	socket_client = get_node_or_null("/root/SocketClient")
	if not socket_client:
		print("[ChatBox] ADVERTENCIA: SocketClient no encontrado como autoload")
	
	# Conectar señales de UI
	if chat_input:
		chat_input.text_submitted.connect(_on_chat_input_submitted)
		chat_input.gui_input.connect(_on_chat_input_gui_input)
	
	if send_button:
		send_button.pressed.connect(_on_send_button_pressed)
	
	# Conectar eventos de socket
	_connect_socket_events()
	
	# Mostrar mensaje de bienvenida
	add_message("Sistema", "¡Bienvenido a Calima Online! Escribe /help para ver los comandos disponibles.", "info")
	
	print("[ChatBox] Sistema de chat inicializado")

func _connect_socket_events():
	"""Conectar eventos del socket client"""
	if socket_client:
		# Eventos de chat
		# Evento único del servidor: 'chat_message' (type: global|local|private|system)
		socket_client.connect_event("chat_message", _on_chat_message_received)
		
		print("[ChatBox] Eventos de socket conectados")

func _on_chat_input_gui_input(event: InputEvent):
	"""Manejar input especial en el campo de chat"""
	if event is InputEventKey and event.pressed:
		# Navegar por historial de comandos
		if event.keycode == KEY_UP:
			_navigate_history(-1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DOWN:
			_navigate_history(1)
			get_viewport().set_input_as_handled()
		# Toggle chat con Enter/Escape
		elif event.keycode == KEY_ESCAPE:
			toggle_chat_focus()
			get_viewport().set_input_as_handled()

func _navigate_history(direction: int):
	"""Navegar por el historial de comandos"""
	if command_history.is_empty() or not chat_input:
		return
	
	history_index += direction
	history_index = clamp(history_index, -1, command_history.size() - 1)
	
	if history_index >= 0:
		chat_input.text = command_history[history_index]
		chat_input.caret_column = chat_input.text.length()
	else:
		chat_input.text = ""

func _on_chat_input_submitted(text: String):
	"""Cuando se envía un mensaje"""
	send_message(text)

func _on_send_button_pressed():
	"""Cuando se presiona el botón de enviar"""
	send_message(chat_input.text)

func send_message(text: String):
	"""Enviar un mensaje o comando"""
	if text.strip_edges().is_empty():
		return
	
	# Verificar spam
	if not _check_spam():
		add_message("Sistema", "Por favor, espera un momento antes de enviar otro mensaje.", "warning")
		return
	
	# Agregar al historial
	if text.begins_with("/"):
		command_history.append(text)
		if command_history.size() > 50:
			command_history.remove_at(0)
		history_index = -1
	
	# Limpiar input
	if chat_input:
		chat_input.text = ""
	
	# Procesar comando o mensaje
	if text.begins_with("/"):
		_parse_command(text)
	else:
		# Enviar mensaje global
		_send_global_message(text)

func _check_spam() -> bool:
	"""Verificar cooldown de spam"""
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - last_message_time < SPAM_COOLDOWN:
		return false
	last_message_time = current_time
	return true

func _parse_command(text: String):
	"""Procesar comandos de chat"""
	var parts = text.substr(1).split(" ", false, 1)
	var command = parts[0].to_lower()
	var args = parts[1] if parts.size() > 1 else ""
	
	match command:
		"w", "whisper", "susurro":
			_handle_whisper_command(args)
		
		"r", "reply", "responder":
			_handle_reply_command(args)
		
		"help", "ayuda", "?":
			_show_help()
		
		"clear", "limpiar", "cls":
			_clear_chat()
		
		"online", "jugadores":
			_request_online_players()
		
		"ping":
			add_message("Sistema", "Pong!", "info")
		
		_:
			add_message("Sistema", "Comando desconocido: /" + command + ". Escribe /help para ver comandos disponibles.", "error")
	
	# Emitir señal de comando ejecutado
	command_executed.emit(command, [args])

func _handle_whisper_command(args: String):
	"""Manejar comando de susurro"""
	if args.is_empty():
		add_message("Sistema", "Uso: /w <usuario> <mensaje>", "error")
		return
	
	var parts = args.split(" ", false, 1)
	if parts.size() < 2:
		add_message("Sistema", "Uso: /w <usuario> <mensaje>", "error")
		return
	
	var to = parts[0]
	var message = parts[1]
	
	_send_whisper(to, message)

func _handle_reply_command(args: String):
	"""Responder al último susurro"""
	if last_whisper_from.is_empty():
		add_message("Sistema", "No hay nadie a quien responder.", "error")
		return
	
	if args.is_empty():
		add_message("Sistema", "Uso: /r <mensaje>", "error")
		return
	
	_send_whisper(last_whisper_from, args)

func _show_help():
	"""Mostrar ayuda de comandos"""
	var help_text = """
	=== COMANDOS DE CHAT ===
	/w <usuario> <mensaje> - Enviar mensaje privado (susurro)
	/r <mensaje> - Responder al último susurro
	/clear - Limpiar el chat
	/online - Ver jugadores conectados
	/help - Mostrar esta ayuda
	/ping - Verificar conexión
	
	=== ATAJOS ===
	↑/↓ - Navegar historial de comandos
	ESC - Cerrar/Abrir chat
	""".strip_edges()
	
	add_message("Sistema", help_text, "info")

func _clear_chat():
	"""Limpiar el historial de chat"""
	if messages_container:
		for child in messages_container.get_children():
			child.queue_free()
	add_message("Sistema", "Chat limpiado.", "info")

func _request_online_players():
	"""Listar jugadores online en el mapa actual (sincronizados por MultiplayerManager)"""
	if not (socket_client and socket_client.is_connected_to_server()):
		add_message("Sistema", "No estás conectado al servidor.", "error")
		return
	var names: Array = []
	var game_state = get_node_or_null("/root/GameState")
	if game_state:
		for p in game_state.online_players.values():
			names.append(p.display_name)
	if names.is_empty():
		add_message("Sistema", "No hay otros jugadores en el mapa.", "info")
	else:
		add_message("Sistema", "Jugadores en el mapa (%d): %s" % [names.size(), ", ".join(names)], "info")

func _exit_tree():
	if socket_client:
		socket_client.off_target(self)

func _find_socket_id_by_username(username: String) -> String:
	var game_state = get_node_or_null("/root/GameState")
	if game_state:
		for id in game_state.online_players:
			if game_state.online_players[id].display_name.to_lower() == username.to_lower():
				return id
	return ""

func _send_global_message(message: String):
	"""Enviar mensaje global"""
	if socket_client and socket_client.is_connected_to_server():
		socket_client.send_chat_message(message, "global")
		# El mensaje se mostrará cuando el servidor lo envíe de vuelta
	else:
		# Modo local: mostrarlo directamente
		add_message("Tú", message, "global")
	message_sent.emit(message)

func _send_whisper(to: String, message: String):
	"""Enviar susurro/mensaje privado"""
	if socket_client and socket_client.is_connected_to_server():
		var target_id = _find_socket_id_by_username(to)
		if target_id == "":
			add_message("Sistema", "%s no está en tu mapa." % to, "error")
			return
		# El servidor devuelve un eco del susurro, que se muestra al recibirlo
		socket_client.send_chat_message(message, "private", target_id)
		whisper_sent.emit(to, message)
	else:
		add_message("Sistema", "No estás conectado al servidor.", "error")

# ===== RECEPCIÓN DE MENSAJES =====

func _on_chat_message_received(data: Dictionary):
	"""Recibir mensaje del servidor (evento 'chat_message')"""
	var type = str(data.get("type", "global"))
	var message = str(data.get("message", ""))
	match type:
		"private":
			if socket_client and socket_client.is_my_socket_id(str(data.get("socketId", ""))):
				add_message("Tú → " + str(data.get("username", "?")), message, "whisper_sent")
			else:
				_on_whisper_received({"from": data.get("targetUsername", data.get("username", "?")), "message": message})
		"system":
			add_message("Sistema", message, "info")
		_:
			add_message(str(data.get("username", "Desconocido")), message, "global")

func _on_whisper_received(data: Dictionary):
	"""Recibir susurro"""
	var from = data.get("from", "Desconocido")
	var message = data.get("message", "")
	last_whisper_from = from
	add_message(from + " →", message, "whisper_received")
	
	# Reproducir sonido de notificación
	_play_notification_sound()

func _on_info_message_received(data: Dictionary):
	"""Recibir mensaje de información"""
	var message = data.get("message", "")
	var type = data.get("type", "info")
	add_message("Info", message, type)

func _on_combat_message_received(data: Dictionary):
	"""Recibir mensaje de combate"""
	var message = data.get("message", "")
	add_message("Combate", message, "combat")

func _on_console_message_received(data: Dictionary):
	"""Recibir mensaje de consola"""
	var message = data.get("message", "")
	var color_hex = data.get("color", "#AAAAAA")
	
	# Convertir hex a Color si es necesario
	var color = Color.html(color_hex) if color_hex.begins_with("#") else COLORS["console"]
	
	add_message("Sistema", message, "console", color)

# ===== GESTIÓN DE MENSAJES =====

func add_message(from: String, message: String, type: String = "global", custom_color: Color = Color.WHITE):
	"""Agregar mensaje al chat"""
	if not messages_container:
		return
	
	# Limitar número de mensajes
	if messages_container.get_child_count() >= MAX_MESSAGES:
		var oldest = messages_container.get_child(0)
		oldest.queue_free()
	
	# Crear nodo de mensaje
	var message_label = _create_message_label(from, message, type, custom_color)
	messages_container.add_child(message_label)
	
	# Auto-scroll al final
	await get_tree().process_frame
	_scroll_to_bottom()

func _create_message_label(from: String, message: String, type: String, custom_color: Color = Color.WHITE) -> RichTextLabel:
	"""Crear label formateado para un mensaje"""
	var label = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size.y = 20
	
	# Determinar color
	var color = custom_color if custom_color != Color.WHITE else COLORS.get(type, COLORS["global"])
	
	# Formatear mensaje con BBCode
	var formatted_text = ""
	
	# Timestamp
	var time = Time.get_datetime_dict_from_system()
	var timestamp = "[color=#888888][%02d:%02d][/color] " % [time.hour, time.minute]
	
	# Nombre del remitente
	var from_color = color
	if type == "whisper_received":
		from_color = COLORS["whisper_received"]
	elif type == "whisper_sent":
		from_color = COLORS["whisper_sent"]
	
	formatted_text += timestamp
	formatted_text += "[color=#%s][b]%s:[/b][/color] " % [from_color.to_html(false), from]
	
	# Mensaje
	formatted_text += "[color=#%s]%s[/color]" % [color.to_html(false), _format_message_text(message)]
	
	label.text = formatted_text
	
	return label

func _format_message_text(text: String) -> String:
	"""Formatear texto del mensaje (emojis, links, etc)"""
	# Reemplazar emojis simples
	text = text.replace(":)", "😊")
	text = text.replace(":(", "😢")
	text = text.replace(":D", "😄")
	text = text.replace(":P", "😛")
	text = text.replace(";)", "😉")
	text = text.replace("<3", "❤️")
	
	return text

func _scroll_to_bottom():
	"""Hacer scroll al final del chat"""
	if scroll_container:
		await get_tree().process_frame
		scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)

func _play_notification_sound():
	"""Reproducir sonido de notificación"""
	# TODO: Implementar cuando tengamos sistema de audio
	pass

# ===== CONTROL DE VISIBILIDAD =====

func toggle_chat_focus():
	"""Alternar foco del chat"""
	if not chat_input:
		return
		
	if chat_input.has_focus():
		chat_input.release_focus()
		_enable_game_input()
	else:
		chat_input.grab_focus()
		_disable_game_input()

func _disable_game_input():
	"""Deshabilitar input del juego cuando el chat está activo"""
	var game_state = get_node_or_null("/root/GameState")
	if game_state and game_state.player:
		game_state.player.set_process_input(false)
		game_state.player.set_physics_process(false)
		print("[ChatBox] Input del juego deshabilitado")

func _enable_game_input():
	"""Reactivar input del juego cuando el chat se cierra"""
	var game_state = get_node_or_null("/root/GameState")
	if game_state and game_state.player:
		game_state.player.set_process_input(true)
		game_state.player.set_physics_process(true)
		print("[ChatBox] Input del juego reactivado")

func show_chat():
	"""Mostrar chat"""
	visible = true
	is_visible_chat = true

func hide_chat():
	"""Ocultar chat"""
	visible = false
	is_visible_chat = false

func toggle_chat():
	"""Alternar visibilidad del chat"""
	if is_visible_chat:
		hide_chat()
	else:
		show_chat()

# ===== INPUT GLOBAL =====

func _input(event: InputEvent):
	"""Manejar input global para el chat"""
	if not chat_input:
		return
		
	if event is InputEventKey and event.pressed:
		# Abrir chat con Enter
		if event.keycode == KEY_ENTER and not chat_input.has_focus():
			toggle_chat_focus()
			get_viewport().set_input_as_handled()

# ===== UTILIDADES =====

func get_chat_input() -> LineEdit:
	"""Obtener referencia al input del chat"""
	return chat_input

func is_chat_focused() -> bool:
	"""Verificar si el chat tiene el foco"""
	return chat_input and chat_input.has_focus()
