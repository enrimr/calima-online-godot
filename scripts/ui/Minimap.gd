extends Control

## Minimapa (js/ui/Minimap.js): terreno del mapa actual a escala, con el jugador (amarillo),
## otros jugadores (azul), NPCs de ciudad (verde), enemigos (rojo) y portales (morado).
## Tecla M o tocarlo para mostrar/ocultar.

const UIScale = preload("res://scripts/ui/UIScale.gd")
const WebStyle = preload("res://scripts/ui/WebStyle.gd")
## Lado en píxeles de diseño: contenido para no comerse la pantalla en vertical
const SIZE := 130.0
## Marco como #minimapCanvas del web: fondo negro, borde dorado 2px, esquinas de 5px
const FRAME_PAD := 4.0

var game_state: Node
var _tex: ImageTexture = null
var _map_ref: Array = []
var collapsed := false
## Una ventana (inventario, chat, diálogo) ocupa su sitio: no se dibuja ni recibe toques
var covered := false:
	set(v):
		if covered != v:
			covered = v
			mouse_filter = Control.MOUSE_FILTER_IGNORE if v else Control.MOUSE_FILTER_STOP
			queue_redraw()

func _ready() -> void:
	game_state = get_node_or_null("/root/GameState")
	mouse_filter = Control.MOUSE_FILTER_STOP

## Lado del minimapa en píxeles de pantalla
func side() -> float:
	return (40.0 if collapsed else SIZE) * UIScale.factor(get_viewport_rect().size)

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		collapsed = not collapsed
		size = Vector2.ONE * side()
		accept_event()
		queue_redraw()

func _rebuild() -> void:
	_map_ref = game_state.map
	var h := _map_ref.size()
	var w: int = _map_ref[0].size() if h > 0 else 0
	if w == 0:
		_tex = null
		return
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row: Array = _map_ref[y]
		for x in w:
			img.set_pixel(x, y, WorldMaps.tile_color(int(row[x])))
	_tex = ImageTexture.create_from_image(img)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if covered or not game_state or game_state.map.is_empty():
		return
	var s := side()
	size = Vector2.ONE * s
	var f := UIScale.factor(get_viewport_rect().size)
	draw_style_box(WebStyle.box(Color(0, 0, 0, 0.85), WebStyle.GOLD, 2.0, 5.0, 0.0, f), Rect2(Vector2.ZERO, size))
	if collapsed:
		var fs := int(s * 0.45)
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((s - tw) * 0.5, s * 0.5 + fs * 0.36), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WebStyle.GOLD)
		return
	var pad := FRAME_PAD * f
	s -= pad * 2.0
	if not is_same(_map_ref, game_state.map):
		_rebuild()
	if not _tex:
		return
	var mw: float = _tex.get_width()
	var mh: float = _tex.get_height()
	var k := minf(s / mw, s / mh)
	var off := (size - Vector2(mw, mh) * k) * 0.5
	draw_texture_rect(_tex, Rect2(off, Vector2(mw, mh) * k), false, Color(1, 1, 1, 0.9))
	var dot := maxf(2.0, k * 1.2)
	for p in game_state.map_layers.get("portals", []):
		if p is Dictionary and p.has("x"):
			draw_circle(off + (Vector2(p.x, p.y) + Vector2(0.5, 0.5)) * k, dot, Color("a855f7"))
	for n in game_state.npcs:
		if is_instance_valid(n):
			draw_circle(off + (Vector2(n.grid_x, n.grid_y) + Vector2(0.5, 0.5)) * k, dot, Color("22c55e"))
	var foes: Array = game_state.enemies + game_state.synced_npcs.values()
	for e in foes:
		if is_instance_valid(e) and e.is_alive:
			draw_circle(off + (Vector2(e.grid_x, e.grid_y) + Vector2(0.5, 0.5)) * k, dot, Color("ef4444"))
	for op in game_state.online_players.values():
		if is_instance_valid(op):
			draw_circle(off + (Vector2(op.grid_x, op.grid_y) + Vector2(0.5, 0.5)) * k, dot, Color("3b82f6"))
	var pl = game_state.player
	if pl:
		draw_circle(off + (Vector2(pl.grid_x, pl.grid_y) + Vector2(0.5, 0.5)) * k, dot * 1.6, Color("facc15"))
