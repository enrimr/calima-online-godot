extends Control

const UIScale = preload("res://scripts/ui/UIScale.gd")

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
	"success": Color(0.0, 1.0, 0.0),     # Verde
	"local": Color(0.6, 1.0, 0.6)        # Verde claro (mensajes del mapa)
}

# Estado del chat
var last_message_time = 0.0
var last_whisper_from = ""
var command_history = []
var history_index = -1
var is_visible_chat = true

# Referencia al SocketClient
var socket_client = null
# MultiplayerManager (lo asigna Game.gd en modo online) para resolver nombres -> socketId
var multiplayer_manager = null
# Modo táctil: el chat se coloca arriba (sin tapar la cruceta) y no bloquea el movimiento
var mobile_mode := false
## Zona libre (entre el HUD y los controles táctiles) donde se coloca el chat en móvil
var mobile_area := Rect2()
var unread := false
var _header: HBoxContainer = null
const MOBILE_MAX_SIZE := Vector2(560, 320)

# Señales
signal message_sent(message: String)
signal whisper_sent(to: String, message: String)
signal command_executed(command: String, args: Array)
## Cambios de visibilidad / mensajes sin leer (para el botón CHAT táctil)
signal chat_state_changed(open: bool, has_unread: bool)

func _ready():
	# Obtener referencia al SocketClient (autoload)
	socket_client = get_node_or_null("/root/SocketClient")
	if not socket_client:
		print("[ChatBox] ADVERTENCIA: SocketClient no encontrado como autoload")
	
	# Conectar señales de UI
	if chat_input:
		chat_input.text_submitted.connect(_on_chat_input_submitted)
		chat_input.gui_input.connect(_on_chat_input_gui_input)
		chat_input.focus_entered.connect(_on_chat_input_focus_entered)
	
	if send_button:
		send_button.pressed.connect(_on_send_button_pressed)
	
	# Conectar eventos de socket
	_connect_socket_events()
	
	# Mostrar mensaje de bienvenida
	add_message("Sistema", "¡Bienvenido a Calima Online! Escribe /help para ver los comandos disponibles.", "info")
	
	print("[ChatBox] Sistema de chat inicializado")

func _connect_socket_events():
	"""Conectar eventos del socket client (contrato del servidor: evento único chat_message)"""
	if socket_client:
		socket_client.connect_event("chat_message", _on_chat_message_received)
		print("[ChatBox] Eventos de socket conectados")

func _exit_tree():
	if socket_client:
		socket_client.off_target(self)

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
		
		"m", "mapa", "local":
			if args.is_empty():
				add_message("Sistema", "Uso: /m <mensaje>", "error")
			else:
				_send_chat(args, "local")
		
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
	/m <mensaje> - Hablar solo a los jugadores de tu mapa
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
	"""Listar jugadores online en el mapa actual (datos sincronizados por MultiplayerManager)"""
	var game_state = get_node_or_null("/root/GameState")
	if not socket_client or not socket_client.is_connected_to_server() or not game_state:
		add_message("Sistema", "No estás conectado al servidor.", "error")
		return
	var names: Array = []
	for op in game_state.online_players.values():
		if is_instance_valid(op):
			names.append(op.username)
	if names.is_empty():
		add_message("Sistema", "No hay otros jugadores en tu mapa.", "info")
	else:
		add_message("Sistema", "Jugadores en el mapa (%d): %s" % [names.size(), ", ".join(names)], "info")

func _send_global_message(message: String):
	"""Enviar mensaje global"""
	_send_chat(message, "global")

func _send_chat(message: String, type: String):
	if socket_client and socket_client.is_connected_to_server():
		socket_client.send_chat_message(message, type)
		# El mensaje se mostrará cuando el servidor lo reenvíe (broadcast incluye al emisor)
	else:
		add_message("Sistema", "No estás conectado al servidor.", "error")

func _send_whisper(to: String, message: String):
	"""Enviar susurro/mensaje privado (el servidor requiere targetSocketId)"""
	if not socket_client or not socket_client.is_connected_to_server():
		add_message("Sistema", "No estás conectado al servidor.", "error")
		return
	var target_id = ""
	if multiplayer_manager:
		target_id = multiplayer_manager.find_socket_id_by_name(to)
	if target_id.is_empty():
		add_message("Sistema", "El jugador '%s' no está en tu mapa." % to, "error")
		return
	socket_client.send_chat_message(message, "private", target_id)
	whisper_sent.emit(to, message)

# ===== RECEPCIÓN DE MENSAJES =====

func _on_chat_message_received(data: Dictionary):
	"""Recibir chat_message del servidor: {socketId, username, message, type}"""
	var from = str(data.get("username", "Desconocido"))
	var message = str(data.get("message", ""))
	var type = str(data.get("type", "global"))
	match type:
		"private":
			var is_mine = socket_client and socket_client.is_my_socket_id(str(data.get("socketId", "")))
			if is_mine:
				# En el eco al remitente, el servidor pone el destinatario en "username"
				add_message("Tú → " + from, message, "whisper_sent")
			else:
				last_whisper_from = from
				add_message(from + " →", message, "whisper_received")
				_play_notification_sound()
		"system":
			add_message("Sistema", message, "warning")
		"local":
			add_message(from, message, "local")
		_:
			add_message(from, message, "global")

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
	if mobile_mode and not is_visible_chat and not unread:
		unread = true
		chat_state_changed.emit(false, true)
	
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
	# Sin emojis: se muestran tal cual para evitar símbolos que no todos los sistemas renderizan
	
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

## Activar el modo táctil: el chat empieza oculto y se abre/cierra con el botón CHAT.
## Abierto ocupa la zona libre entre el HUD y los controles (ver set_mobile_area),
## así nunca tapa la cruceta ni los botones de acción.
func set_mobile_mode(enabled: bool) -> void:
	mobile_mode = enabled
	if not enabled:
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	grow_vertical = Control.GROW_DIRECTION_END
	if chat_input:
		chat_input.placeholder_text = "Toca para escribir..."
	if send_button:
		send_button.text = "Enviar"
	_ensure_header()
	if mobile_area.size == Vector2.ZERO:
		var vp := get_viewport_rect().size
		mobile_area = Rect2(10, 110, vp.x - 20, vp.y * 0.5 - 110)
	_apply_mobile_layout()
	_enable_game_input()
	hide_chat()

## Cabecera con título y botón Cerrar (solo móvil)
func _ensure_header() -> void:
	if _header:
		return
	var vbox := $ChatContainer/VBoxContainer
	_header = HBoxContainer.new()
	_header.name = "Header"
	var title := Label.new()
	title.text = "Chat"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("ffd34d"))
	_header.add_child(title)
	var close := Button.new()
	close.name = "CloseButton"
	close.text = "Cerrar"
	close.pressed.connect(hide_chat)
	_header.add_child(close)
	vbox.add_child(_header)
	vbox.move_child(_header, 0)

func set_mobile_area(area: Rect2) -> void:
	mobile_area = area
	if mobile_mode:
		_apply_mobile_layout()

func _apply_mobile_layout() -> void:
	var f := UIScale.factor(get_viewport_rect().size)
	theme = UIScale.make_theme(f, 15.0)
	var w := minf(MOBILE_MAX_SIZE.x * f, mobile_area.size.x)
	var h := minf(MOBILE_MAX_SIZE.y * f, mobile_area.size.y)
	position = mobile_area.position
	size = Vector2(w, maxf(h, 0.0))
	var touch := UIScale.touch_height(f)
	if scroll_container:
		scroll_container.custom_minimum_size.y = 0
	if chat_input:
		chat_input.custom_minimum_size.y = touch
	if send_button:
		send_button.custom_minimum_size = Vector2(80 * f, touch)
	if _header:
		_header.get_node("CloseButton").custom_minimum_size = Vector2(80 * f, touch)

## En la versión web el teclado del móvil solo aparece con un campo nativo del navegador
static func use_browser_prompt() -> bool:
	return OS.has_feature("web")

## Abrir la entrada de texto: diálogo nativo en web (abre el teclado del móvil),
## o foco en el campo (Android/iOS nativo muestran su teclado virtual).
func open_text_entry() -> void:
	if use_browser_prompt():
		_prompt_message()
	elif chat_input:
		chat_input.grab_focus()
		if mobile_mode:
			DisplayServer.virtual_keyboard_show(chat_input.text)

func _on_chat_input_focus_entered() -> void:
	# En móvil web tocar el campo no abre el teclado: usar el diálogo del navegador
	if mobile_mode and use_browser_prompt():
		chat_input.release_focus()
		_prompt_message.call_deferred()

func _prompt_message() -> void:
	if not use_browser_prompt():
		return
	var result = JavaScriptBridge.eval("window.prompt('Escribe tu mensaje (o /help)', '')", true)
	_enable_game_input()
	if typeof(result) == TYPE_STRING:
		send_message(result)

func toggle_chat_focus():
	"""Alternar foco del chat"""
	if not chat_input:
		return
	if mobile_mode:
		# Nunca congelar al jugador en móvil: la cruceta debe seguir funcionando
		open_text_entry()
		return
		
	if chat_input.has_focus():
		chat_input.release_focus()
		_enable_game_input()
	else:
		chat_input.grab_focus()
		_disable_game_input()

func _disable_game_input():
	"""Deshabilitar input del juego cuando el chat está activo"""
	if mobile_mode:
		return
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
	unread = false
	chat_state_changed.emit(true, false)
	_scroll_to_bottom()

func hide_chat():
	"""Ocultar chat"""
	visible = false
	is_visible_chat = false
	chat_state_changed.emit(false, unread)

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
