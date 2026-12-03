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

const BASE_SHORT_SIDE := 832.0  # lado corto del viewport de diseño
const DEAD_ZONE := 0.25
const MOUSE_INDEX := 1000  # índice ficticio para el puntero de ratón

# Medidas de diseño (se escalan con _unit)
const PAD_RADIUS := 110.0
const BUTTON_RADIUS := 56.0
const MARGIN := 36.0

var _unit := 1.0
var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _knob := Vector2.ZERO
var _pressed_dir := ""
var _touch_seen := false
var _mouse_down := false
var _buttons: Array = [
	{"id": "attack", "label": "ATACAR", "action": "attack", "color": Color(0.80, 0.22, 0.18), "touch": -1, "pos": Vector2.ZERO},
	{"id": "interact", "label": "HABLAR", "action": "interact", "color": Color(0.85, 0.65, 0.15), "touch": -1, "pos": Vector2.ZERO},
	{"id": "chat", "label": "CHAT", "action": "", "color": Color(0.22, 0.48, 0.82), "touch": -1, "pos": Vector2.ZERO},
]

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
	_layout()

var pad_radius: float:
	get: return PAD_RADIUS * _unit
var button_radius: float:
	get: return BUTTON_RADIUS * _unit

## Escala según el lado corto de la pantalla: en un móvil en vertical el viewport
## "expand" es muy alto y los controles de tamaño fijo quedarían diminutos.
func _layout() -> void:
	var s := get_viewport_rect().size
	_unit = clampf(minf(s.x, s.y) / BASE_SHORT_SIDE, 0.8, 2.5)
	var m := MARGIN * _unit
	_joy_center = Vector2(m + pad_radius, s.y - m - pad_radius)
	var r := button_radius
	var attack_pos := Vector2(s.x - m - r, s.y - m - r * 1.3)
	_buttons[0].pos = attack_pos
	_buttons[1].pos = attack_pos + Vector2(-r * 2.5, r * 0.35)
	_buttons[2].pos = attack_pos + Vector2(-r * 0.35, -r * 2.7)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_seen = true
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

func _handle_touch(index: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		if _joy_touch == -1 and pos.distance_to(_joy_center) <= pad_radius * 1.35:
			_joy_touch = index
			_update_joystick(pos)
			get_viewport().set_input_as_handled()
			return
		for b in _buttons:
			if b.touch == -1 and pos.distance_to(b.pos) <= button_radius * 1.25:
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

func _set_direction(action: String) -> void:
	if action == _pressed_dir:
		return
	if _pressed_dir != "":
		Input.action_release(_pressed_dir)
	_pressed_dir = action
	if action != "":
		Input.action_press(action)

func _exit_tree() -> void:
	_set_direction("")
	for b in _buttons:
		if b.action != "":
			Input.action_release(b.action)

# ===== DIBUJO (iconos propios) =====

func _draw() -> void:
	_draw_dpad()
	for b in _buttons:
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
		draw_colored_polygon(rect, Color(1, 0.82, 0.3, 0.75) if active else Color(0.15, 0.15, 0.2, 0.7))
		draw_polyline(_closed(rect), Color(1, 1, 1, 0.55), 2.0 * _unit)
		# Flecha
		var tip := c + d * (r * 0.9)
		var base := c + d * (r * 0.55)
		var w := arm * 0.6
		draw_colored_polygon(PackedVector2Array([tip, base + side * w, base - side * w]),
			Color(0.1, 0.1, 0.1) if active else Color(1, 1, 1, 0.95))
	# Centro
	var center := PackedVector2Array([c + Vector2(-arm, -arm), c + Vector2(arm, -arm), c + Vector2(arm, arm), c + Vector2(-arm, arm)])
	draw_colored_polygon(center, Color(0.15, 0.15, 0.2, 0.7))
	draw_circle(c + _knob * 0.25, arm * 0.45, Color(1, 1, 1, 0.6 if _joy_touch != -1 else 0.3))

func _draw_button(b: Dictionary) -> void:
	var r := button_radius
	var p: Vector2 = b.pos
	var col: Color = b.color
	col.a = 0.95 if b.touch != -1 else 0.7
	draw_circle(p + Vector2(0, 3 * _unit), r, Color(0, 0, 0, 0.35))
	draw_circle(p, r, col)
	draw_arc(p, r, 0, TAU, 40, Color(1, 1, 1, 0.75), 3.0 * _unit)
	var s := r * 0.5
	match b.id:
		"attack": _icon_sword(p, s)
		"interact": _icon_talk(p, s)
		"chat": _icon_chat(p, s)
	# Etiqueta de texto debajo (solo ASCII y letras latinas)
	var font := ThemeDB.fallback_font
	var fs := int(15 * _unit)
	var tw := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := p + Vector2(-tw * 0.5, r + fs * 1.05)
	draw_string(font, tp + Vector2(1, 1), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.8))
	draw_string(font, tp, b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

## Espada en diagonal: hoja, guarda y empuñadura
func _icon_sword(p: Vector2, s: float) -> void:
	var d := Vector2(1, -1).normalized()  # hacia arriba a la derecha
	var n := d.orthogonal()
	var hilt := p - d * s * 0.55
	var tip := p + d * s * 1.15
	var bw := s * 0.16
	draw_colored_polygon(PackedVector2Array([hilt + n * bw, tip - d * s * 0.25 + n * bw, tip, tip - d * s * 0.25 - n * bw, hilt - n * bw]), Color(0.93, 0.95, 1.0))
	draw_line(hilt + n * s * 0.45, hilt - n * s * 0.45, Color(0.95, 0.8, 0.3), s * 0.2)
	draw_line(hilt, hilt - d * s * 0.5, Color(0.45, 0.28, 0.15), s * 0.2)
	draw_circle(hilt - d * s * 0.58, s * 0.13, Color(0.95, 0.8, 0.3))

## Persona con bocadillo: hablar con un NPC
func _icon_talk(p: Vector2, s: float) -> void:
	var body := p + Vector2(-s * 0.45, s * 0.35)
	draw_circle(body + Vector2(0, -s * 0.55), s * 0.3, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([body + Vector2(-s * 0.5, s * 0.6), body + Vector2(-s * 0.4, -s * 0.1),
		body + Vector2(s * 0.4, -s * 0.1), body + Vector2(s * 0.5, s * 0.6)]), Color.WHITE)
	var bub := p + Vector2(s * 0.45, -s * 0.55)
	_bubble(bub, Vector2(s * 1.0, s * 0.7), Vector2(-1, 1), Color.WHITE)
	for i in 3:
		draw_circle(bub + Vector2((i - 1) * s * 0.3, 0), s * 0.09, Color(0.85, 0.65, 0.15))

## Bocadillo con líneas de texto: abrir el chat
func _icon_chat(p: Vector2, s: float) -> void:
	_bubble(p + Vector2(0, -s * 0.15), Vector2(s * 1.6, s * 1.1), Vector2(-1, 1), Color.WHITE)
	var col := Color(0.22, 0.48, 0.82)
	for i in 3:
		var y := p.y - s * 0.5 + i * s * 0.32
		var w := s * (1.0 if i < 2 else 0.6)
		draw_line(Vector2(p.x - s * 0.5, y), Vector2(p.x - s * 0.5 + w, y), col, s * 0.13)

## Bocadillo redondeado de tamaño `size` centrado en `c`, con la cola hacia `tail_dir`
func _bubble(c: Vector2, size: Vector2, tail_dir: Vector2, col: Color) -> void:
	var h := size * 0.5
	var rr := minf(h.x, h.y) * 0.5
	draw_rect(Rect2(c - Vector2(h.x - rr, h.y), Vector2((h.x - rr) * 2, size.y)), col)
	draw_rect(Rect2(c - Vector2(h.x, h.y - rr), Vector2(size.x, (h.y - rr) * 2)), col)
	for cx in [-1, 1]:
		for cy in [-1, 1]:
			draw_circle(c + Vector2(cx * (h.x - rr), cy * (h.y - rr)), rr, col)
	var base := c + Vector2(tail_dir.x * h.x * 0.35, h.y * 0.9)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-rr * 0.5, 0), base + Vector2(rr * 0.5, 0),
		base + Vector2(tail_dir.x * rr * 0.9, rr * 0.9)]), col)

static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out
