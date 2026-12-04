extends Node2D
class_name NPCEntity

## NPC o enemigo en el mapa: NPCs de ciudad (del JSON del mapa), enemigos locales
## (modo offline) y NPCs sincronizados del servidor (modo online).
## Dibujado con _draw para que sea barato en móvil.

var id: String = ""
var kind: String = "town"  # "town" | "enemy" | "synced"
var npc_type: String = ""
var display_name: String = ""
var grid_x: int = 0
var grid_y: int = 0
var hp: int = 1
var max_hp: int = 1
var level: int = 1
var hostile: bool = false
var is_alive: bool = true
var body_color: Color = Color("c9a46a")
var dialogue: Dictionary = {}
var stats: Dictionary = {}  # stats de combate offline (EnemyTypes.scaled)
var home: Vector2i = Vector2i.ZERO
var next_move_ms: int = 0
var next_attack_ms: int = 0
var _flash := 0.0
var heading: int = 0  # 0 Sur, 1 Norte, 2 Este, 3 Oeste (como Player.heading)

const TOWN_COLORS := {
	"banker": "d4af37", "blacksmith": "7a4a2a", "merchant": "2f7d4a", "alchemist": "7b3fa0",
	"trainer": "b0502a", "priest": "f2f2e6", "guard": "4a5f8a", "guide": "3f8fd6",
}

const SKIN_BY_TYPE := {
	"banker": "f5d0a9", "blacksmith": "c68642", "merchant": "e0ac69", "alchemist": "ffdeba",
	"trainer": "8d5524", "priest": "f5d0a9", "guard": "e0ac69", "guide": "ffdeba",
}

func setup_town(data: Dictionary) -> void:
	kind = "town"
	npc_type = str(data.get("type", "npc"))
	display_name = str(data.get("name", npc_type))
	dialogue = data.get("dialogue", {}) if data.get("dialogue") is Dictionary else {}
	body_color = Color("c9a46a")
	for key in TOWN_COLORS:
		if npc_type.begins_with(key):
			body_color = Color(TOWN_COLORS[key])
	set_grid(int(data.get("x", 0)), int(data.get("y", 0)))
	home = Vector2i(grid_x, grid_y)

func setup_enemy(type: String, lvl: int, x: int, y: int) -> void:
	kind = "enemy"
	npc_type = type
	level = lvl
	stats = EnemyTypes.scaled(type, lvl)
	display_name = str(stats.name)
	hp = int(stats.hp)
	max_hp = hp
	hostile = true
	body_color = Color(str(stats.color))
	home = Vector2i(x, y)
	set_grid(x, y)

## Datos del servidor (npc_spawned / npc_respawned / lista de game_joined)
func setup_synced(data: Dictionary) -> void:
	kind = "synced"
	id = str(data.get("instanceId", ""))
	npc_type = str(data.get("npcTypeId", ""))
	display_name = str(data.get("name", "NPC"))
	var st: Dictionary = data.get("stats", {}) if data.get("stats") is Dictionary else {}
	max_hp = int(st.get("maxHp", data.get("maxHp", 1)))
	hp = int(st.get("hp", data.get("hp", max_hp)))
	level = int(st.get("level", 1))
	var beh: Dictionary = data.get("behavior", {}) if data.get("behavior") is Dictionary else {}
	hostile = bool(beh.get("hostile", true))
	is_alive = bool(data.get("isAlive", true))
	body_color = _color_for_name(display_name, hostile)
	var pos: Dictionary = data.get("position", {}) if data.get("position") is Dictionary else {}
	set_grid(int(pos.get("x", 0)), int(pos.get("y", 0)))
	queue_redraw()

static func _color_for_name(n: String, is_hostile: bool) -> Color:
	var lower := n.to_lower()
	for key in EnemyTypes.STATS:
		if lower.contains(str(EnemyTypes.STATS[key].name).to_lower()):
			return Color(str(EnemyTypes.STATS[key].color))
	return Color("8a3030") if is_hostile else Color("e0d8c0")

func set_grid(x: int, y: int) -> void:
	grid_x = x
	grid_y = y
	position = Vector2(x, y) * GameConfig.TILE_SIZE

func move_to(x: int, y: int) -> void:
	face_towards(x, y)
	grid_x = x
	grid_y = y
	var tw := create_tween()
	tw.tween_property(self, "position", Vector2(x, y) * GameConfig.TILE_SIZE, 0.25)

func set_hp(value: int, new_max: int = -1) -> void:
	if new_max > 0:
		max_hp = new_max
	if value < hp:
		_flash = 0.25
	hp = clampi(value, 0, max_hp)
	queue_redraw()

func die() -> void:
	is_alive = false
	hp = 0
	queue_redraw()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.8)

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		queue_redraw()

## Mismo formato que el jugador (Player.gd): bloque de túnica con sombras y brillo,
## cabeza rectangular con color de piel y ojos de 2x2 que miran hacia `heading`.
func _draw() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	var flash := _flash > 0.0
	var humanoid := kind == "town" or not hostile
	var tunic := body_color if not flash else Color(1, 0.4, 0.4)
	var skin := skin_color() if humanoid else body_color.lightened(0.25)
	if flash:
		skin = Color(1, 0.6, 0.6)
	var size := Vector2(ts - 4, ts - 4)
	var o := Vector2(2, 2)
	# Sombra en el suelo
	draw_rect(Rect2(Vector2(4, ts - 6), Vector2(ts - 8, 4)), Color(0, 0, 0, 0.3))
	# Túnica con sombra lateral, inferior y brillo (como el jugador)
	draw_rect(Rect2(o, size), tunic)
	draw_rect(Rect2(o + Vector2(size.x - 4, size.y * 0.4), Vector2(4, size.y * 0.6)), tunic.darkened(0.4))
	draw_rect(Rect2(o + Vector2(0, size.y - 4), Vector2(size.x, 4)), tunic.darkened(0.5))
	var hl := tunic.lightened(0.3)
	hl.a = 0.4
	draw_rect(Rect2(o + Vector2(2, size.y * 0.4), Vector2(6, size.y * 0.3)), hl)
	# Cabeza
	var head_pos := o + Vector2(size.x * 0.075, size.y * 0.05)
	var head_size := Vector2(size.x * 0.85, size.y * 0.45)
	draw_rect(Rect2(head_pos, head_size), skin)
	_draw_headgear(head_pos, head_size)
	# Ojos según la dirección
	var eye_col := Color("d02020") if (hostile and kind != "town") else Color.BLACK
	for e in eye_offsets(heading):
		draw_rect(Rect2(head_pos + e, Vector2(2, 2)), eye_col)
	# Indicador de "se puede hablar": bocadillo con puntos sobre la cabeza
	if kind == "town":
		var b := Vector2(ts * 0.5, -ts * 0.42)
		draw_rect(Rect2(b - Vector2(7, 4), Vector2(14, 8)), Color.WHITE)
		draw_rect(Rect2(b - Vector2(6, 5), Vector2(12, 10)), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([b + Vector2(-3, 4), b + Vector2(1, 4), b + Vector2(-4, 8)]), Color.WHITE)
		for k in 3:
			draw_rect(Rect2(b + Vector2(-5 + k * 4, -1), Vector2(2, 2)), Color("3a2a10"))
	# Barra de vida (enemigos y NPCs del servidor)
	if kind != "town" and max_hp > 0:
		var w := ts * 0.8
		var p := Vector2(ts * 0.1, -ts * 0.08)
		draw_rect(Rect2(p, Vector2(w, 4)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p, Vector2(w * float(hp) / max_hp, 4)), Color("3fbf3f") if hp * 2 > max_hp else Color("d04030"))
	var font := ThemeDB.fallback_font
	var label := display_name if kind == "town" else "%s Nv%d" % [display_name, level]
	var fs := 9
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tpos := Vector2(ts * 0.5 - tw * 0.5, -ts * 0.15 if kind != "town" else -ts * 0.62)
	draw_string(font, tpos + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK)
	draw_string(font, tpos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffd34d") if kind == "town" else Color.WHITE)

## Posición de los ojos dentro de la cabeza (mismos valores que Player._update_eyes_direction)
static func eye_offsets(h: int) -> Array:
	match h:
		1: return [Vector2(4, 0), Vector2(10, 0)]
		2: return [Vector2(8, 4), Vector2(14, 4)]
		3: return [Vector2(0, 4), Vector2(6, 4)]
		_: return [Vector2(4, 6), Vector2(10, 6)]

func skin_color() -> Color:
	return Color(SKIN_BY_TYPE.get(_type_key(), "ffdeba"))

func _type_key() -> String:
	for key in TOWN_COLORS:
		if npc_type.begins_with(key):
			return key
	return ""

## Detalle en la cabeza para distinguir oficios (pelo, casco, capucha...)
func _draw_headgear(hp_: Vector2, hs: Vector2) -> void:
	if kind != "town":
		if hostile:  # orejas/cuernos simples para criaturas
			draw_rect(Rect2(hp_ + Vector2(0, -3), Vector2(4, 3)), body_color.darkened(0.3))
			draw_rect(Rect2(hp_ + Vector2(hs.x - 4, -3), Vector2(4, 3)), body_color.darkened(0.3))
		return
	match _type_key():
		"guard":  # casco metálico con cresta
			draw_rect(Rect2(hp_ + Vector2(-1, -2), Vector2(hs.x + 2, 4)), Color("9aa3ad"))
			draw_rect(Rect2(hp_ + Vector2(hs.x * 0.5 - 1, -5), Vector2(2, 3)), Color("c03030"))
		"priest":  # capucha
			draw_rect(Rect2(hp_ + Vector2(-1, -2), Vector2(hs.x + 2, 3)), Color("e6e0c8"))
			draw_rect(Rect2(hp_ + Vector2(-1, 0), Vector2(2, hs.y)), Color("e6e0c8"))
			draw_rect(Rect2(hp_ + Vector2(hs.x - 1, 0), Vector2(2, hs.y)), Color("e6e0c8"))
		"alchemist", "guide":  # sombrero puntiagudo
			var c := body_color.darkened(0.2)
			draw_rect(Rect2(hp_ + Vector2(-2, -1), Vector2(hs.x + 4, 2)), c)
			draw_colored_polygon(PackedVector2Array([hp_ + Vector2(3, -1), hp_ + Vector2(hs.x - 3, -1), hp_ + Vector2(hs.x * 0.5, -9)]), c)
		"banker", "merchant":  # gorro
			draw_rect(Rect2(hp_ + Vector2(1, -3), Vector2(hs.x - 2, 4)), body_color.darkened(0.35))
		"blacksmith":  # pelo oscuro y delantal
			draw_rect(Rect2(hp_, Vector2(hs.x, 2)), Color("2a1a10"))
			var ts := float(GameConfig.TILE_SIZE)
			draw_rect(Rect2(Vector2(ts * 0.3, ts * 0.55), Vector2(ts * 0.4, ts * 0.35)), Color("5a4a3a"))
		_:  # pelo
			draw_rect(Rect2(hp_, Vector2(hs.x, 2)), Color("6b4a2a"))

## Gira al NPC para mirar a una casilla (p. ej. al jugador al hablar)
func face_towards(x: int, y: int) -> void:
	var d := Vector2i(x - grid_x, y - grid_y)
	if d == Vector2i.ZERO:
		return
	if abs(d.x) > abs(d.y):
		heading = 2 if d.x > 0 else 3
	else:
		heading = 0 if d.y > 0 else 1
	queue_redraw()
