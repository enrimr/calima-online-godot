extends Control

## Login Screen - Sistema de autenticación y selección de personajes
## Portado desde calima-online-client/js/ui/LoginScreen.js

signal login_complete(online: bool, user_data: Dictionary, character_data: Dictionary)

enum Screen {
	HOME,
	LOGIN,
	REGISTER,
	CHARACTERS,
	CREATE_CHARACTER
}

var current_screen: Screen = Screen.HOME
var user_data: Dictionary = {}
var characters: Array = []
var max_characters: int = 5

# Character creation data
var creation_data: Dictionary = {
	"name": "",
	"class": "",
	"race": "",
	"tunic_color": "",
	"skin_color": "",
	"hair_color": "",
	"hair_style": ""
}

func _ready() -> void:
	# Configurar para ocupar toda la pantalla
	anchor_right = 1.0
	anchor_bottom = 1.0
	
	# Aplicar tema personalizado
	theme = GameTheme.create_main_theme()
	
	# Crear UI
	_create_ui()
	# Agrandar textos y botones en el móvil (el diseño es de 1280x832)
	_apply_ui_scale()
	get_viewport().size_changed.connect(_apply_ui_scale)
	
	# Verificar si hay sesión activa (volviendo del juego)
	await _check_returning_from_game()
	
	# Si no hay sesión activa, mostrar pantalla de inicio
	if user_data.is_empty():
		show_screen(Screen.HOME)
	
	print("✅ LoginScreen inicializado")

func _check_returning_from_game() -> void:
	# Intentar restaurar sesión si existe
	var session_manager = get_node_or_null("/root/SessionManager")
	if not session_manager:
		return
	
	# Si hay una sesión válida guardada
	if session_manager.has_valid_session():
		var session = session_manager.get_session_data()
		var saved_token = session.get("token", "")
		
		# IMPORTANTE: Configurar el token en ApiClient para que las peticiones funcionen
		var api_client = get_node_or_null("/root/ApiClient")
		if api_client and not saved_token.is_empty():
			api_client.set_token(saved_token)
			print("🔑 Token restaurado en ApiClient")
		
		# Restaurar datos de usuario
		user_data = {
			"username": session.get("username", ""),
			"id": session.get("user_id", ""),
			"role": "user"
		}
		
		print("🔄 Sesión detectada, cargando personajes para: %s" % user_data.username)
		
		# Cargar personajes
		await _load_characters_from_server()
		
		# Mostrar selección de personajes directamente
		show_screen(Screen.CHARACTERS)

## Tamaño de referencia del contenido (panel + título) en píxeles de diseño
const CONTENT_BASE := Vector2(700, 700)
const UIScale = preload("res://scripts/ui/UIScale.gd")
var _base_theme: Theme
var login_scale := 1.0

## Escala de la pantalla de login: la de UIScale, limitada para que el contenido quepa
static func compute_login_scale(vp: Vector2, ui_factor: float) -> float:
	var fit := minf(vp.x / CONTENT_BASE.x, vp.y / CONTENT_BASE.y)
	return clampf(minf(ui_factor, fit), 1.0, UIScale.MAX_SCALE)

## Escala fuentes, tamaños mínimos y márgenes de toda la UI (texto nítido, sin transformar)
func _apply_ui_scale() -> void:
	var vp := get_viewport_rect().size
	var f := compute_login_scale(vp, UIScale.factor(vp))
	if is_equal_approx(f, login_scale) and _base_theme:
		return
	login_scale = f
	if not _base_theme:
		_base_theme = theme
	theme = _scaled_theme(_base_theme, f)
	_scale_node(self, f)

static func _scaled_theme(base: Theme, f: float) -> Theme:
	var t: Theme = base.duplicate(true)
	if t.default_font_size > 0:
		t.default_font_size = int(round(t.default_font_size * f))
	for type in t.get_font_size_type_list():
		for n in t.get_font_size_list(type):
			t.set_font_size(n, type, int(round(t.get_font_size(n, type) * f)))
	for type in t.get_stylebox_type_list():
		for n in t.get_stylebox_list(type):
			var sb := t.get_stylebox(n, type)
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				if sb.get_content_margin(side) > 0:
					sb.set_content_margin(side, sb.get_content_margin(side) * f)
			if sb is StyleBoxFlat:
				for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
					sb.set_border_width(side, int(round(sb.get_border_width(side) * f)))
				for c in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
					sb.set_corner_radius(c, int(round(sb.get_corner_radius(c) * f)))
	return t

## Guarda los valores base en metadatos para poder reescalar al rotar la pantalla
static func _scale_node(node: Node, f: float) -> void:
	if node is Control:
		var c := node as Control
		if not c.has_meta("base_min_size"):
			c.set_meta("base_min_size", c.custom_minimum_size)
		c.custom_minimum_size = c.get_meta("base_min_size") * f
		for item in ["font_size", "outline_size", "shadow_offset_x", "shadow_offset_y",
				"margin_left", "margin_top", "margin_right", "margin_bottom", "separation",
				"h_separation", "v_separation"]:
			var is_font: bool = item == "font_size"
			var has: bool = c.has_theme_font_size_override(item) if is_font else c.has_theme_constant_override(item)
			if not has:
				continue
			var key: String = "base_" + item
			if not c.has_meta(key):
				c.set_meta(key, c.get_theme_font_size(item) if is_font else c.get_theme_constant(item))
			var v: int = int(round(float(c.get_meta(key)) * f))
			if is_font:
				c.add_theme_font_size_override(item, v)
			else:
				c.add_theme_constant_override(item, v)
	for child in node.get_children():
		_scale_node(child, f)

func _create_ui() -> void:
	# Crear fondo con gradiente
	var bg = ColorRect.new()
	bg.name = "Background"
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	
	# Gradiente tipo fantasía/RPG
	var gradient = Gradient.new()
	gradient.add_point(0.0, Color("0f0e17"))  # Negro azulado oscuro arriba
	gradient.add_point(0.5, Color("1a1a2e"))  # Azul oscuro medio
	gradient.add_point(1.0, Color("16213e"))  # Azul medio abajo
	
	var gradient_texture = GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0.5, 0)
	gradient_texture.fill_to = Vector2(0.5, 1)
	
	# ColorRect no usa texture_mode, usar TextureRect si se necesita
	# Por ahora, usar solo el color del gradiente convertido a color sólido
	bg.color = Color("16213e")  # Color base del tema
	add_child(bg)
	
	# Añadir efecto de estrellas/partículas en el fondo
	_add_background_particles(bg)
	
	# Crear contenedor principal
	var main_container = MarginContainer.new()
	main_container.name = "MainContainer"
	main_container.anchor_right = 1.0
	main_container.anchor_bottom = 1.0
	main_container.add_theme_constant_override("margin_left", 50)
	main_container.add_theme_constant_override("margin_top", 50)
	main_container.add_theme_constant_override("margin_right", 50)
	main_container.add_theme_constant_override("margin_bottom", 50)
	add_child(main_container)
	
	# Crear VBox para contenido
	var vbox = VBoxContainer.new()
	vbox.name = "VBox"
	main_container.add_child(vbox)
	
	# Logo/Título con efecto de sombra
	var title = Label.new()
	title.name = "Title"
	title.text = "CALIMA ONLINE"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_outline_color", Color("d4af37"))  # Dorado
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Animar título
	_animate_title(title)
	
	# Descripción con estilo mejorado
	var description = Label.new()
	description.name = "Description"
	description.text = "Explore a fantastic world inspired by the Canary Islands"
	description.add_theme_font_size_override("font_size", 20)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.modulate = Color("d4af37")  # Dorado
	vbox.add_child(description)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 50)
	vbox.add_child(spacer)
	
	# Panel principal (se cambiará según la pantalla)
	var panel_container = PanelContainer.new()
	panel_container.name = "PanelContainer"
	panel_container.custom_minimum_size = Vector2(600, 400)
	panel_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(panel_container)
	
	# Contenedor de paneles
	var panels_vbox = VBoxContainer.new()
	panels_vbox.name = "PanelsVBox"
	panel_container.add_child(panels_vbox)
	
	# Crear paneles de cada pantalla
	_create_home_panel(panels_vbox)
	_create_login_panel(panels_vbox)
	_create_register_panel(panels_vbox)
	_create_characters_panel(panels_vbox)
	_create_character_creation_panel(panels_vbox)
	
	# Indicador de estado del servidor (como en el web)
	_create_server_status(vbox)

# ==================== ESTADO DEL SERVIDOR ====================

const SERVER_STATUS_INTERVAL := 30.0
var server_status_dot: Label = null
var server_status_label: Label = null
var server_online: bool = false
var _status_http: HTTPRequest = null
var _branding_http: HTTPRequest = null
var game_name := "Calima Online"

func _create_server_status(parent: VBoxContainer) -> void:
	var row = HBoxContainer.new()
	row.name = "ServerStatus"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	server_status_dot = Label.new()
	server_status_dot.name = "StatusDot"
	server_status_dot.text = "●"
	server_status_dot.add_theme_font_size_override("font_size", 18)
	server_status_dot.modulate = Color("9ca3af")
	row.add_child(server_status_dot)
	server_status_label = Label.new()
	server_status_label.name = "StatusText"
	server_status_label.text = "Comprobando servidor..."
	server_status_label.add_theme_font_size_override("font_size", 16)
	row.add_child(server_status_label)
	
	_status_http = HTTPRequest.new()
	_status_http.timeout = 8.0
	add_child(_status_http)
	_status_http.request_completed.connect(_on_server_status_response)
	var timer = Timer.new()
	timer.wait_time = SERVER_STATUS_INTERVAL
	timer.autostart = true
	timer.timeout.connect(_check_server_status)
	add_child(timer)
	_check_server_status.call_deferred()
	_load_branding.call_deferred()

## Nombre del juego configurable en el servidor (GAME_NAME → GET /api/content/version)
func _load_branding() -> void:
	_branding_http = HTTPRequest.new()
	_branding_http.timeout = 8.0
	add_child(_branding_http)
	_branding_http.request_completed.connect(_on_branding_response)
	var api = get_node_or_null("/root/ApiClient")
	var base_url: String = api.get_base_url() if api else "http://localhost:3000/api"
	_branding_http.request(ServerStatus.content_version_url(base_url))

func _on_branding_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		return
	var name_from_server := ServerStatus.parse_game_name(code, body.get_string_from_utf8())
	if name_from_server.is_empty():
		return
	game_name = name_from_server
	DisplayServer.window_set_title(game_name)
	var title := find_child("BrandTitle", true, false) as Label
	if title:
		title.text = "Welcome to %s" % game_name

func _check_server_status() -> void:
	if not _status_http or _status_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var api = get_node_or_null("/root/ApiClient")
	var base_url: String = api.get_base_url() if api else "http://localhost:3000/api"
	if _status_http.request(ServerStatus.health_url(base_url)) != OK:
		_set_server_status(false, -1)

func _on_server_status_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_server_status(false, -1)
		return
	var status := ServerStatus.parse_health(code, body.get_string_from_utf8())
	_set_server_status(status.online, status.players)

func _set_server_status(online: bool, players: int) -> void:
	server_online = online
	if server_status_dot:
		server_status_dot.modulate = Color("10b981") if online else Color("ef4444")
	if server_status_label:
		server_status_label.text = ServerStatus.status_text(online, players)

func _create_home_panel(parent: VBoxContainer) -> void:
	var panel = VBoxContainer.new()
	panel.name = "HomePanel"
	panel.visible = false
	parent.add_child(panel)
	
	# Título
	var title = Label.new()
	title.name = "BrandTitle"
	title.text = "Welcome to %s" % game_name
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	panel.add_child(spacer)
	
	# Botón Jugar Local
	var local_button = Button.new()
	local_button.name = "PlayLocalButton"
	local_button.text = "Play in Local Mode"
	local_button.custom_minimum_size = Vector2(400, 60)
	local_button.add_theme_font_size_override("font_size", 20)
	local_button.pressed.connect(_on_play_local_pressed)
	panel.add_child(local_button)
	
	# Spacer
	var spacer2 = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 20)
	panel.add_child(spacer2)
	
	# Botón Jugar Online
	var online_button = Button.new()
	online_button.name = "PlayOnlineButton"
	online_button.text = "Play in Multiplayer Mode"
	online_button.custom_minimum_size = Vector2(400, 60)
	online_button.add_theme_font_size_override("font_size", 20)
	online_button.pressed.connect(_on_play_online_pressed)
	panel.add_child(online_button)
	
	# Centrar botones
	local_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	online_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _create_login_panel(parent: VBoxContainer) -> void:
	var panel = VBoxContainer.new()
	panel.name = "LoginPanel"
	panel.visible = false
	parent.add_child(panel)
	
	# Título
	var title = Label.new()
	title.text = "Log In"
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	panel.add_child(spacer)
	
	# Campo usuario
	var username_label = Label.new()
	username_label.text = "Username:"
	panel.add_child(username_label)
	
	var username_input = LineEdit.new()
	username_input.name = "UsernameInput"
	username_input.placeholder_text = "Enter your username"
	username_input.custom_minimum_size = Vector2(400, 40)
	panel.add_child(username_input)
	
	# Campo contraseña
	var password_label = Label.new()
	password_label.text = "Password:"
	panel.add_child(password_label)
	
	var password_input = LineEdit.new()
	password_input.name = "PasswordInput"
	password_input.placeholder_text = "Enter your password"
	password_input.secret = true
	password_input.custom_minimum_size = Vector2(400, 40)
	panel.add_child(password_input)
	
	# Spacer
	var spacer2 = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 20)
	panel.add_child(spacer2)
	
	# Botón login
	var login_button = Button.new()
	login_button.name = "LoginButton"
	login_button.text = "Log In"
	login_button.custom_minimum_size = Vector2(200, 50)
	login_button.pressed.connect(_on_login_pressed)
	panel.add_child(login_button)
	
	# Link a registro
	var register_link = LinkButton.new()
	register_link.text = "Don't have an account? Register here"
	register_link.pressed.connect(func(): show_screen(Screen.REGISTER))
	panel.add_child(register_link)
	
	# Botón volver
	var back_button = Button.new()
	back_button.text = "← Back"
	back_button.custom_minimum_size = Vector2(100, 40)
	back_button.pressed.connect(func(): show_screen(Screen.HOME))
	panel.add_child(back_button)

func _create_register_panel(parent: VBoxContainer) -> void:
	var panel = VBoxContainer.new()
	panel.name = "RegisterPanel"
	panel.visible = false
	parent.add_child(panel)
	
	# Título
	var title = Label.new()
	title.text = "Create Account"
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	
	# Campo usuario
	var username_label = Label.new()
	username_label.text = "Username:"
	panel.add_child(username_label)
	
	var username_input = LineEdit.new()
	username_input.name = "UsernameInput"
	username_input.placeholder_text = "Choose a username"
	username_input.custom_minimum_size = Vector2(400, 40)
	panel.add_child(username_input)
	
	# Campo email
	var email_label = Label.new()
	email_label.text = "Email:"
	panel.add_child(email_label)
	
	var email_input = LineEdit.new()
	email_input.name = "EmailInput"
	email_input.placeholder_text = "your@email.com"
	email_input.custom_minimum_size = Vector2(400, 40)
	panel.add_child(email_input)
	
	# Campo contraseña
	var password_label = Label.new()
	password_label.text = "Password:"
	panel.add_child(password_label)
	
	var password_input = LineEdit.new()
	password_input.name = "PasswordInput"
	password_input.placeholder_text = "Choose a password"
	password_input.secret = true
	password_input.custom_minimum_size = Vector2(400, 40)
	panel.add_child(password_input)
	
	# Botón registro
	var register_button = Button.new()
	register_button.name = "RegisterButton"
	register_button.text = "Create Account"
	register_button.custom_minimum_size = Vector2(200, 50)
	register_button.pressed.connect(_on_register_pressed)
	panel.add_child(register_button)
	
	# Link a login
	var login_link = LinkButton.new()
	login_link.text = "Already have an account? Log in here"
	login_link.pressed.connect(func(): show_screen(Screen.LOGIN))
	panel.add_child(login_link)
	
	# Botón volver
	var back_button = Button.new()
	back_button.text = "← Back"
	back_button.pressed.connect(func(): show_screen(Screen.HOME))
	panel.add_child(back_button)

func _create_characters_panel(parent: VBoxContainer) -> void:
	var panel = VBoxContainer.new()
	panel.name = "CharactersPanel"
	panel.visible = false
	parent.add_child(panel)
	
	# Título
	var title = Label.new()
	title.text = "Select Your Character"
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	
	# Grid de personajes
	var characters_grid = GridContainer.new()
	characters_grid.name = "CharactersGrid"
	characters_grid.columns = 3
	characters_grid.add_theme_constant_override("h_separation", 20)
	characters_grid.add_theme_constant_override("v_separation", 20)
	panel.add_child(characters_grid)
	
	# Botón logout
	var logout_button = Button.new()
	logout_button.text = "Log Out"
	logout_button.pressed.connect(_on_logout_pressed)
	panel.add_child(logout_button)

func _create_character_creation_panel(parent: VBoxContainer) -> void:
	var panel = ScrollContainer.new()
	panel.name = "CreateCharacterPanel"
	panel.visible = false
	panel.custom_minimum_size = Vector2(600, 500)
	parent.add_child(panel)
	
	var vbox = VBoxContainer.new()
	panel.add_child(vbox)
	
	# Título
	var title = Label.new()
	title.text = "Crear personaje"
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Nombre
	var name_label = Label.new()
	name_label.text = "Nombre del personaje:"
	vbox.add_child(name_label)
	
	var name_input = LineEdit.new()
	name_input.name = "NameInput"
	name_input.placeholder_text = "3-20 caracteres"
	name_input.max_length = 20
	name_input.text_changed.connect(func(new_text): creation_data.name = new_text)
	vbox.add_child(name_input)
	
	# Vista previa
	var preview_label = Label.new()
	preview_label.text = "Vista previa:"
	vbox.add_child(preview_label)
	
	var preview = ColorRect.new()
	preview.name = "CharacterPreview"
	preview.custom_minimum_size = Vector2(100, 100)
	preview.color = Color(0.2, 0.2, 0.3)
	vbox.add_child(preview)
	
	# Clase
	_add_class_selection(vbox)
	
	# Raza
	_add_race_selection(vbox)
	
	# Colores
	_add_color_selection(vbox)
	
	# Botones
	var buttons_hbox = HBoxContainer.new()
	vbox.add_child(buttons_hbox)
	
	var back_button = Button.new()
	back_button.text = "← Volver"
	back_button.pressed.connect(func(): show_screen(Screen.CHARACTERS))
	buttons_hbox.add_child(back_button)
	
	var error_label = Label.new()
	error_label.name = "CreateCharacterError"
	error_label.visible = false
	error_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
	vbox.add_child(error_label)
	vbox.move_child(error_label, buttons_hbox.get_index())
	
	var create_button = Button.new()
	create_button.name = "CreateButton"
	create_button.text = "Crear personaje"
	create_button.pressed.connect(_on_create_character_pressed)
	buttons_hbox.add_child(create_button)

func _add_class_selection(parent: VBoxContainer) -> void:
	var label = Label.new()
	label.text = "Profesión:"
	parent.add_child(label)
	
	var grid = GridContainer.new()
	grid.name = "ClassesGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	
	for class_key in CharacterCustomization.CLASSES.keys():
		var class_data = CharacterCustomization.CLASSES[class_key]
		var button = Button.new()
		button.text = str(class_data.name)
		button.custom_minimum_size = Vector2(150, 50)
		button.toggle_mode = true
		button.pressed.connect(func(): _select_class(class_data.id, button))
		grid.add_child(button)

func _add_race_selection(parent: VBoxContainer) -> void:
	var label = Label.new()
	label.text = "Raza:"
	parent.add_child(label)
	
	var grid = GridContainer.new()
	grid.name = "RacesGrid"
	grid.columns = 3
	parent.add_child(grid)
	
	for race_key in CharacterCustomization.RACES.keys():
		var race_data = CharacterCustomization.RACES[race_key]
		var button = Button.new()
		button.text = str(race_data.name)
		button.custom_minimum_size = Vector2(150, 50)
		button.toggle_mode = true
		button.pressed.connect(func(): _select_race(race_data.id, button))
		grid.add_child(button)

func _add_color_selection(parent: VBoxContainer) -> void:
	# Túnica
	var tunic_label = Label.new()
	tunic_label.text = "Tunic Color:"
	parent.add_child(tunic_label)
	
	var tunic_grid = GridContainer.new()
	tunic_grid.name = "TunicColorsGrid"
	tunic_grid.columns = 5
	parent.add_child(tunic_grid)
	
	for color_key in CharacterCustomization.TUNIC_COLORS.keys():
		var color_data = CharacterCustomization.TUNIC_COLORS[color_key]
		var button = ColorRect.new()
		button.custom_minimum_size = Vector2(40, 40)
		button.color = Color(color_data.hex)
		tunic_grid.add_child(button)
		
		# Hacer clickeable con Control wrapper
		var wrapper = Control.new()
		wrapper.custom_minimum_size = Vector2(40, 40)
		wrapper.mouse_filter = Control.MOUSE_FILTER_PASS
		wrapper.gui_input.connect(func(event): 
			if event is InputEventMouseButton and event.pressed:
				_select_tunic_color(color_data.id)
		)
		button.add_child(wrapper)
	
	# Piel
	var skin_label = Label.new()
	skin_label.text = "Skin Color:"
	parent.add_child(skin_label)
	
	var skin_grid = GridContainer.new()
	skin_grid.name = "SkinColorsGrid"
	skin_grid.columns = 5
	parent.add_child(skin_grid)
	
	for color_key in CharacterCustomization.SKIN_COLORS.keys():
		var color_data = CharacterCustomization.SKIN_COLORS[color_key]
		var button = ColorRect.new()
		button.custom_minimum_size = Vector2(40, 40)
		button.color = Color(color_data.hex)
		skin_grid.add_child(button)
		
		var wrapper = Control.new()
		wrapper.custom_minimum_size = Vector2(40, 40)
		wrapper.mouse_filter = Control.MOUSE_FILTER_PASS
		wrapper.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed:
				_select_skin_color(color_data.id)
		)
		button.add_child(wrapper)

func show_screen(screen: Screen) -> void:
	current_screen = screen
	
	# Ocultar todos los paneles
	var panels_vbox = get_node_or_null("MainContainer/VBox/PanelContainer/PanelsVBox")
	if not panels_vbox:
		return
	
	for child in panels_vbox.get_children():
		child.visible = false
	
	# Mostrar panel correspondiente
	match screen:
		Screen.HOME:
			panels_vbox.get_node("HomePanel").visible = true
		Screen.LOGIN:
			panels_vbox.get_node("LoginPanel").visible = true
		Screen.REGISTER:
			panels_vbox.get_node("RegisterPanel").visible = true
		Screen.CHARACTERS:
			panels_vbox.get_node("CharactersPanel").visible = true
			_refresh_characters_list()
		Screen.CREATE_CHARACTER:
			panels_vbox.get_node("CreateCharacterPanel").visible = true
			_reset_creation_data()
	_scale_node(self, login_scale)

func _on_play_local_pressed() -> void:
	print("🎮 Starting local game")
	_start_game(false, {}, {})

func _on_play_online_pressed() -> void:
	if user_data.is_empty():
		show_screen(Screen.LOGIN)
	else:
		show_screen(Screen.CHARACTERS)

func _on_login_pressed() -> void:
	var username_input = get_node("MainContainer/VBox/PanelContainer/PanelsVBox/LoginPanel/UsernameInput")
	var password_input = get_node("MainContainer/VBox/PanelContainer/PanelsVBox/LoginPanel/PasswordInput")
	
	var username = username_input.text.strip_edges()
	var password = password_input.text
	
	if username.is_empty() or password.is_empty():
		print("❌ Username and password required")
		return
	
	print("🔐 Logging in: %s" % username)
	
	# Llamar al servidor real
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.login(username, password)
	
	if response.get("success", false):
		# Login exitoso
		user_data = {
			"username": response.data.get("username", username),
			"id": response.data.get("userId", ""),
			"role": response.data.get("role", "user")
		}
		
		# Guardar sesión para auto-login futuro
		var session_manager = get_node_or_null("/root/SessionManager")
		if session_manager:
			var api_client_node = get_node("/root/ApiClient")
			var token = api_client_node.get_token()  # Obtener token del ApiClient
			print("🔍 DEBUG: Token obtenido: %s" % ("EXISTE" if not token.is_empty() else "VACÍO"))
			
			if not token.is_empty():
				var save_result = session_manager.save_session(user_data.id, token, user_data.username)
				print("💾 Sesión guardada: %s" % ("ÉXITO" if save_result else "FALLO"))
			else:
				print("⚠️ Token vacío, no se puede guardar sesión")
		else:
			print("⚠️ SessionManager no encontrado")
		
		print("✅ Logged in as: %s" % user_data.username)
		
		# Cargar personajes del servidor
		await _load_characters_from_server()
		
		show_screen(Screen.CHARACTERS)
	else:
		print("❌ Login failed: %s" % response.get("message", "Unknown error"))
		# TODO: Mostrar mensaje de error en UI

func _on_register_pressed() -> void:
	var username_input = get_node("MainContainer/VBox/PanelContainer/PanelsVBox/RegisterPanel/UsernameInput")
	var email_input = get_node("MainContainer/VBox/PanelContainer/PanelsVBox/RegisterPanel/EmailInput")
	var password_input = get_node("MainContainer/VBox/PanelContainer/PanelsVBox/RegisterPanel/PasswordInput")
	
	var username = username_input.text.strip_edges()
	var email = email_input.text.strip_edges()
	var password = password_input.text
	
	if username.is_empty() or email.is_empty() or password.is_empty():
		print("❌ All fields required")
		return
	
	print("📝 Registering user: %s" % username)
	
	# Llamar al servidor real
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.register(username, email, password)
	
	if response.get("success", false):
		print("✅ Account created successfully")
		# Auto-login after register
		user_data = {
			"username": username,
			"id": response.data.get("userId", ""),
			"role": "user"
		}
		
		# Guardar sesión para auto-login futuro
		var session_manager = get_node_or_null("/root/SessionManager")
		if session_manager:
			var api_client_node = get_node("/root/ApiClient")
			var token = api_client_node.get_token()  # Obtener token del ApiClient
			print("🔍 DEBUG: Token obtenido en registro: %s" % ("EXISTE" if not token.is_empty() else "VACÍO"))
			
			if not token.is_empty():
				var save_result = session_manager.save_session(user_data.id, token, user_data.username)
				print("💾 Sesión guardada: %s" % ("ÉXITO" if save_result else "FALLO"))
			else:
				print("⚠️ Token vacío, no se puede guardar sesión")
		
		await _load_characters_from_server()
		show_screen(Screen.CHARACTERS)
	else:
		print("❌ Register failed: %s" % response.get("message", "Unknown error"))

func _on_logout_pressed() -> void:
	# Limpiar sesión guardada
	var session_manager = get_node_or_null("/root/SessionManager")
	if session_manager:
		session_manager.clear_session()
		print("🗑️ Sesión eliminada")
	
	user_data.clear()
	characters.clear()
	show_screen(Screen.HOME)

func _refresh_characters_list() -> void:
	var grid = get_node_or_null("MainContainer/VBox/PanelContainer/PanelsVBox/CharactersPanel/CharactersGrid")
	if not grid:
		return
	
	# Limpiar grid
	for child in grid.get_children():
		child.queue_free()
	
	# Añadir personajes existentes
	for i in range(characters.size()):
		var char = characters[i]
		_add_character_slot(grid, char, i)
	
	# Añadir botón crear si hay espacio
	if characters.size() < max_characters:
		_add_create_slot(grid)
	
	# Añadir slots vacíos
	for i in range(characters.size() + 1, max_characters):
		_add_empty_slot(grid)
	_scale_node(grid, login_scale)

func _add_character_slot(parent: GridContainer, char: Dictionary, index: int) -> void:
	var slot = PanelContainer.new()
	slot.custom_minimum_size = Vector2(180, 200)
	parent.add_child(slot)
	
	var vbox = VBoxContainer.new()
	slot.add_child(vbox)
	
	# Nombre
	var name_label = Label.new()
	name_label.text = char.name
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)
	
	# Clase y raza
	var info_label = Label.new()
	info_label.text = "%s - %s" % [char.get("class", "Warrior"), char.get("race", "Human")]
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(info_label)
	
	# Nivel
	var level_label = Label.new()
	level_label.text = "Level %d" % char.get("level", 1)
	vbox.add_child(level_label)
	
	# Botón jugar
	var play_button = Button.new()
	play_button.text = "Play"
	play_button.pressed.connect(func(): _play_with_character(index))
	vbox.add_child(play_button)
	
	# Botón eliminar
	var delete_button = Button.new()
	delete_button.text = "Delete"
	delete_button.pressed.connect(func(): _delete_character(index))
	vbox.add_child(delete_button)

func _add_create_slot(parent: GridContainer) -> void:
	var slot = Button.new()
	slot.text = "+ Create New\nCharacter"
	slot.custom_minimum_size = Vector2(180, 200)
	slot.pressed.connect(func(): show_screen(Screen.CREATE_CHARACTER))
	parent.add_child(slot)

func _add_empty_slot(parent: GridContainer) -> void:
	var slot = PanelContainer.new()
	slot.custom_minimum_size = Vector2(180, 200)
	parent.add_child(slot)
	
	var label = Label.new()
	label.text = "Empty Slot"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color(0.5, 0.5, 0.5)
	slot.add_child(label)

func _select_class(class_id: String, button: Button) -> void:
	creation_data.class = class_id
	# Deseleccionar otros
	var grid = button.get_parent()
	for child in grid.get_children():
		if child is Button and child != button:
			child.button_pressed = false
	print("Selected class: %s" % class_id)

func _select_race(race_id: String, button: Button) -> void:
	creation_data.race = race_id
	var grid = button.get_parent()
	for child in grid.get_children():
		if child is Button and child != button:
			child.button_pressed = false
	print("Selected race: %s" % race_id)

func _select_tunic_color(color_id: String) -> void:
	creation_data.tunic_color = color_id
	print("Selected tunic color: %s" % color_id)

func _select_skin_color(color_id: String) -> void:
	creation_data.skin_color = color_id
	print("Selected skin color: %s" % color_id)

func _reset_creation_data() -> void:
	creation_data = {
		"name": "",
		"class": "",
		"race": "",
		"tunic_color": "",
		"skin_color": "",
		"hair_color": "brown",
		"hair_style": "short"
	}

func _on_create_character_pressed() -> void:
	# Validar (mismos mensajes que el front web)
	var validation_error := ""
	var char_name: String = creation_data.name.strip_edges()
	creation_data.name = char_name
	if char_name.length() < 3 or char_name.length() > 20:
		validation_error = "El nombre debe tener entre 3 y 20 caracteres"
	elif creation_data.class.is_empty():
		validation_error = "Debes seleccionar una profesión"
	elif creation_data.race.is_empty():
		validation_error = "Debes seleccionar una raza"
	elif creation_data.tunic_color.is_empty():
		validation_error = "Debes seleccionar un color de túnica"
	elif creation_data.skin_color.is_empty():
		validation_error = "Debes seleccionar un color de piel"
	if validation_error != "":
		_show_creation_error(validation_error)
		return
	_show_creation_error("")
	
	print("🎨 Creating character: %s" % creation_data.name)
	
	# Crear personaje en el servidor
	var success = await _create_character_on_server()
	
	if success:
		# Recargar personajes del servidor
		await _load_characters_from_server()
		show_screen(Screen.CHARACTERS)
	else:
		_show_creation_error(_last_creation_error if _last_creation_error != "" else "No se pudo crear el personaje")

func _play_with_character(index: int) -> void:
	if index < 0 or index >= characters.size():
		return
	
	var character = characters[index]
	var character_id = str(character.get("id", character.get("_id", "")))
	
	print("🎮 Playing with character: %s" % character.name)
	
	# Seleccionar personaje en el servidor
	if not character_id.is_empty():
		await _select_character_on_server(character_id)
	
	_start_game(true, user_data, character)

func _start_game(online: bool, user: Dictionary, character: Dictionary) -> void:
	# Guardar datos en GameState
	var game_state = get_node("/root/GameState")
	if game_state:
		game_state.is_online = online
		game_state.online_user = user
		
		# Guardar datos del personaje para aplicarlos cuando se cree el jugador
		if not character.is_empty():
			# Convertir apariencia del servidor a formato utilizable
			var appearance_data = character.get("appearance", {})
			var tunic_id = appearance_data.get("body", 2)
			var skin_id = appearance_data.get("head", 1)
			
			# Convertir IDs a nombres de color
			var tunic_color_name = _get_tunic_color_from_id(tunic_id)
			var skin_color_name = _get_skin_color_from_id(skin_id)
			
			# Convertir nombres a Color de Godot
			var tunic_color = _color_name_to_godot_color(tunic_color_name, true)
			var skin_color = _color_name_to_godot_color(skin_color_name, false)
			
			# Guardar datos del personaje en GameState
			game_state.pending_character_data = {
				"name": character.name,
				"class": character.get("class", ""),
				"race": character.get("race", "human"),  # Asegurar que hay raza
				"level": character.get("level", 1),
				"tunic_color": tunic_color,
				"skin_color": skin_color,
				"appearance": appearance_data,
				"id": str(character.get("id", character.get("_id", "")))
			}
			
			print("🎨 Colores convertidos - Túnica: %s (#%s), Piel: %s (#%s)" % [
				tunic_color_name, tunic_color.to_html(),
				skin_color_name, skin_color.to_html()
			])
	
	# Cargar escena del juego
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _delete_character(index: int) -> void:
	if index < 0 or index >= characters.size():
		return
	
	var character = characters[index]
	var character_id = character.get("id", "")
	
	if character_id.is_empty():
		print("❌ Character has no ID, cannot delete from server")
		characters.remove_at(index)
		_refresh_characters_list()
		return
	
	print("🗑️ Deleting character: %s" % character.name)
	
	# Eliminar del servidor
	var success = await _delete_character_from_server(character_id)
	
	if success:
		# Recargar personajes del servidor
		await _load_characters_from_server()
		_refresh_characters_list()
	else:
		print("❌ Failed to delete from server")

func _add_background_particles(parent: Node) -> void:
	# Crear sistema de partículas para efecto de estrellas
	var particles = CPUParticles2D.new()
	particles.name = "BackgroundParticles"
	particles.amount = 100
	particles.lifetime = 8.0
	particles.preprocess = 2.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(640, 50)  # Rectángulo en la parte superior
	particles.position = Vector2(640, 0)
	
	# Configuración de partículas (estrellas brillantes)
	particles.direction = Vector2(0, 1)
	particles.spread = 0
	particles.gravity = Vector2(0, 10)
	particles.initial_velocity_min = 5
	particles.initial_velocity_max = 15
	particles.scale_amount_min = 1
	particles.scale_amount_max = 3
	particles.color = Color(1, 1, 1, 0.6)
	
	parent.add_child(particles)

func _animate_title(title: Label) -> void:
	# Animación pulsante del título
	var tween = create_tween()
	tween.set_loops()
	tween.tween_property(title, "scale", Vector2(1.05, 1.05), 2.0)
	tween.tween_property(title, "scale", Vector2(1.0, 1.0), 2.0)
	
	# Animación de color dorado brillante
	var color_tween = create_tween()
	color_tween.set_loops()
	color_tween.tween_property(title, "modulate", Color(1.2, 1.1, 0.8), 1.5)
	color_tween.tween_property(title, "modulate", Color(1.0, 1.0, 1.0), 1.5)

# ==================== SERVER INTEGRATION ====================

func _load_characters_from_server() -> void:
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.get_characters()
	
	if response.get("success", false) and response.has("data"):
		characters.clear()
		for server_char in response.data:
			# Intentar obtener raza desde appearance primero, luego desde campo race
			var appearance_data = server_char.get("appearance", {})
			var character_race = CharacterCustomization.race_from_server(appearance_data.get("race", server_char.get("race", 1)))
			
			var local_char = {
				"id": server_char.get("_id", ""),
				"name": server_char.get("name", ""),
				"class": server_char.get("class", ""),
				"race": character_race,
				"level": server_char.get("stats", {}).get("level", 1),
				"appearance": appearance_data
			}
			characters.append(local_char)
			print("🧬 DEBUG: Personaje cargado: %s, Raza: %s" % [local_char.name, character_race])
		
		print("✅ Loaded %d characters from server" % characters.size())
	else:
		print("⚠️ Failed to load characters from server")

var _last_creation_error: String = ""

func _show_creation_error(text: String) -> void:
	var label: Label = find_child("CreateCharacterError", true, false)
	if label:
		label.text = text
		label.visible = text != ""

func _create_character_on_server() -> bool:
	var api_client = get_node("/root/ApiClient")
	
	# Mapear apariencia al formato del servidor
	var appearance = {
		"body": _get_tunic_color_id(creation_data.tunic_color),
		"head": _get_skin_color_id(creation_data.skin_color),
		"heading": 3,
		"race": CharacterCustomization.race_to_server(creation_data.race)  # El servidor guarda la raza como número (1-3)
	}
	
	print("🧬 DEBUG: Creando personaje con raza: %s" % creation_data.race)
	
	# Comprobar nombre libre antes de crear (igual que el front web)
	var name_check = await api_client.check_name_availability(creation_data.name.uri_encode())
	var available = name_check.get("available", name_check.get("data", {}).get("available", true) if name_check.get("data") is Dictionary else true)
	if name_check.get("success", false) and available == false:
		_last_creation_error = "El nombre ya está en uso"
		return false
	
	var response = await api_client.create_character(
		creation_data.name,
		CharacterCustomization.class_to_server(creation_data.class),
		appearance
	)
	
	if response.get("success", false):
		print("✅ Character created on server")
		return true
	else:
		_last_creation_error = str(response.get("message", "Error desconocido"))
		print("❌ Failed to create character: %s" % _last_creation_error)
		return false

func _delete_character_from_server(character_id: String) -> bool:
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.delete_character(character_id)
	
	if response.get("success", false):
		print("✅ Character deleted from server")
		return true
	else:
		print("❌ Failed to delete character: %s" % response.get("message", "Unknown error"))
		return false

func _select_character_on_server(character_id: String) -> bool:
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.select_character(character_id)
	
	if response.get("success", false):
		print("✅ Character selected on server")
		return true
	else:
		print("❌ Failed to select character: %s" % response.get("message", "Unknown error"))
		return false

# Mapeo de colores a IDs del servidor
func _get_tunic_color_id(color_name: String) -> int:
	var mapping = {"red": 1, "blue": 2, "green": 3, "yellow": 4, "purple": 5, 
				   "orange": 6, "pink": 7, "brown": 8, "black": 9, "white": 10}
	return mapping.get(color_name, 2)

func _get_skin_color_id(color_name: String) -> int:
	var mapping = {"light": 1, "medium": 2, "tan": 3, "dark": 4, "gray": 5, "green": 6}
	return mapping.get(color_name, 1)

# Mapeo inverso: IDs del servidor a nombres de color
func _get_tunic_color_from_id(id: int) -> String:
	var mapping = {1: "red", 2: "blue", 3: "green", 4: "yellow", 5: "purple",
				   6: "orange", 7: "pink", 8: "brown", 9: "black", 10: "white"}
	return mapping.get(id, "blue")

func _get_skin_color_from_id(id: int) -> String:
	var mapping = {1: "light", 2: "medium", 3: "tan", 4: "dark", 5: "gray", 6: "green"}
	return mapping.get(id, "light")

# Convierte nombres de color a Color de Godot
func _color_name_to_godot_color(color_name: String, is_tunic: bool) -> Color:
	if is_tunic:
		# Colores de túnica
		for color_key in CharacterCustomization.TUNIC_COLORS.keys():
			var color_data = CharacterCustomization.TUNIC_COLORS[color_key]
			if color_data.id == color_name:
				return Color(color_data.hex)
		return Color(CharacterCustomization.TUNIC_COLORS.BLUE.hex)
	else:
		# Colores de piel
		for color_key in CharacterCustomization.SKIN_COLORS.keys():
			var color_data = CharacterCustomization.SKIN_COLORS[color_key]
			if color_data.id == color_name:
				return Color(color_data.hex)
		return Color(CharacterCustomization.SKIN_COLORS.LIGHT.hex)
