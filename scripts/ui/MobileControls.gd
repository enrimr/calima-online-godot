extends Control
class_name MobileControls

## Controles táctiles: cruceta (arriba/abajo/izquierda/derecha) a la izquierda y botones
## de acción (Atacar, Hablar, Chat) a la derecha. Todos los iconos se dibujan con
## primitivas (_draw), sin emojis ni fuentes especiales, para que se vean igual en
## cualquier sistema operativo/navegador.
## Funciona con multitáctil (InputEventScreenTouch/Drag por índice) y, si el navegador
## solo envía eventos de ratón, también con el ratón. Traduce los gestos a las acciones
## del InputMap (move_*, attack, interact), así Player.gd no cambia.

signal chat_requested
## Botón HECHIZO (solo visible si la clase lanza hechizos y conoce alguno)
signal spell_requested

const BASE_SHORT_SIDE := 832.0  # lado corto del viewport de diseño
const DEAD_ZONE := 0.25
const MOUSE_INDEX := 1000  # índice ficticio para el puntero de ratón
## Tiempo mínimo que una dirección queda pulsada: un toque rápido (pulsar y soltar antes de
## que el jugador lea la entrada en _physics_process) se perdía y el personaje no daba el paso.
## Menor que MOVE_DELAY para que un toque nunca dé dos pasos.
const MIN_DIR_HOLD := 0.12

# Medidas de diseño (se escalan con _unit)
# En móvil apaisado el viewport (1280x832, stretch "viewport") se reduce ~0.45x,
# por eso los tamaños de diseño son grandes.
const PAD_RADIUS := 170.0
const BUTTON_RADIUS := 92.0
const MARGIN := 48.0
const LABEL_SIZE := 24.0
## Ancho mínimo (en unidades de diseño) para que las zonas táctiles de cruceta y botones no se solapen
const LAYOUT_WIDTH := 2.0 * MARGIN + 2.35 * PAD_RADIUS + 4.75 * BUTTON_RADIUS + 20.0

var _unit := 1.0
var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _knob := Vector2.ZERO
var _pressed_dir := ""
var _dir_pressed_at := 0.0   # segundos (ticks) en que se pulsó _pressed_dir
var _dir_release_at := -1.0  # >= 0: soltar _pressed_dir en ese instante (toque corto)
var _touch_seen := false
var _mouse_down := false
var chat_unread := false  # punto rojo sobre el botón CHAT
var chat_open := false    # botón CHAT resaltado mientras el chat está abierto
var _buttons: Array = [
	{"id": "attack", "label": "ATACAR", "action": "attack", "color": Color(0.80, 0.22, 0.18), "touch": -1, "pos": Vector2.ZERO},
	{"id": "interact", "label": "HABLAR", "action": "interact", "color": Color(0.85, 0.65, 0.15), "touch": -1, "pos": Vector2.ZERO},
	{"id": "chat", "label": "CHAT", "action": "", "color": Color(0.22, 0.48, 0.82), "touch": -1, "pos": Vector2.ZERO},
	{"id": "spell", "label": "HECHIZO", "action": "", "color": Color(0.52, 0.27, 0.85), "touch": -1, "pos": Vector2.ZERO, "hidden": true},
]

## Botones activos (los ocultos no se dibujan ni reciben toques)
func _visible_buttons() -> Array:
	return _buttons.filter(func(b): return not b.get("hidden", false))

func get_button(id: String) -> Dictionary:
	for b in _buttons:
		if b.id == id:
			return b
	return {}

## Muestra u oculta el botón HECHIZO. Devuelve true si cambió (hay que recolocar la UI)
func set_spell_available(available: bool) -> bool:
	var b := get_button("spell")
	if b.hidden == (not available):
		return false
	if not available and b.touch != -1:
		b.touch = -1
	b.hidden = not available
	queue_redraw()
	return true

## ¿Mostrar los controles? Dispositivos táctiles, exportaciones móviles o forzado con --touch
static func should_show() -> bool:
	if OS.get_cmdline_user_args().has("--touch"):
		return true
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	return DisplayServer.is_touchscreen_available()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # No bloquear botones de la UI (menú, chat)
	get_viewport().size_changed.connect(_layout)
	var settings = get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(_layout)
	_layout()

var pad_radius: float:
	get: return PAD_RADIUS * _unit
var button_radius: float:
	get: return BUTTON_RADIUS * _unit

## Escala según el lado corto de la pantalla: en un móvil en vertical el viewport
## "expand" es muy alto y los controles de tamaño fijo quedarían diminutos.
func _layout() -> void:
	var s := get_viewport_rect().size
	var base := clampf(minf(minf(s.x, s.y) / BASE_SHORT_SIDE, s.x / LAYOUT_WIDTH), 1.0, 2.5)
	# Tamaño elegido en Opciones; al agrandar, sin pasar del ancho que evita solapes
	_unit = minf(base * button_scale(), maxf(base, s.x / LAYOUT_WIDTH))
	var m := MARGIN * _unit
	_joy_center = Vector2(m + pad_radius, s.y - m - pad_radius)
	var r := button_radius
	# Dejar sitio debajo para la etiqueta de texto del botón
	var attack_pos := Vector2(s.x - m - r, s.y - m - r - LABEL_SIZE * _unit * 1.4)
	_buttons[0].pos = attack_pos
	# Rejilla 2x2: ATACAR / HABLAR abajo, HECHIZO / CHAT encima
	_buttons[1].pos = attack_pos + Vector2(-r * 2.5, r * 0.2)
	_buttons[2].pos = attack_pos + Vector2(-r * 2.5, -r * 2.35)
	_buttons[3].pos = attack_pos + Vector2(0, -r * 2.55)
	queue_redraw()

## Multiplicador de tamaño de Opciones (Settings.button_scale)
func button_scale() -> float:
	var settings = get_node_or_null("/root/Settings") if is_inside_tree() else null
	return settings.button_scale if settings else 1.0

## Y (en píxeles de viewport) por encima de la cual no hay controles táctiles:
## el chat, el HUD y los diálogos deben quedar por encima de esta línea.
func controls_top() -> float:
	var top := _joy_center.y - pad_radius * 1.1
	for b in _visible_buttons():
		top = minf(top, b.pos.y - button_radius * 1.1)
	return top

## Hueco horizontal libre entre la cruceta (izquierda) y los botones (derecha): (x_izq, x_der)
func center_gap() -> Vector2:
	var right := INF
	for b in _visible_buttons():
		right = minf(right, b.pos.x - button_radius * 1.1)
	return Vector2(_joy_center.x + pad_radius * 1.1, right)

func set_chat_state(open: bool, unread: bool) -> void:
	if open == chat_open and unread == chat_unread:
		return
	chat_open = open
	chat_unread = unread
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return  # ocultos desde el menú: no capturan toques
	if event is InputEventScreenTouch:
		if not _touch_seen:
			_touch_seen = true
			# Godot emula el ratón desde el toque y entrega ese clic ANTES que el propio toque:
			# lo que haya cogido ese clic pasa a ser del dedo; si no, al soltar el dedo
			# nadie lo liberaba y la dirección se quedaba bloqueada.
			if _adopt_mouse_touch(event.index) and event.pressed:
				get_viewport().set_input_as_handled()
				return
		_handle_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_touch_seen = true
		if event.index == _joy_touch:
			_update_joystick(event.position)
			get_viewport().set_input_as_handled()
	elif not _touch_seen:
		# Navegadores/dispositivos que solo envían ratón (o pruebas en escritorio)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not _mouse_down:
				_mouse_down = true
				_handle_touch(MOUSE_INDEX, event.position, true)
			elif not event.pressed and _mouse_down:
				_mouse_down = false
				_handle_touch(MOUSE_INDEX, event.position, false)
		elif event is InputEventMouseMotion and _joy_touch == MOUSE_INDEX:
			_update_joystick(event.position)
			get_viewport().set_input_as_handled()

## Pasa al dedo `index` la cruceta/botones que tenía el ratón emulado. Devuelve true si había algo.
func _adopt_mouse_touch(index: int) -> bool:
	_mouse_down = false
	var adopted := false
	if _joy_touch == MOUSE_INDEX:
		_joy_touch = index
		adopted = true
	for b in _buttons:
		if b.touch == MOUSE_INDEX:
			b.touch = index
			adopted = true
	return adopted

## Suelta todo (p. ej. si la ventana pierde el foco y no llega el fin del toque)
func release_all() -> void:
	_joy_touch = -1
	_knob = Vector2.ZERO
	_mouse_down = false
	_set_direction("", true)
	for b in _buttons:
		if b.touch != -1:
			b.touch = -1
			_on_button(b, false)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()

func _handle_touch(index: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		# Un toque nuevo en la cruceta siempre la toma (aunque se perdiera el fin del anterior)
		if pos.distance_to(_joy_center) <= pad_radius * 1.35:
			_joy_touch = index
			_update_joystick(pos)
			get_viewport().set_input_as_handled()
			return
		for b in _visible_buttons():
			if pos.distance_to(b.pos) <= button_radius * 1.25:
				if b.touch != -1:
					_on_button(b, false)
				b.touch = index
				_on_button(b, true)
				get_viewport().set_input_as_handled()
				queue_redraw()
				return
	else:
		if index == _joy_touch:
			_joy_touch = -1
			_knob = Vector2.ZERO
			_set_direction("")
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
		for b in _buttons:
			if b.touch == index:
				b.touch = -1
				_on_button(b, false)
				get_viewport().set_input_as_handled()
				queue_redraw()
				return

func _on_button(b: Dictionary, pressed: bool) -> void:
	if b.action != "":
		if pressed:
			_press_action(b.action)
		else:
			Input.action_release(b.action)
	elif pressed and b.id == "chat":
		chat_requested.emit()
	elif pressed and b.id == "spell":
		spell_requested.emit()

func _press_action(action: String) -> void:
	Input.action_press(action)
	# Generar también el evento para quien use _unhandled_input / is_action_pressed(event)
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)

func _update_joystick(pos: Vector2) -> void:
	_knob = (pos - _joy_center).limit_length(pad_radius)
	_set_direction(direction_from_vector(_knob / pad_radius))
	queue_redraw()

## Movimiento en rejilla (4 direcciones): gana el eje dominante
static func direction_from_vector(v: Vector2) -> String:
	if v.length() < DEAD_ZONE:
		return ""
	if abs(v.x) > abs(v.y):
		return "move_right" if v.x > 0 else "move_left"
	return "move_down" if v.y > 0 else "move_up"

func _set_direction(action: String, immediate: bool = false) -> void:
	if action == _pressed_dir:
		if action != "":
			_dir_release_at = -1.0  # volvió a la misma dirección antes de soltarse
		return
	var now := _now()
	if action == "" and not immediate and now - _dir_pressed_at < MIN_DIR_HOLD:
		# Toque corto: mantener la dirección un instante para que el paso se dé
		_dir_release_at = _dir_pressed_at + MIN_DIR_HOLD
		set_process(true)
		return
	_dir_release_at = -1.0
	if _pressed_dir != "":
		Input.action_release(_pressed_dir)
	_pressed_dir = action
	if action != "":
		_dir_pressed_at = now
		Input.action_press(action)
	queue_redraw()

func _process(_delta: float) -> void:
	if _dir_release_at >= 0.0 and _now() >= _dir_release_at:
		_set_direction("", true)
	if _dir_release_at < 0.0:
		set_process(false)

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _exit_tree() -> void:
	_set_direction("", true)
	for b in _buttons:
		if b.action != "":
			Input.action_release(b.action)

# ===== DIBUJO (iconos propios) =====

func _draw() -> void:
	_draw_dpad()
	for b in _visible_buttons():
		_draw_button(b)

## Cruceta: cuatro brazos con flecha; el brazo activo se ilumina
func _draw_dpad() -> void:
	var c := _joy_center
	var r := pad_radius
	draw_circle(c, r * 1.08, Color(0, 0, 0, 0.28))
	var arm := r * 0.42  # medio ancho del brazo
	var dirs := {"move_up": Vector2.UP, "move_down": Vector2.DOWN, "move_left": Vector2.LEFT, "move_right": Vector2.RIGHT}
	for action in dirs:
		var d: Vector2 = dirs[action]
		var side: Vector2 = d.orthogonal()
		var active: bool = _pressed_dir == action
		var near := c + d * arm
		var far := c + d * r
		var rect := PackedVector2Array([near + side * arm, far + side * arm, far - side * arm, near - side * arm])
		draw_colored_polygon(rect, Color(1, 0.82, 0.3, 0.75) if active else Color(0.12, 0.12, 0.16, 0.82))
		draw_polyline(_closed(rect), Color(1, 1, 1, 0.8), 3.0 * _unit)
		# Flecha
		var tip := c + d * (r * 0.9)
		var base := c + d * (r * 0.55)
		var w := arm * 0.6
		draw_colored_polygon(PackedVector2Array([tip, base + side * w, base - side * w]),
			Color(0.1, 0.1, 0.1) if active else Color(1, 1, 1, 0.95))
	# Centro
	var center := PackedVector2Array([c + Vector2(-arm, -arm), c + Vector2(arm, -arm), c + Vector2(arm, arm), c + Vector2(-arm, arm)])
	draw_colored_polygon(center, Color(0.12, 0.12, 0.16, 0.82))
	draw_circle(c + _knob * 0.25, arm * 0.45, Color(1, 1, 1, 0.6 if _joy_touch != -1 else 0.3))

func _draw_button(b: Dictionary) -> void:
	var r := button_radius
	var p: Vector2 = b.pos
	var col: Color = b.color
	if b.touch != -1 or (b.id == "chat" and chat_open):
		col = col.lightened(0.25)
	col.a = 0.92
	var u := _unit
	draw_circle(p + Vector2(0, 4 * u), r * 1.04, Color(0, 0, 0, 0.45))  # sombra
	draw_circle(p, r, col)
	draw_arc(p, r - 2.5 * u, 0, TAU, 48, Color.WHITE, 5.0 * u, true)
	draw_arc(p, r + 1.5 * u, 0, TAU, 48, Color(0, 0, 0, 0.7), 3.0 * u, true)
	# Iconos: solo líneas, círculos y rectángulos (sin triangulación de polígonos),
	# blancos con contorno oscuro para que se vean sobre cualquier fondo.
	var s := r * 0.62
	match b.id:
		"attack": _icon_sword(p, s)
		"interact": _icon_talk(p, s)
		"chat": _icon_chat(p, s)
		"spell": _icon_spell(p, s)
	if b.id == "chat" and chat_unread and not chat_open:
		var dot := p + Vector2(r * 0.72, -r * 0.72)
		draw_circle(dot, r * 0.24, Color(0, 0, 0, 0.8))
		draw_circle(dot, r * 0.19, Color(0.95, 0.15, 0.15))
	# Etiqueta de texto debajo (solo ASCII), con contorno
	var font := ThemeDB.fallback_font
	var fs := int(LABEL_SIZE * u)
	var tw := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := p + Vector2(-tw * 0.5, r + fs * 1.1)
	draw_string_outline(font, tp, b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(6 * u), Color(0, 0, 0, 0.9))
	draw_string(font, tp, b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

const ICON_FG := Color(1, 1, 1)
const ICON_OUTLINE := Color(0.05, 0.05, 0.08, 0.85)

## Línea gruesa con contorno oscuro
func _oline(a: Vector2, b: Vector2, w: float, col: Color = ICON_FG) -> void:
	var o := 3.0 * _unit
	draw_line(a, b, ICON_OUTLINE, w + o * 2.0)
	draw_circle(a, (w + o * 2.0) * 0.5, ICON_OUTLINE)
	draw_circle(b, (w + o * 2.0) * 0.5, ICON_OUTLINE)
	draw_line(a, b, col, w)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)

## Círculo con contorno oscuro
func _ocircle(c: Vector2, rad: float, col: Color = ICON_FG) -> void:
	draw_circle(c, rad + 3.0 * _unit, ICON_OUTLINE)
	draw_circle(c, rad, col)

## Espada en diagonal: hoja, guarda y empuñadura
func _icon_sword(p: Vector2, s: float) -> void:
	var d := Vector2(1, -1).normalized()  # hacia arriba a la derecha
	var n := d.orthogonal()
	var guard := p - d * s * 0.35
	_oline(guard - d * s * 0.6, guard, s * 0.2, Color(0.55, 0.35, 0.18))  # empuñadura
	_ocircle(guard - d * s * 0.7, s * 0.15, Color(1.0, 0.82, 0.3))  # pomo
	_oline(guard, p + d * s * 0.95, s * 0.26)  # hoja
	_oline(guard + n * s * 0.45, guard - n * s * 0.45, s * 0.2, Color(1.0, 0.82, 0.3))  # guarda

## Persona con bocadillo: hablar con un NPC
func _icon_talk(p: Vector2, s: float) -> void:
	var person := p + Vector2(-s * 0.45, s * 0.2)
	# cuerpo: media cápsula
	_oline(person + Vector2(0, s * 0.35), person + Vector2(0, s * 0.75), s * 0.75)
	_ocircle(person + Vector2(0, -s * 0.2), s * 0.3)
	var bub := p + Vector2(s * 0.45, -s * 0.5)
	_bubble(bub, Vector2(s * 1.05, s * 0.75), true)
	for i in 3:
		draw_circle(bub + Vector2((i - 1) * s * 0.3, 0), s * 0.1, Color(0.6, 0.42, 0.05))

## Bocadillo con líneas de texto: abrir el chat
## Estrella mágica de cuatro puntas con destellos
func _icon_spell(p: Vector2, s: float) -> void:
	var w := 0.16 * s
	_oline(p + Vector2(0, -s * 0.85), p + Vector2(0, s * 0.85), w)
	_oline(p + Vector2(-s * 0.85, 0), p + Vector2(s * 0.85, 0), w)
	_oline(p + Vector2(-s * 0.4, -s * 0.4), p + Vector2(s * 0.4, s * 0.4), w * 0.7)
	_oline(p + Vector2(-s * 0.4, s * 0.4), p + Vector2(s * 0.4, -s * 0.4), w * 0.7)
	_ocircle(p, s * 0.22)

func _icon_chat(p: Vector2, s: float) -> void:
	var c := p + Vector2(0, -s * 0.15)
	_bubble(c, Vector2(s * 1.7, s * 1.15), false)
	var col := Color(0.12, 0.3, 0.6)
	for i in 3:
		var y := c.y - s * 0.3 + i * s * 0.3
		var w := s * (1.0 if i < 2 else 0.55)
		draw_line(Vector2(c.x - s * 0.5, y), Vector2(c.x - s * 0.5 + w, y), col, s * 0.14)

## Bocadillo redondeado (cápsula) de tamaño `size` centrado en `c`, con cola abajo.
## Hecho con rectángulos, círculos y líneas para no depender de triangulación.
func _bubble(c: Vector2, size: Vector2, tail_left: bool) -> void:
	var h := size * 0.5
	var rr := minf(h.x, h.y) * 0.6
	var tail_from := c + Vector2((-0.3 if tail_left else -0.25) * size.x, h.y * 0.6)
	var tail_to := tail_from + Vector2(-rr * 0.7, rr * 0.9)
	for pass_i in 2:
		var col := ICON_OUTLINE if pass_i == 0 else ICON_FG
		var g := 3.0 * _unit if pass_i == 0 else 0.0
		draw_rect(Rect2(c - Vector2(h.x - rr, h.y + g), Vector2((h.x - rr) * 2, size.y + g * 2)), col)
		draw_rect(Rect2(c - Vector2(h.x + g, h.y - rr), Vector2(size.x + g * 2, (h.y - rr) * 2)), col)
		for cx in [-1, 1]:
			for cy in [-1, 1]:
				draw_circle(c + Vector2(cx * (h.x - rr), cy * (h.y - rr)), rr + g, col)
		draw_line(tail_from, tail_to, col, rr * 0.5 + g * 2)

static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out
