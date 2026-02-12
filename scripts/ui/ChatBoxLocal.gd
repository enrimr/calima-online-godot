extends Control

## ChatBox versión local (sin SocketClient) para testing

# Referencias a nodos de UI
@onready var messages_container = $ChatContainer/VBoxContainer/ScrollContainer/MessagesList
@onready var scroll_container = $ChatContainer/VBoxContainer/ScrollContainer
@onready var chat_input = $ChatContainer/VBoxContainer/InputContainer/ChatInput
@onready var send_button = $ChatContainer/VBoxContainer/InputContainer/SendButton

# Configuración del chat
const MAX_MESSAGES = 100
const SPAM_COOLDOWN = 0.5

# Colores por tipo de mensaje
const COLORS = {
	"global": Color(1.0, 1.0, 1.0),
	"info": Color(0.0, 0.75, 1.0),
	"error": Color(1.0, 0.0, 0.0),
	"warning": Color(1.0, 0.65, 0.0),
	"success": Color(0.0, 1.0, 0.0)
}

# Estado del chat
var last_message_time = 0.0
var command_history = []
var history_index = -1

func _ready():
	# Conectar señales de UI
	if chat_input:
		chat_input.text_submitted.connect(_on_chat_input_submitted)
		chat_input.gui_input.connect(_on_chat_input_gui_input)
	
	if send_button:
		send_button.pressed.connect(_on_send_button_pressed)
	
	# Mostrar mensaje de bienvenida
	add_message("Sistema", "¡Chat Local! Escribe /help para ver comandos.", "info")
	print("[ChatBoxLocal] Sistema de chat local inicializado")

func _on_chat_input_gui_input(event: InputEvent):
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_UP:
			_navigate_history(-1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DOWN:
			_navigate_history(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			toggle_chat_focus()
			get_viewport().set_input_as_handled()

func _navigate_history(direction: int):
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
	send_message(text)

func _on_send_button_pressed():
	if chat_input:
		send_message(chat_input.text)

func send_message(text: String):
	if text.strip_edges().is_empty():
		return
	
	if not _check_spam():
		add_message("Sistema", "Espera un momento antes de enviar otro mensaje.", "warning")
		return
	
	if text.begins_with("/"):
		command_history.append(text)
		if command_history.size() > 50:
			command_history.remove_at(0)
		history_index = -1
	
	if chat_input:
		chat_input.text = ""
	
	if text.begins_with("/"):
		_parse_command(text)
	else:
		add_message("Tú", text, "global")

func _check_spam() -> bool:
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - last_message_time < SPAM_COOLDOWN:
		return false
	last_message_time = current_time
	return true

func _parse_command(text: String):
	var parts = text.substr(1).split(" ", false, 1)
	var command = parts[0].to_lower()
	
	match command:
		"help", "ayuda":
			_show_help()
		"clear", "limpiar":
			_clear_chat()
		"ping":
			add_message("Sistema", "Pong!", "success")
		"test":
			add_message("Sistema", "Chat funcionando correctamente! ✓", "success")
		_:
			add_message("Sistema", "Comando: /" + command + ". Usa /help para ver comandos.", "info")

func _show_help():
	var help_text = """=== COMANDOS LOCALES ===
	/help - Mostrar ayuda
	/clear - Limpiar chat
	/ping - Test de respuesta
	/test - Verificar funcionamiento
	
	=== ATAJOS ===
	↑/↓ - Historial de comandos
	ESC - Cerrar chat"""
	
	add_message("Sistema", help_text, "info")

func _clear_chat():
	if messages_container:
		for child in messages_container.get_children():
			child.queue_free()
	add_message("Sistema", "Chat limpiado.", "info")

func add_message(from: String, message: String, type: String = "global"):
	if not messages_container:
		return
	
	if messages_container.get_child_count() >= MAX_MESSAGES:
		var oldest = messages_container.get_child(0)
		oldest.queue_free()
	
	var message_label = _create_message_label(from, message, type)
	messages_container.add_child(message_label)
	
	await get_tree().process_frame
	_scroll_to_bottom()

func _create_message_label(from: String, message: String, type: String) -> RichTextLabel:
	var label = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size.y = 20
	
	var color = COLORS.get(type, COLORS["global"])
	var time = Time.get_datetime_dict_from_system()
	var timestamp = "[color=#888888][%02d:%02d][/color] " % [time.hour, time.minute]
	
	var formatted_text = timestamp
	formatted_text += "[color=#%s][b]%s:[/b][/color] " % [color.to_html(false), from]
	formatted_text += "[color=#%s]%s[/color]" % [color.to_html(false), message]
	
	label.text = formatted_text
	return label

func _scroll_to_bottom():
	if scroll_container:
		await get_tree().process_frame
		scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)

func toggle_chat_focus():
	if not chat_input:
		return
	
	if chat_input.has_focus():
		chat_input.release_focus()
	else:
		chat_input.grab_focus()

func _input(event: InputEvent):
	if not chat_input:
		return
	
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ENTER and not chat_input.has_focus():
			toggle_chat_focus()
			get_viewport().set_input_as_handled()