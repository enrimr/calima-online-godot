extends Control

## Chat system for Calima Online
## Press Enter to open, type message, press Enter to send

signal message_sent(text: String)

var is_open: bool = false
var chat_input: LineEdit
var chat_history: RichTextLabel
var chat_container: PanelContainer
var max_messages: int = 50
var messages: Array = []

func _ready() -> void:
	# Configurar como overlay en la esquina inferior izquierda
	anchor_left = 0
	anchor_top = 1
	anchor_right = 0
	anchor_bottom = 1
	offset_left = 10
	offset_top = -210
	offset_right = 410
	offset_bottom = -10
	
	_create_ui()
	
	# Empezar cerrado
	_set_chat_open(false)
	
	print("✅ Chat system initialized")

func _create_ui() -> void:
	# Contenedor principal
	chat_container = PanelContainer.new()
	chat_container.name = "ChatContainer"
	chat_container.anchor_right = 1.0
	chat_container.anchor_bottom = 1.0
	add_child(chat_container)
	
	var vbox = VBoxContainer.new()
	chat_container.add_child(vbox)
	
	# Historial de chat (scroll)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 150)
	scroll.follow_focus = true
	vbox.add_child(scroll)
	
	chat_history = RichTextLabel.new()
	chat_history.name = "ChatHistory"
	chat_history.bbcode_enabled = true
	chat_history.scroll_following = true
	chat_history.add_theme_font_size_override("normal_font_size", 14)
	scroll.add_child(chat_history)
	
	# Input de chat
	chat_input = LineEdit.new()
	chat_input.name = "ChatInput"
	chat_input.placeholder_text = "Press Enter to chat..."
	chat_input.add_theme_font_size_override("font_size", 14)
	chat_input.text_submitted.connect(_on_message_submitted)
	vbox.add_child(chat_input)
	
	# Estilo del panel
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.7)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color("d4af37")  # Dorado
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	chat_container.add_theme_stylebox_override("panel", style)
	
	# Añadir mensaje de bienvenida
	add_system_message("Press Enter to open chat")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_chat"):
		toggle_chat()
		get_viewport().set_input_as_handled()  # Consumir el evento

func toggle_chat() -> void:
	_set_chat_open(not is_open)

func _set_chat_open(open: bool) -> void:
	is_open = open
	
	if is_open:
		# Abrir chat
		chat_input.editable = true
		chat_input.grab_focus()
		chat_input.placeholder_text = "Type message and press Enter..."
		# Desactivar movimiento del jugador
		var game_state = get_node_or_null("/root/GameState")
		if game_state and game_state.player:
			game_state.player.can_move = false
	else:
		# Cerrar chat
		chat_input.editable = false
		chat_input.release_focus()
		chat_input.text = ""
		chat_input.placeholder_text = "Press Enter to chat..."
		# Reactivar movimiento del jugador
		var game_state = get_node_or_null("/root/GameState")
		if game_state and game_state.player:
			game_state.player.can_move = true

func _on_message_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		# Si está vacío, cerrar chat
		_set_chat_open(false)
		return
	
	# Enviar mensaje
	send_message(text)
	
	# Limpiar y cerrar
	chat_input.text = ""
	_set_chat_open(false)

func send_message(text: String) -> void:
	# Añadir a historial local
	var game_state = get_node_or_null("/root/GameState")
	var username = "Player"
	if game_state and game_state.player:
		username = game_state.player.character_name if not game_state.player.character_name.is_empty() else "Player"
	
	add_message(username, text, Color("4a9eff"))
	
	# Emitir señal para que se envíe al servidor
	message_sent.emit(text)
	
	print("💬 Chat: %s: %s" % [username, text])

func add_message(username: String, text: String, color: Color = Color.WHITE) -> void:
	# Añadir a array
	messages.append({"user": username, "text": text, "color": color})
	
	# Limitar cantidad de mensajes
	if messages.size() > max_messages:
		messages.pop_front()
	
	# Actualizar display
	_update_chat_display()

func add_system_message(text: String) -> void:
	add_message("System", text, Color("d4af37"))  # Dorado

func _update_chat_display() -> void:
	chat_history.clear()
	
	for msg in messages:
		var color_hex = msg.color.to_html()
		chat_history.append_text("[color=%s]%s:[/color] %s\n" % [color_hex, msg.user, msg.text])
	
	# Scroll al final
	chat_history.scroll_to_line(messages.size())

func _process(_delta: float) -> void:
	# Si está escribiendo y presiona ESC, cerrar chat
	if is_open and Input.is_action_just_pressed("ui_cancel"):
		_set_chat_open(false)