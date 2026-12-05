extends Control

## HUD compacto arriba a la izquierda: barras de vida, maná y experiencia + nivel, oro, mapa y posición.
## Dibujado con primitivas (sin emojis ni iconos de fuente) y escalado con UIScale para
## que se lea en el móvil. No captura toques (mouse_filter IGNORE).

const UIScale = preload("res://scripts/ui/UIScale.gd")

const BASE_WIDTH := 300.0
## Ancho mínimo para que quepan nivel, oro y mapa en una línea
const MIN_WIDTH := 240.0
const BAR_H := 13.0
## Barra de experiencia (más fina que vida/maná)
const EXP_BAR_H := 9.0
const FONT := 14.0
const PAD := 6.0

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
		return Color(0.82, 0.15, 0.15)
	if pct <= HP_WARN:
		return Color(0.9, 0.6, 0.1)
	return Color(0.2, 0.68, 0.28)

func _layout() -> void:
	ui_scale = UIScale.factor(get_viewport_rect().size)
	var vp := get_viewport_rect().size
	var f := ui_scale
	var w := width_override if width_override > 0.0 else minf(BASE_WIDTH * f, vp.x * 0.5)
	var h := PAD * f * 5 + BAR_H * f * 2 + EXP_BAR_H * f + FONT * f * 1.3
	position = Vector2(UIScale.MARGIN * f, UIScale.MARGIN * f)
	size = Vector2(w, h)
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

func _draw() -> void:
	var f := ui_scale
	var font := ThemeDB.fallback_font
	draw_style_box(_panel_style(f), Rect2(Vector2.ZERO, size))
	var x := PAD * f
	var w := size.x - PAD * f * 2
	var y := PAD * f
	var hp_pct := float(hp) / max_hp
	var hp_rect := Rect2(x, y, w, BAR_H * f)
	_bar(hp_rect, hp_pct, hp_color(hp_pct), "Vida %d/%d" % [hp, max_hp], font, f, 1.0, hp_trail)
	if hp > 0 and hp_pct <= HP_CRITICAL:
		var a := 0.45 + 0.45 * sin(_pulse)
		draw_rect(hp_rect.grow(2 * f), Color(1, 0.2, 0.2, a), false, maxf(2.0, 2.0 * f))
	y += BAR_H * f + PAD * f
	_bar(Rect2(x, y, w, BAR_H * f), float(mana) / max_mana, Color(0.2, 0.42, 0.9), "Mana %d/%d" % [mana, max_mana], font, f)
	y += BAR_H * f + PAD * f
	_bar(Rect2(x, y, w, EXP_BAR_H * f), float(xp) / max_xp, Color(0.85, 0.68, 0.12), "Exp %d/%d" % [xp, max_xp], font, f, EXP_BAR_H / BAR_H)
	y += EXP_BAR_H * f + PAD * f
	var fs := UIScale.font(FONT, f)
	draw_string(font, Vector2(x, y + fs), info_text(), HORIZONTAL_ALIGNMENT_LEFT, w, fs, Color(0.95, 0.9, 0.78))

func _bar(r: Rect2, pct: float, col: Color, label: String, font: Font, f: float, text_scale: float = 1.0, trail: float = 0.0) -> void:
	draw_rect(r, Color(0, 0, 0, 0.6))
	if trail > pct:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(trail, 0.0, 1.0), r.size.y)), Color(1.0, 0.85, 0.5, 0.75))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(pct, 0.0, 1.0), r.size.y)), col)
	draw_rect(r, Color(1, 1, 1, 0.5), false, maxf(1.0, f))
	var fs := UIScale.font(FONT * 0.8 * text_scale, f)
	var tp := r.position + Vector2(4 * f, r.size.y * 0.5 + fs * 0.36)
	draw_string_outline(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, fs, int(maxf(2.0, 3 * f * text_scale)), Color(0, 0, 0, 0.9))
	draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, fs, Color.WHITE)

static func _panel_style(f: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.12, 0.72)
	sb.border_color = Color(0.83, 0.69, 0.22, 0.8)
	sb.set_border_width_all(int(maxf(1.0, 2.0 * f)))
	sb.set_corner_radius_all(int(6 * f))
	return sb
