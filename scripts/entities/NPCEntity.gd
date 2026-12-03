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

const TOWN_COLORS := {
	"banker": "d4af37", "blacksmith": "7a4a2a", "merchant": "2f7d4a", "alchemist": "7b3fa0",
	"trainer": "b0502a", "priest": "f2f2e6", "guard": "4a5f8a", "guide": "3f8fd6",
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

func _draw() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	var c := Vector2(ts * 0.5, ts * 0.55)
	var col := body_color if _flash <= 0.0 else Color(1, 0.4, 0.4)
	draw_circle(Vector2(ts * 0.5, ts * 0.9), ts * 0.3, Color(0, 0, 0, 0.25))  # sombra
	if kind == "town":
		# Figura humanoide: túnica + cabeza
		draw_rect(Rect2(c + Vector2(-ts * 0.25, -ts * 0.05), Vector2(ts * 0.5, ts * 0.42)), col)
		draw_circle(c + Vector2(0, -ts * 0.2), ts * 0.17, Color("f0c8a0"))
		draw_circle(c + Vector2(0, -ts * 0.62), ts * 0.12, Color("ffd34d"))  # indicador "hablar"
	else:
		draw_circle(c, ts * 0.33, col)
		draw_circle(c + Vector2(-ts * 0.12, -ts * 0.08), ts * 0.06, Color.WHITE)
		draw_circle(c + Vector2(ts * 0.12, -ts * 0.08), ts * 0.06, Color.WHITE)
		var eye := Color("d02020") if hostile else Color.BLACK
		draw_circle(c + Vector2(-ts * 0.12, -ts * 0.08), ts * 0.03, eye)
		draw_circle(c + Vector2(ts * 0.12, -ts * 0.08), ts * 0.03, eye)
		if max_hp > 0:
			var w := ts * 0.8
			var p := Vector2(ts * 0.1, -ts * 0.08)
			draw_rect(Rect2(p, Vector2(w, 4)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(p, Vector2(w * float(hp) / max_hp, 4)), Color("3fbf3f") if hp * 2 > max_hp else Color("d04030"))
	var font := ThemeDB.fallback_font
	var label := display_name if kind == "town" else "%s Nv%d" % [display_name, level]
	var fs := 9
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tpos := Vector2(ts * 0.5 - tw * 0.5, -ts * 0.15 if kind != "town" else -ts * 0.2)
	draw_string(font, tpos + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK)
	draw_string(font, tpos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffd34d") if kind == "town" else Color.WHITE)
