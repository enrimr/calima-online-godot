extends Control
class_name MobileControls

## Controles táctiles: joystick/cruceta a la izquierda y botones de acción a la derecha.
## Funciona con multitáctil (InputEventScreenTouch/Drag por índice) y traduce los
## gestos a las acciones del InputMap (move_*, attack), así Player.gd no cambia.

signal chat_requested

const JOY_RADIUS := 90.0
const KNOB_RADIUS := 38.0
const DEAD_ZONE := 0.3
const BUTTON_RADIUS := 52.0
const MARGIN := 40.0

var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _knob := Vector2.ZERO
var _pressed_dir := ""
var _buttons: Array = [
	{"id": "attack", "label": "⚔", "action": "attack", "color": Color(0.85, 0.25, 0.2), "touch": -1, "pos": Vector2.ZERO},
	{"id": "chat", "label": "💬", "action": "", "color": Color(0.25, 0.5, 0.85), "touch": -1, "pos": Vector2.ZERO},
	{"id": "interact", "label": "🗨", "action": "interact", "color": Color(0.85, 0.7, 0.2), "touch": -1, "pos": Vector2.ZERO},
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

func _layout() -> void:
	var s := get_viewport_rect().size
	_joy_center = Vector2(MARGIN + JOY_RADIUS, s.y - MARGIN - JOY_RADIUS)
	_buttons[0].pos = Vector2(s.x - MARGIN - BUTTON_RADIUS, s.y - MARGIN - BUTTON_RADIUS)
	_buttons[1].pos = _buttons[0].pos + Vector2(-BUTTON_RADIUS * 2.3, BUTTON_RADIUS * 0.4)
	_buttons[2].pos = _buttons[0].pos + Vector2(-BUTTON_RADIUS * 0.4, -BUTTON_RADIUS * 2.3)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag and event.index == _joy_touch:
		_update_joystick(event.position)
		get_viewport().set_input_as_handled()

func _handle_touch(index: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		if _joy_touch == -1 and pos.distance_to(_joy_center) <= JOY_RADIUS * 1.4:
			_joy_touch = index
			_update_joystick(pos)
			get_viewport().set_input_as_handled()
			return
		for b in _buttons:
			if b.touch == -1 and pos.distance_to(b.pos) <= BUTTON_RADIUS * 1.15:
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
	_knob = (pos - _joy_center).limit_length(JOY_RADIUS)
	_set_direction(direction_from_vector(_knob / JOY_RADIUS))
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

func _draw() -> void:
	# Base del joystick con marcas de las 4 direcciones
	draw_circle(_joy_center, JOY_RADIUS, Color(0, 0, 0, 0.3))
	draw_arc(_joy_center, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var tip: Vector2 = _joy_center + d * (JOY_RADIUS - 14)
		var side: Vector2 = d.orthogonal() * 10
		var active: bool = _pressed_dir == direction_from_vector(d)
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 14 + side, tip - d * 14 - side]),
			Color(1, 0.85, 0.3, 0.9) if active else Color(1, 1, 1, 0.45))
	draw_circle(_joy_center + _knob, KNOB_RADIUS, Color(1, 1, 1, 0.55 if _joy_touch != -1 else 0.35))
	# Botones de acción
	var font := get_theme_default_font()
	for b in _buttons:
		var c: Color = b.color
		c.a = 0.85 if b.touch != -1 else 0.55
		draw_circle(b.pos, BUTTON_RADIUS, c)
		draw_arc(b.pos, BUTTON_RADIUS, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0)
		var fs := 34
		var size := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		draw_string(font, b.pos + Vector2(-size.x / 2, size.y / 4), b.label,
			HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color.WHITE)
