extends RefCounted

## Estilos compartidos copiados de styles.css del web (versión móvil), para que
## barras rápidas, chat, minimapa, ventanas y menú se vean igual que en el navegador.
## Uso: const WebStyle = preload("res://scripts/ui/WebStyle.gd")

const GOLD := Color(1, 0.84, 0)
const GOLD_SOFT := Color(1, 0.84, 0, 0.3)
const PURPLE := Color("8b5cf6")
const GREEN := Color("10b981")
const MANA_BADGE := Color(0.145, 0.388, 0.922, 0.9)

## Caja genérica (StyleBoxFlat) con fondo, borde, radio y relleno en píxeles CSS × f
static func box(bg: Color, border: Color, border_w: float, radius: float, pad: float, f: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(int(maxf(1.0, round(border_w * f))) if border_w > 0 else 0)
	sb.set_corner_radius_all(int(radius * f))
	sb.set_content_margin_all(pad * f)
	return sb

## .panel: fondo negro 80 %, borde dorado y esquinas redondeadas
static func panel(f: float, pad := 8.0) -> StyleBoxFlat:
	var sb := box(Color(0, 0, 0, 0.85), GOLD, 2.0, 10.0, pad, f)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = int(8 * f)
	return sb

## .inventory-bottom / .mobile-spells-bar: barra negra con borde dorado o morado
static func bar(f: float, border: Color) -> StyleBoxFlat:
	var sb := box(Color(0, 0, 0, 0.85), border, 1.5, 6.0, 4.0, f)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = int(4 * f)
	return sb

## Botón dorado translúcido (.chat-send-btn, .minimap-toggle). `active` = pestaña seleccionada
static func button(b: Button, f: float, active := false) -> void:
	var normal := box(Color(1, 0.84, 0, 0.35 if active else 0.12), GOLD if active else GOLD_SOFT, 2.0, 5.0, 6.0, f)
	var hover := box(Color(1, 0.84, 0, 0.25), GOLD, 2.0, 5.0, 6.0, f)
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, normal)
	for st in ["hover", "pressed"]:
		b.add_theme_stylebox_override(st, hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		b.add_theme_color_override(c, GOLD)
	b.focus_mode = Control.FOCUS_NONE

## .chat-input: campo negro translúcido con borde dorado suave (dorado al enfocar)
static func line_edit(le: LineEdit, f: float) -> void:
	le.add_theme_stylebox_override("normal", box(Color(0, 0, 0, 0.5), GOLD_SOFT, 2.0, 3.0, 8.0, f))
	le.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0.5), GOLD, 2.0, 3.0, 8.0, f))
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.45))

## .item-slot (inventario): fondo blanco 10 %, borde blanco 30 %; equipado en verde; seleccionado en dorado
static func item_slot(b: Button, f: float, equipped := false, selected := false, empty := false) -> void:
	var bg := Color(1, 1, 1, 0.1)
	var border := Color(1, 1, 1, 0.3)
	if equipped:
		bg = Color(0.063, 0.725, 0.506, 0.3)
		border = GREEN
	if selected:
		border = GOLD
	if empty:
		bg = Color(1, 1, 1, 0.05)
		border = Color(1, 1, 1, 0.15)
	_slot_styles(b, f, bg, border)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))

## .spell-slot: fondo negro 50 %, borde morado suave; activo con fondo y borde morado
static func spell_slot(b: Button, f: float, active := false, empty := false) -> void:
	var bg := Color(0.545, 0.361, 0.965, 0.3) if active else Color(0, 0, 0, 0.5)
	var border := PURPLE if active else Color(0.545, 0.361, 0.965, 0.3 if empty else 0.55)
	_slot_styles(b, f, bg, border)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.2))

static func _slot_styles(b: Button, f: float, bg: Color, border: Color) -> void:
	var sb := box(bg, border, 2.0, 5.0, 0.0, f)
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var hi := sb.duplicate()
	hi.border_color = GOLD if border != PURPLE else PURPLE
	for st in ["hover", "pressed"]:
		b.add_theme_stylebox_override(st, hi)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

## .spell-page-btn / paginación: botón gris pequeño
static func page_button(b: Button, f: float) -> void:
	var sb := box(Color("4a5568"), Color(0, 0, 0, 0), 0.0, 3.0, 0.0, f)
	var hv := box(Color("6b7280"), Color(0, 0, 0, 0), 0.0, 3.0, 0.0, f)
	var off := box(Color(0.29, 0.333, 0.408, 0.5), Color(0, 0, 0, 0), 0.0, 3.0, 0.0, f)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	b.focus_mode = Control.FOCUS_NONE

## Etiqueta pequeña en la esquina inferior derecha (.item-quantity / .spell-mana-cost)
static func badge(text: String, f: float, bg: Color, fg: Color, border := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.name = "Badge"
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", int(round(10 * f)))
	l.add_theme_color_override("font_color", fg)
	var sb := box(bg, border, 1.0 if border.a > 0 else 0.0, 2.0, 0.0, f)
	sb.content_margin_left = 3 * f
	sb.content_margin_right = 3 * f
	l.add_theme_stylebox_override("normal", sb)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(2 * f))
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return l

## Título de ventana (.panel h3): dorado, con línea dorada debajo
static func title(text: String, f: float, size := 16.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(round(size * f)))
	l.add_theme_color_override("font_color", GOLD)
	return l

static func rule(f: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = GOLD
	r.custom_minimum_size = Vector2(0, maxf(1.0, round(2 * f)))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
