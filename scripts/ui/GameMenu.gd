extends CanvasLayer

## Menú de opciones durante el juego
## Se muestra al presionar ESC o hacer clic en el botón de menú

signal quit_to_login_requested
signal faction_requested(faction_id: String)
## Opción del menú que resuelve el juego: minimap, spells, controls, manual, notify:<texto>
signal action_requested(action: String)

const UIScale = preload("res://scripts/ui/UIScale.gd")
const WebStyle = preload("res://scripts/ui/WebStyle.gd")
## Alto máximo del menú como fracción de la pantalla (contenido en vertical)
const MAX_HEIGHT_FRACTION := 0.6
const PANEL_SIZE := Vector2(400, 500)
var confirm_container: VBoxContainer
var options_container: VBoxContainer
var faction_container: VBoxContainer
var faction_label: Label
## Controles de Opciones por clave de Settings (sliders y casillas), para los tests
var option_controls: Dictionary = {}
## Botones del menú principal por id (continue, options, minimap, stats, spells, ...)
var menu_buttons: Dictionary = {}
var stats_container: VBoxContainer
var stats_label: Label

var is_menu_open: bool = false

@onready var menu_panel: Panel
@onready var menu_container: VBoxContainer

func _ready() -> void:
	# Crear UI del menú
	_create_menu_ui()
	_apply_web_style()
	
	# Ocultar por defecto
	visible = false
	get_viewport().size_changed.connect(_apply_scale)
	_apply_scale()
	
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
	
	# Opciones del menú web (index.html #mobileMenu) en dos columnas para que quepan
	var grid = GridContainer.new()
	grid.name = "MenuGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	menu_container.add_child(grid)
	_menu_button(grid, "Continuar", "continue", _on_continue_pressed)
	_menu_button(grid, "Opciones", "options", _on_options_pressed)
	if not manual_url().is_empty():
		_menu_button(grid, "Manual del Juego", "manual", func(): _request("manual"))
	_menu_button(grid, "Minimapa", "minimap", func(): _request("minimap"))
	_menu_button(grid, "Estadísticas", "stats", _on_stats_pressed)
	_menu_button(grid, "Hechizos", "spells", func(): _request("spells"))
	_menu_button(grid, "Música on/off", "music", func(): _toggle_setting("music_enabled", "Música"))
	_menu_button(grid, "Efectos on/off", "sfx", func(): _toggle_setting("sfx_enabled", "Efectos"))
	_menu_button(grid, "Ocultar controles", "controls", func(): _request("controls"))
	# Facción (solo online; la guarda el servidor)
	var gs = get_node_or_null("/root/GameState")
	if gs and gs.is_online:
		_menu_button(grid, "Facción", "faction", _on_faction_pressed)
	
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
	_create_confirm_ui(margin)
	_create_options_ui(margin)
	_create_faction_ui(margin)
	_create_stats_ui(margin)

func _menu_button(parent: Control, text: String, id: String, cb: Callable) -> Button:
	var b = Button.new()
	b.name = "Menu_" + id
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	menu_buttons[id] = b
	return b

## Acciones que resuelve Game.gd (minimapa, hechizos, controles, manual); cierra el menú
func _request(action: String) -> void:
	close_menu()
	action_requested.emit(action)

## Música / Efectos on/off como en el web: invierte el ajuste y lo guarda
func _toggle_setting(key: String, text: String) -> void:
	var settings = get_node_or_null("/root/Settings")
	if not settings:
		return
	var on: bool = not settings.get(key)
	settings.set_value(key, on)
	if option_controls.has(key):
		option_controls[key].set_pressed_no_signal(on)
	close_menu()
	action_requested.emit("notify:%s: %s" % [text, "activado" if on else "desactivado"])

## Texto del botón de controles táctiles según estén visibles o no
func set_controls_shown(shown: bool) -> void:
	if menu_buttons.has("controls"):
		menu_buttons.controls.text = "Ocultar controles" if shown else "Mostrar controles"

## Manual del juego: lo sirve el cliente web en /manual (WEB_URL en /config.json)
func manual_url() -> String:
	var web := ServerStatus.read_web_config("WEB_URL").strip_edges()
	if not (web.begins_with("http://") or web.begins_with("https://")):
		return ""
	while web.ends_with("/"):
		web = web.substr(0, web.length() - 1)
	return web + "/manual/"

## Pantalla de Estadísticas del personaje (como showCharacterStats del web)
func _create_stats_ui(parent: Control) -> void:
	stats_container = VBoxContainer.new()
	stats_container.name = "Stats"
	stats_container.add_theme_constant_override("separation", 8)
	stats_container.visible = false
	parent.add_child(stats_container)
	var title = Label.new()
	title.text = "ESTADÍSTICAS"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_container.add_child(title)
	stats_label = Label.new()
	stats_label.name = "StatsText"
	stats_label.add_theme_font_size_override("font_size", 18)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_container.add_child(stats_label)
	var back = Button.new()
	back.text = "Volver"
	back.custom_minimum_size = Vector2(0, 50)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_show_main_options)
	stats_container.add_child(back)

static func stats_text(p, faction: String = "") -> String:
	if p == null:
		return "Sin personaje."
	var lines := []
	if str(p.character_name) != "":
		lines.append("Nombre: %s" % p.character_name)
	if str(p.character_class) != "" or str(p.race) != "":
		lines.append("Clase: %s   Raza: %s" % [str(p.character_class).capitalize(), str(p.race).capitalize()])
	lines.append("Nivel: %d" % p.level)
	lines.append("Experiencia: %d / %d" % [p.experience, p.calculate_exp_needed(p.level)])
	lines.append("Vida: %d / %d" % [p.hp, p.max_hp])
	lines.append("Maná: %d / %d" % [p.mana, p.max_mana])
	lines.append("Oro: %d" % p.gold)
	if faction != "":
		lines.append("Facción: %s" % str(GameConfig.FACTIONS.get(faction, {}).get("name", faction)))
	lines.append("Criminalidad: %d" % p.criminal_points)
	return "\n".join(lines)

func _on_stats_pressed() -> void:
	var gs = get_node_or_null("/root/GameState")
	stats_label.text = stats_text(gs.player if gs else null, str(gs.player_faction) if gs and gs.is_online else "")
	menu_container.visible = false
	stats_container.visible = true

## Pantalla de Facción: mismas facciones que el servidor y la web (GameConfig.FACTIONS)
func _create_faction_ui(parent: Control) -> void:
	faction_container = VBoxContainer.new()
	faction_container.name = "Factions"
	faction_container.add_theme_constant_override("separation", 8)
	faction_container.visible = false
	parent.add_child(faction_container)
	var title = Label.new()
	title.text = "FACCIÓN"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	faction_container.add_child(title)
	faction_label = Label.new()
	faction_label.add_theme_font_size_override("font_size", 16)
	faction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	faction_container.add_child(faction_label)
	for id in GameConfig.FACTIONS:
		var info: Dictionary = GameConfig.FACTIONS[id]
		var b = Button.new()
		b.text = str(info.name)
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", info.color)
		b.pressed.connect(_on_faction_chosen.bind(id))
		faction_container.add_child(b)
	var back = Button.new()
	back.text = "Volver"
	back.custom_minimum_size = Vector2(0, 50)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_show_main_options)
	faction_container.add_child(back)

func _on_faction_pressed() -> void:
	var gs = get_node_or_null("/root/GameState")
	var current: String = gs.player_faction if gs else "ciudadano"
	faction_label.text = "Actual: %s\nUnirse: nivel 5 y 500 de oro; antes hay que pasar a Neutral.\nCiudadano y Armada no admiten criminales." % str(GameConfig.FACTIONS.get(current, {}).get("name", current))
	menu_container.visible = false
	faction_container.visible = true

func _on_faction_chosen(faction_id: String) -> void:
	faction_requested.emit(faction_id)
	close_menu()

## Pantalla de Opciones dentro del mismo panel: tamaño de los botones táctiles,
## volumen/activar de sonidos y de música. Los cambios se aplican y guardan al momento.
func _create_options_ui(parent: Control) -> void:
	options_container = VBoxContainer.new()
	options_container.name = "Options"
	options_container.add_theme_constant_override("separation", 8)
	options_container.visible = false
	parent.add_child(options_container)
	var title = Label.new()
	title.text = "OPCIONES"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options_container.add_child(title)
	var settings = get_node_or_null("/root/Settings")
	_add_slider("button_scale", "Tamaño de los botones", 0.6, 1.6, 0.05, settings.button_scale if settings else 1.0)
	_add_toggle("sfx_enabled", "Sonidos", settings.sfx_enabled if settings else true)
	_add_slider("sfx_volume", "Volumen de sonidos", 0.0, 1.0, 0.05, settings.sfx_volume if settings else 0.8)
	_add_toggle("music_enabled", "Música", settings.music_enabled if settings else true)
	_add_slider("music_volume", "Volumen de música", 0.0, 1.0, 0.05, settings.music_volume if settings else 0.5)
	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options_container.add_child(spacer)
	var back = Button.new()
	back.name = "OptionsBack"
	back.text = "Volver"
	back.custom_minimum_size = Vector2(0, 50)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_show_main_options)
	options_container.add_child(back)

func _add_slider(key: String, text: String, min_v: float, max_v: float, step: float, value: float) -> void:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", 18)
	options_container.add_child(label)
	var slider = HSlider.new()
	slider.name = key
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(0, 36)  # cómodo de arrastrar con el dedo
	var update_label := func(v: float): label.text = "%s: %d%%" % [text, roundi(v * 100.0)]
	update_label.call(value)
	slider.value_changed.connect(func(v: float):
		update_label.call(v)
		_set_setting(key, v))
	# Al soltar el volumen de sonidos, un clic de prueba
	if key == "sfx_volume":
		slider.drag_ended.connect(func(_changed): _preview_sfx())
	options_container.add_child(slider)
	option_controls[key] = slider

func _add_toggle(key: String, text: String, value: bool) -> void:
	var check = CheckButton.new()
	check.name = key
	check.text = text
	check.button_pressed = value
	check.custom_minimum_size = Vector2(0, 40)
	check.add_theme_font_size_override("font_size", 18)
	check.toggled.connect(func(on: bool): _set_setting(key, on))
	options_container.add_child(check)
	option_controls[key] = check

func _set_setting(key: String, value) -> void:
	var settings = get_node_or_null("/root/Settings")
	if settings:
		settings.set_value(key, value)

func _preview_sfx() -> void:
	var audio = get_node_or_null("/root/AudioManager")
	if audio:
		audio.play_sfx("pickup")

## Confirmación de salida dentro del propio panel (escala igual que el menú;
## un AcceptDialog es una ventana aparte que en el móvil se ve diminuta)
func _create_confirm_ui(parent: Control) -> void:
	confirm_container = VBoxContainer.new()
	confirm_container.name = "ConfirmQuit"
	confirm_container.add_theme_constant_override("separation", 15)
	confirm_container.visible = false
	parent.add_child(confirm_container)
	var question = Label.new()
	question.text = "¿Seguro que quieres salir de la partida?"
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_size_override("font_size", 22)
	question.size_flags_vertical = Control.SIZE_EXPAND_FILL
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirm_container.add_child(question)
	var yes = Button.new()
	yes.name = "ConfirmYes"
	yes.text = "Sí, salir"
	yes.custom_minimum_size = Vector2(0, 50)
	yes.add_theme_font_size_override("font_size", 18)
	yes.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	yes.pressed.connect(_on_quit_confirmed)
	confirm_container.add_child(yes)
	var no = Button.new()
	no.name = "ConfirmNo"
	no.text = "Cancelar"
	no.custom_minimum_size = Vector2(0, 50)
	no.add_theme_font_size_override("font_size", 18)
	no.pressed.connect(_show_main_options)
	confirm_container.add_child(no)

func _show_main_options() -> void:
	if confirm_container:
		confirm_container.visible = false
	if options_container:
		options_container.visible = false
	if faction_container:
		faction_container.visible = false
	if stats_container:
		stats_container.visible = false
	menu_container.visible = true

## Estilo del web: panel negro con borde dorado (.panel), títulos dorados y botones
## dorados translúcidos (.chat-send-btn). Se respetan los colores propios (Salir en rojo, facciones).
func _apply_web_style() -> void:
	menu_panel.add_theme_stylebox_override("panel", WebStyle.panel(1.0))
	for b in menu_panel.find_children("*", "Button", true, false):
		if b is CheckBox:
			continue
		var own = b.get_theme_color("font_color") if b.has_theme_color_override("font_color") else null
		WebStyle.button(b, 1.0)
		if own != null:
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(c, own)
	for sep in menu_panel.find_children("*", "HSeparator", true, false):
		var line := StyleBoxLine.new()
		line.color = Color(1, 0.84, 0, 0.5)
		line.thickness = 2
		sep.add_theme_stylebox_override("separator", line)
	for l in menu_panel.find_children("*", "Label", true, false):
		if l.has_theme_font_size_override("font_size") and l.get_theme_font_size("font_size") >= 22:
			l.add_theme_color_override("font_color", WebStyle.GOLD)

## Escala el panel para que sea legible en el móvil sin salirse de la pantalla
func _apply_scale() -> void:
	if not menu_panel:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var f := minf(UIScale.factor(vp), minf(vp.x * 0.94 / PANEL_SIZE.x, vp.y * MAX_HEIGHT_FRACTION / PANEL_SIZE.y))
	menu_panel.pivot_offset = PANEL_SIZE * 0.5
	menu_panel.scale = Vector2(f, f)

func toggle_menu() -> void:
	is_menu_open = !is_menu_open
	visible = is_menu_open
	_show_main_options()
	_apply_scale()
	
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
	menu_container.visible = false
	options_container.visible = true

func _on_quit_pressed() -> void:
	print("🚪 Salir de la partida solicitado")
	
	# Mostrar confirmación
	_show_quit_confirmation()

func _show_quit_confirmation() -> void:
	menu_container.visible = false
	confirm_container.visible = true

func _on_quit_confirmed() -> void:
	print("✅ Salida confirmada")
	
	# Despausar antes de cambiar de escena
	get_tree().paused = false
	
	# Emitir señal para que Game.gd maneje el cierre de sesión
	emit_signal("quit_to_login_requested")