extends Control

## HUD compacto arriba a la izquierda, igual que el del web: nivel, vida, maná, oro (mapa y posición si cabe) y experiencia.
## Dibujado con primitivas (sin emojis ni iconos de fuente) y escalado con UIScale para
## que se lea en el móvil. No captura toques (mouse_filter IGNORE).

const UIScale = preload("res://scripts/ui/UIScale.gd")

## Mismo diseño que el HUD del web (#minimalistHUD): una barra con
## [★ nivel] [vida] [maná] [oro] (+ mapa y posición si cabe) y debajo una barra fina de experiencia.
const BASE_WIDTH := 480.0
## Ancho mínimo para que nivel, vida, maná y oro quepan en una fila
const MIN_WIDTH := 220.0
## A partir de este ancho se muestran también mapa y posición
const WIDE_WIDTH := 420.0
const ROW_H := 22.0
const ROW_GAP := 4.0
## Barra de experiencia (más fina, sin texto)
const EXP_BAR_H := 4.0
const GAP := 4.0
const FONT := 12.0
const ICON := 12.0
const PAD := 5.0
## Alto total = alto de los botones de la barra superior (40)
const HEIGHT := PAD * 2 + ROW_H + ROW_GAP + EXP_BAR_H
const GOLD := Color(1, 0.84, 0)
const MANA_COLOR := Color(0.23, 0.51, 0.96)
const EXP_COLOR := Color(0.2, 0.83, 0.6)

var ui_scale := 1.0
## Ancho forzado por el layout del juego (0 = automático)
var width_override := 0.0
var hp := 0
var max_hp := 1
var mana := 0
var max_mana := 1
var xp := 0
var max_xp := 1
var level := 1
var gold := 0
var map_name := ""
var grid := Vector2i.ZERO
## Vida "fantasma" que baja con retraso tras recibir daño (como en WoW/FFXIV): deja ver cuánto has perdido
var hp_trail := 0.0
## Fase del parpadeo con vida crítica
var _pulse := 0.0

const HP_WARN := 0.5
const HP_CRITICAL := 0.25
## Velocidad a la que la barra retrasada alcanza a la vida real (fracción de vida máxima por segundo)
const TRAIL_SPEED := 0.6

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_layout()

func _process(delta: float) -> void:
	var pct := float(hp) / max_hp
	var redraw := false
	if hp_trail > pct:
		hp_trail = maxf(pct, hp_trail - TRAIL_SPEED * delta)
		redraw = true
	if hp > 0 and pct <= HP_CRITICAL:
		_pulse = fmod(_pulse + delta * 2.0, TAU)
		redraw = true
	if redraw:
		queue_redraw()

## Color de la barra de vida según el porcentaje: verde, ámbar o rojo
static func hp_color(pct: float) -> Color:
	if pct <= HP_CRITICAL:
		return Color(0.94, 0.27, 0.27)
	if pct <= HP_WARN:
		return Color(0.96, 0.62, 0.04)
	return Color(0.13, 0.77, 0.37)

func _layout() -> void:
	ui_scale = UIScale.factor(get_viewport_rect().size)
	var vp := get_viewport_rect().size
	var f := ui_scale
	var w := width_override if width_override > 0.0 else minf(BASE_WIDTH * f, vp.x * 0.5)
	position = Vector2(UIScale.MARGIN * f, UIScale.MARGIN * f)
	size = Vector2(w, HEIGHT * f)
	queue_redraw()

## Borde inferior del HUD (en píxeles de viewport) para colocar debajo el chat/diálogos
func bottom_y() -> float:
	return position.y + size.y

func update_stats(p_hp: int, p_max_hp: int, p_mana: int, p_max_mana: int, p_level: int, p_gold: int, p_map: String, p_grid: Vector2i, p_xp: int = 0, p_max_xp: int = 1) -> void:
	if [p_hp, p_max_hp, p_mana, p_max_mana, p_level, p_gold, p_map, p_grid, p_xp, p_max_xp] == [hp, max_hp, mana, max_mana, level, gold, map_name, grid, xp, max_xp]:
		return
	var new_pct := float(p_hp) / maxi(p_max_hp, 1)
	# Al curarse (o la primera vez) la barra retrasada salta; al recibir daño se queda y baja despacio
	if new_pct >= hp_trail or p_max_hp != max_hp:
		hp_trail = new_pct
	hp = p_hp; max_hp = maxi(p_max_hp, 1); mana = p_mana; max_mana = maxi(p_max_mana, 1)
	xp = p_xp; max_xp = maxi(p_max_xp, 1)
	level = p_level; gold = p_gold; map_name = p_map; grid = p_grid
	queue_redraw()

## Texto de la línea inferior (también usado por los tests)
func info_text() -> String:
	return "Nv %d   Oro %d   %s (%d, %d)" % [level, gold, map_name, grid.x, grid.y]

## ¿Hay sitio para mostrar también mapa y posición? (como el HUD web de escritorio)
func shows_location() -> bool:
	return size.x >= WIDE_WIDTH * ui_scale

func _draw() -> void:
	var f := ui_scale
	var font := ThemeDB.fallback_font
	draw_style_box(_panel_style(f), Rect2(Vector2.ZERO, size))
	var pad := PAD * f
	var row_h := ROW_H * f
	var gap := GAP * f
	var fs := UIScale.font(FONT, f)
	var x := pad
	var right := size.x - pad
	# Fila 1: [★ nivel] [vida] [maná] [oro] ([mapa] [posición] si hay sitio)
	x += _chip(Rect2(x, pad, 0, row_h), "star", str(level), font, fs, f) + gap
	var tail: Array = [["coin", str(gold)]]
	if shows_location():
		tail.append(["", map_name])
		tail.append(["pin", "%d,%d" % [grid.x, grid.y]])
	for i in range(tail.size() - 1, -1, -1):
		var cw := _chip_width(tail[i][0], tail[i][1], font, fs, f)
		right -= cw
		_chip(Rect2(right, pad, cw, row_h), tail[i][0], tail[i][1], font, fs, f)
		right -= gap
	var bar_w := maxf((right - x - gap) * 0.5, 0.0)
	var hp_pct := float(hp) / max_hp
	var hp_rect := Rect2(x, pad, bar_w, row_h)
	_bar(hp_rect, hp_pct, hp_color(hp_pct), "%d/%d" % [hp, max_hp], font, fs, f, hp_trail)
	if hp > 0 and hp_pct <= HP_CRITICAL:
		var a := 0.45 + 0.45 * sin(_pulse)
		draw_rect(hp_rect.grow(f), Color(1, 0.3, 0.3, a), false, maxf(1.5, 1.5 * f))
	_bar(Rect2(x + bar_w + gap, pad, bar_w, row_h), float(mana) / max_mana, MANA_COLOR, "%d/%d" % [mana, max_mana], font, fs, f)
	# Fila 2: barra fina de experiencia a todo el ancho (sin texto, como en el web móvil)
	var er := Rect2(pad, pad + row_h + ROW_GAP * f, size.x - pad * 2, EXP_BAR_H * f)
	draw_rect(er, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(er.position, Vector2(er.size.x * clampf(float(xp) / max_xp, 0.0, 1.0), er.size.y)), EXP_COLOR)

## Ancho de una "pastilla" (icono + valor)
func _chip_width(icon: String, text: String, font: Font, fs: int, f: float) -> float:
	var iw := (ICON * f + 3 * f) if icon != "" else 0.0
	return 5 * f * 2 + iw + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## Pastilla con icono dorado y valor (nivel, oro, mapa, posición). Devuelve su ancho.
func _chip(r: Rect2, icon: String, text: String, font: Font, fs: int, f: float) -> float:
	if r.size.x <= 0.0:
		r.size.x = _chip_width(icon, text, font, fs, f)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05)
	sb.border_color = Color(1, 0.84, 0, 0.2)
	sb.set_border_width_all(int(maxf(1.0, f)))
	sb.set_corner_radius_all(int(4 * f))
	draw_style_box(sb, r)
	var x := r.position.x + 5 * f
	var cy := r.position.y + r.size.y * 0.5
	if icon != "":
		_icon(icon, Vector2(x + ICON * f * 0.5, cy), ICON * f * 0.5)
		x += ICON * f + 3 * f
	draw_string(font, Vector2(x, cy + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD)
	return r.size.x

## Iconos dibujados con primitivas (equivalentes a los SVG del web)
func _icon(kind: String, c: Vector2, rad: float) -> void:
	match kind:
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * (rad if i % 2 == 0 else rad * 0.45))
			draw_colored_polygon(pts, GOLD)
		"coin":
			draw_circle(c, rad, GOLD)
			draw_circle(c, rad * 0.55, Color(0.7, 0.55, 0.05))
		"pin":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-rad * 0.6, -rad * 0.1), c + Vector2(rad * 0.6, -rad * 0.1), c + Vector2(0, rad)]), Color(0.94, 0.27, 0.27))
			draw_circle(c + Vector2(0, -rad * 0.3), rad * 0.62, Color(0.94, 0.27, 0.27))
			draw_circle(c + Vector2(0, -rad * 0.3), rad * 0.25, Color.WHITE)

func _bar(r: Rect2, pct: float, col: Color, label: String, font: Font, fs: int, f: float, trail: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.5)
	sb.set_corner_radius_all(int(4 * f))
	draw_style_box(sb, r)
	if trail > pct:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(trail, 0.0, 1.0), r.size.y)), Color(1.0, 0.85, 0.5, 0.6))
	var fill := Rect2(r.position, Vector2(r.size.x * clampf(pct, 0.0, 1.0), r.size.y))
	if fill.size.x > 0.0:
		var fb := StyleBoxFlat.new()
		fb.bg_color = col
		fb.set_corner_radius_all(int(mini(4 * f, fill.size.x * 0.5)))
		draw_style_box(fb, fill)
		# Brillo superior: imita el degradado de las barras del web
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.4)), Color(1, 1, 1, 0.12))
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.36)
	draw_string_outline(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(maxf(2.0, 3 * f)), Color(0, 0, 0, 0.8))
	draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

static func _panel_style(f: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.88)
	sb.border_color = Color(1, 0.84, 0, 0.6)
	sb.set_border_width_all(int(maxf(1.0, f)))
	sb.set_corner_radius_all(int(6 * f))
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = int(4 * f)
	return sb

## Botón cuadrado de la barra superior con el estilo de .hud-quick-btn del web:
## fondo oscuro, borde dorado e icono dibujado (sin texto).
static func style_top_button(btn: Button, icon: String, tip: String) -> void:
	btn.text = ""
	btn.tooltip_text = tip
	btn.set_meta("hud_icon", icon)
	btn.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 0.84, 0, 0.2) if st == "pressed" else Color(0.02, 0.03, 0.05, 0.88)
		sb.border_color = GOLD if st in ["pressed", "hover"] else Color(1, 0.84, 0, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		if st == "focus":
			sb.draw_center = false
			sb.border_color = Color(0, 0, 0, 0)
		btn.add_theme_stylebox_override(st, sb)
	if not btn.draw.is_connected(_draw_top_icon.bind(btn)):
		btn.draw.connect(_draw_top_icon.bind(btn))
	btn.resized.connect(btn.queue_redraw)

static func _draw_top_icon(btn: Button) -> void:
	var c := btn.size * 0.5
	var r := minf(btn.size.x, btn.size.y) * 0.24
	var w := maxf(2.0, r * 0.22)
	match String(btn.get_meta("hud_icon", "")):
		"menu":  # tres rayas
			for i in [-1, 0, 1]:
				btn.draw_line(c + Vector2(-r, i * r * 0.7), c + Vector2(r, i * r * 0.7), GOLD, w)
		"bag":  # bolsa/mochila
			var body := Rect2(c + Vector2(-r * 0.85, -r * 0.35), Vector2(r * 1.7, r * 1.35))
			btn.draw_rect(body, GOLD, false, w)
			btn.draw_arc(c + Vector2(0, -r * 0.35), r * 0.45, PI, TAU, 10, GOLD, w)
			btn.draw_line(c + Vector2(-r * 0.85, r * 0.15), c + Vector2(r * 0.85, r * 0.15), GOLD, w)
		"spell":  # destello de cuatro puntas
			var pts := PackedVector2Array()
			for i in 8:
				var a := -PI / 2 + i * PI / 4
				pts.append(c + Vector2(cos(a), sin(a)) * (r * 1.05 if i % 2 == 0 else r * 0.3))
			btn.draw_colored_polygon(pts, GOLD)
