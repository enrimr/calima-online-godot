class_name NeighborView
extends Node2D

## Mundo continuo: jugadores, NPCs/monstruos y objetos del suelo junto al borde de los mapas
## contiguos ('neighbor_view' del servidor). Llegan ya en casillas del mapa actual (fuera de él:
## x/y negativas o más allá del ancho/alto). Solo se ven: no se puede interactuar con ellos.

var game_state: Node
var socket_client: Node
var view: Dictionary = {}

func _ready() -> void:
	z_index = 3
	if not game_state:
		game_state = get_node_or_null("/root/GameState")
	socket_client = get_node_or_null("/root/SocketClient")
	if socket_client:
		socket_client.on("neighbor_view", apply_view)

func _exit_tree() -> void:
	if socket_client:
		socket_client.off_target(self)

## Guarda la vista del servidor (la de otro mapa se ignora al pintar)
func apply_view(data) -> void:
	if typeof(data) != TYPE_DICTIONARY or not data.has("map"):
		return
	view = data
	queue_redraw()

## Entidades vigentes para el mapa actual: [{kind, x, y, label, hostile}]
func entries(current_map: String) -> Array:
	var out: Array = []
	if view.is_empty() or str(view.get("map", "")) != current_map:
		return out
	for p in view.get("players", []):
		out.append({"kind": "player", "x": int(p.get("x", 0)), "y": int(p.get("y", 0)), "label": str(p.get("username", "")), "hostile": false, "ghost": bool(p.get("isGhost", false))})
	for n in view.get("npcs", []):
		var beh = n.get("behavior", {})
		var hostile: bool = bool(beh.get("hostile", true)) if typeof(beh) == TYPE_DICTIONARY else true
		out.append({"kind": "npc", "x": int(n.get("x", 0)), "y": int(n.get("y", 0)), "label": str(n.get("name", "")), "hostile": hostile, "ghost": false})
	for it in view.get("items", []):
		out.append({"kind": "gold" if str(it.get("itemId", "")) == "GOLD" else "item", "x": int(it.get("x", 0)), "y": int(it.get("y", 0)), "label": "", "hostile": false, "ghost": false})
	return out

func _draw() -> void:
	if not game_state:
		return
	var ts := float(GameConfig.TILE_SIZE)
	var font := ThemeDB.fallback_font
	for e in entries(str(game_state.current_map)):
		var c := Vector2(e.x + 0.5, e.y + 0.5) * ts
		match e.kind:
			"player":
				var col := Color(0.35, 0.65, 1.0, 0.5 if e.ghost else 1.0)
				draw_circle(c + Vector2(0, ts * 0.1), ts * 0.32, col)
				draw_circle(c - Vector2(0, ts * 0.25), ts * 0.18, Color(0.98, 0.85, 0.7))
			"npc":
				draw_circle(c, ts * 0.33, Color(0.85, 0.25, 0.2) if e.hostile else Color(0.95, 0.75, 0.2))
			"gold":
				draw_circle(c, ts * 0.15, Color(1.0, 0.82, 0.1))
			_:
				draw_rect(Rect2(c - Vector2.ONE * ts * 0.15, Vector2.ONE * ts * 0.3), Color(0.8, 0.6, 1.0))
		if e.label != "" and font:
			draw_string(font, c + Vector2(-ts, ts * 0.75), e.label, HORIZONTAL_ALIGNMENT_CENTER, ts * 2, 10)
