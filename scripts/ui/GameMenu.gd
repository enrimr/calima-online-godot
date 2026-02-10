extends CanvasLayer

## Menú de opciones durante el juego
## Se muestra al presionar ESC o hacer clic en el botón de menú

signal quit_to_login_requested

var is_menu_open: bool = false

@onready var menu_panel: Panel
@onready var menu_container: VBoxContainer

func _ready() -> void:
	# Crear UI del menú
	_create_menu_ui()
	
	# Ocultar por defecto
	visible = false
	
	print("✅ GameMenu inicializado")

func _input(event: InputEvent) -> void:
	# Abrir/cerrar menú con ESC
	if event.is_action_pressed("ui_cancel"):
		toggle_menu()

func _create_menu_ui() -> void:
	# Panel semitransparente de fondo
	var background = ColorRect.new()
	background.name = "Background"
	background.anchor_right = 1.0
	background.anchor_bottom = 1.0
	background.color = Color(0, 0, 0, 0.7)
	background.mouse_filter = Control.MOUSE_FILTER_STOP  # Bloquear clicks al juego
	add_child(background)
	
	# Panel del menú
	menu_panel = Panel.new()
	menu_panel.name = "MenuPanel"
	menu_panel.custom_minimum_size = Vector2(400, 500)
	menu_panel.anchor_left = 0.5
	menu_panel.anchor_top = 0.5
	menu_panel.anchor_right = 0.5
	menu_panel.anchor_bottom = 0.5
	menu_panel.offset_left = -200
	menu_panel.offset_top = -250
	menu_panel.offset_right = 200
	menu_panel.offset_bottom = 250
	add_child(menu_panel)
	
	# Contenedor del menú
	var margin = MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	menu_panel.add_child(margin)
	
	menu_container = VBoxContainer.new()
	menu_container.add_theme_constant_override("separation", 15)
	margin.add_child(menu_container)
	
	# Título
	var title = Label.new()
	title.text = "MENÚ"
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_container.add_child(title)
	
	# Spacer
	var spacer1 = Control.new()
	spacer1.custom_minimum_size = Vector2(0, 20)
	menu_container.add_child(spacer1)
	
	# Botón: Continuar
	var continue_button = Button.new()
	continue_button.text = "Continuar"
	continue_button.custom_minimum_size = Vector2(0, 50)
	continue_button.add_theme_font_size_override("font_size", 18)
	continue_button.pressed.connect(_on_continue_pressed)
	menu_container.add_child(continue_button)
	
	# Botón: Opciones (placeholder para futuras opciones)
	var options_button = Button.new()
	options_button.text = "Opciones"
	options_button.custom_minimum_size = Vector2(0, 50)
	options_button.add_theme_font_size_override("font_size", 18)
	options_button.pressed.connect(_on_options_pressed)
	options_button.disabled = true  # Deshabilitado por ahora
	menu_container.add_child(options_button)
	
	# Spacer
	var spacer2 = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 20)
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_container.add_child(spacer2)
	
	# Separador
	var separator = HSeparator.new()
	menu_container.add_child(separator)
	
	# Spacer pequeño
	var spacer3 = Control.new()
	spacer3.custom_minimum_size = Vector2(0, 10)
	menu_container.add_child(spacer3)
	
	# Botón: Salir de la Partida
	var quit_button = Button.new()
	quit_button.text = "Salir de la Partida"
	quit_button.custom_minimum_size = Vector2(0, 50)
	quit_button.add_theme_font_size_override("font_size", 18)
	quit_button.add_theme_color_override("font_color", Color(1, 0.3, 0.3))  # Rojo
	quit_button.pressed.connect(_on_quit_pressed)
	menu_container.add_child(quit_button)

func toggle_menu() -> void:
	is_menu_open = !is_menu_open
	visible = is_menu_open
	
	# Pausar el juego cuando el menú está abierto
	get_tree().paused = is_menu_open
	
	if is_menu_open:
		print("📋 Menú abierto")
	else:
		print("📋 Menú cerrado")

func open_menu() -> void:
	if not is_menu_open:
		toggle_menu()

func close_menu() -> void:
	if is_menu_open:
		toggle_menu()

func _on_continue_pressed() -> void:
	print("▶️ Continuar juego")
	close_menu()

func _on_options_pressed() -> void:
	print("⚙️ Opciones (placeholder)")
	# TODO: Implementar pantalla de opciones
	# Podría incluir:
	# - Volumen de música/efectos
	# - Teclas de control
	# - Calidad gráfica
	# - etc.

func _on_quit_pressed() -> void:
	print("🚪 Salir de la partida solicitado")
	
	# Mostrar confirmación
	_show_quit_confirmation()

func _show_quit_confirmation() -> void:
	# Crear diálogo de confirmación
	var dialog = AcceptDialog.new()
	dialog.dialog_text = "¿Estás seguro de que quieres salir de la partida?"
	dialog.ok_button_text = "Sí, salir"
	dialog.title = "Confirmar salida"
	
	# Añadir botón de cancelar
	dialog.add_cancel_button("Cancelar")
	
	# Conectar señal de confirmación
	dialog.confirmed.connect(_on_quit_confirmed)
	
	# Añadir al árbol y mostrar
	add_child(dialog)
	dialog.popup_centered()

func _on_quit_confirmed() -> void:
	print("✅ Salida confirmada")
	
	# Despausar antes de cambiar de escena
	get_tree().paused = false
	
	# Emitir señal para que Game.gd maneje el cierre de sesión
	emit_signal("quit_to_login_requested")