extends RefCounted

## Escala de la interfaz (HUD, chat, diálogos de NPC, menús) para que el texto y los
## botones tengan un tamaño legible y "tocable" en el móvil.
## El juego usa un viewport de diseño de 1280x832 con stretch "viewport": en un móvil
## todo se reduce a menos de la mitad. Calculamos cuántos píxeles CSS (web) o
## independientes de densidad (nativo) mide un píxel de diseño y compensamos.
## Uso: const UIScale = preload("res://scripts/ui/UIScale.gd")

const MIN_SCALE := 1.0
const MAX_SCALE := 3.0
## Margen libre alrededor de los paneles (en píxeles de diseño, antes de escalar)
const MARGIN := 10.0

## Forzar una escala concreta (tests). 0 = automática.
static var override_scale := 0.0

## Píxeles reales (CSS / dp) por píxel de diseño en el lado corto de la pantalla.
static func _real_px_per_design_px(vp: Vector2) -> float:
	var vp_short := minf(vp.x, vp.y)
	if vp_short <= 0.0:
		return 1.0
	if OS.has_feature("web"):
		var css_short = JavaScriptBridge.eval("Math.min(window.innerWidth, window.innerHeight)", true)
		if typeof(css_short) in [TYPE_INT, TYPE_FLOAT] and float(css_short) > 0.0:
			return float(css_short) / vp_short
		return 1.0
	var ws := DisplayServer.window_get_size()
	var win_short := float(mini(ws.x, ws.y))
	if win_short <= 0.0:
		return 1.0
	var density := maxf(1.0, DisplayServer.screen_get_dpi() / 160.0) if OS.has_feature("mobile") else 1.0
	return win_short / density / vp_short

## Factor por el que multiplicar tamaños de fuente/botones de diseño.
static func factor(vp: Vector2) -> float:
	if override_scale > 0.0:
		return override_scale
	var ratio := _real_px_per_design_px(vp)
	if ratio >= 1.0:
		return MIN_SCALE
	return clampf(1.0 / ratio, MIN_SCALE, MAX_SCALE)

## Tamaño de fuente escalado
static func font(base: float, f: float) -> int:
	return int(round(base * f))

## Tema con tamaños de fuente escalados para paneles de UI (chat, diálogos, menú)
static func make_theme(f: float, base_font := 15.0) -> Theme:
	var t := Theme.new()
	var fs := font(base_font, f)
	t.default_font_size = fs
	for type in ["Button", "Label", "LineEdit"]:
		t.set_font_size("font_size", type, fs)
	for item in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		t.set_font_size(item, "RichTextLabel", fs)
	return t

## Altura mínima de un botón táctil (en píxeles de viewport)
static func touch_height(f: float) -> float:
	return 40.0 * f
