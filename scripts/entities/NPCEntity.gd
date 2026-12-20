extends Node2D
class_name NPCEntity

## NPC o enemigo en el mapa: NPCs de ciudad (del JSON del mapa), enemigos locales
## (modo offline) y NPCs sincronizados del servidor (modo online).
## Dibujado con _draw para que sea barato en móvil.

var id: String = ""
var kind: String = "town"  # "town" | "enemy" | "synced"
var npc_type: String = ""
var display_name: String = ""
## Mascota de un Domador: nombre del dueño ("" si es salvaje). No se ataca.
var pet_owner: String = ""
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
var look: String = ""  # aspecto: rol de ciudad o tipo de enemigo (ver resolve_look)
var variant: int = 0  # pelaje del caballo / color del pájaro (campo variant del servidor)
var heading: int = 0  # 0 Sur, 1 Norte, 2 Este, 3 Oeste (como Player.heading)

# --- Animación procedimental (paridad con js/graphics/renderers/EnemyAnimator.js) ---
const MOVE_DURATION := 0.28    # s para cruzar una casilla
const HIT_DURATION := 0.26     # s de destello/retroceso
const ATTACK_DURATION := 0.32  # s de embestida
const TELEPORT_DISTANCE := 2.5 # más casillas que esto = aparece directamente
## Estilo de movimiento por aspecto del monstruo (el resto camina)
const MOTION_BY_LOOK := {
	"bat": "hover", "elemental": "hover", "dragon": "hover", "great_dragon": "hover", "magma_dragon": "hover", "wyrmling": "hover",
	"slime": "blob", "spider": "scuttle", "giant_lizard": "scuttle", "tibicena": "gallop", "scorpion": "scuttle", "crab": "scuttle",
	"wolf": "gallop", "bear": "gallop", "mountain_goat": "gallop", "majorera_goat": "gallop", "camel": "gallop", "monoloco": "gallop",
	"horse": "gallop", "sheep": "gallop", "chicken": "scuttle", "worm": "blob", "bird": "fly",
}
const FLIGHT_MIN := 0.9          # s de vuelo de un pájaro (más largo cuanto más lejos)
const FLIGHT_PER_TILE := 0.09
const FLIGHT_HEIGHT := 48.0      # px de altura máxima del vuelo
var _fly_t := 1.0                # progreso 0..1 del vuelo
var _fly_dur := FLIGHT_MIN
var _move_from := Vector2.ZERO  # en casillas
var _move_to := Vector2.ZERO
var _move_t := 1.0              # progreso 0..1 del paso actual
var _steps := 0
var _hit_t := 1.0               # progreso 0..1 del golpe recibido
var _attack_t := 1.0            # progreso 0..1 de la embestida
var _attack_dir := Vector2.ZERO
var _anim_time := 0.0
var _phase := 0.0               # desfase para que no respiren todos a la vez
## Pose del frame: offset (px), rotación, escala, sombra y destello 0..1
var pose := {"offset": Vector2.ZERO, "rotation": 0.0, "scale": Vector2.ONE, "shadow": 1.0, "flash": 0.0, "moving": false}
var _pose_xf := Transform2D.IDENTITY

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
	look = resolve_look(kind, npc_type, display_name, false)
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
	look = resolve_look(kind, npc_type, display_name, true)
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
	var pet_of = data.get("petOf")
	pet_owner = str(pet_of.get("name", "?")) if pet_of is Dictionary else ""
	# El servidor indica el dibujo (campo look: "orc", "wolf"...), igual que la web
	var server_look := str(data.get("look", "")) if data.get("look") != null else ""
	if EnemyTypes.STATS.has(server_look):
		look = server_look
		body_color = Color(str(EnemyTypes.STATS[server_look].color))
	else:
		body_color = _color_for_name(display_name, hostile)
		look = resolve_look(kind, npc_type, display_name, hostile)
	variant = look_variant(look, data.get("variant"), id)
	var pos: Dictionary = data.get("position", {}) if data.get("position") is Dictionary else {}
	set_grid(int(pos.get("x", 0)), int(pos.get("y", 0)))
	queue_redraw()

## Pelajes de caballo [cuerpo, crin y cola, manchas o ""] y colores de pájaro [cuerpo, pecho, pico].
## Mismas tablas que la web (GodotEnemySprites.js) y LOOK_VARIANTS del servidor.
const HORSE_COATS := [
	["8a5a32", "3a2618", ""], ["2a2420", "141010", ""], ["e4e0d8", "a8a098", ""],
	["b0602a", "7a3a18", ""], ["d8b060", "f2ead0", ""], ["f0ece4", "3a2618", "7a4a28"],
]
const BIRD_COLORS := [
	["8a6a4a", "e8d8c0", "e0a020"], ["c02828", "e86a5a", "f0b020"], ["3a6ac8", "e8eef8", "e0a020"],
	["e8c020", "f8ec90", "e08020"], ["2a2a2a", "3e3a36", "f0a020"], ["4a9a3a", "c8e8a0", "e0a020"],
	["7a6a5a", "e06a30", "d09030"],
]

## FNV-1a de 32 bits (igual que el servidor y la web)
static func hash_string(s: String) -> int:
	var h := 2166136261
	for i in s.length():
		h = h ^ s.unicode_at(i)
		h = (h * 16777619) & 0xFFFFFFFF
	return h

## Variante del dibujo: la del servidor o, si falta, la deducida del instanceId
static func look_variant(lk: String, server_variant, instance_id: String) -> int:
	var n := HORSE_COATS.size() if lk == "horse" else (BIRD_COLORS.size() if lk == "bird" else 0)
	if n == 0:
		return 0
	if server_variant is int or server_variant is float:
		return posmod(int(server_variant), n)
	return hash_string(instance_id) % n

static func _color_for_name(n: String, is_hostile: bool) -> Color:
	var lower := n.to_lower()
	for key in EnemyTypes.STATS:
		if lower.contains(str(EnemyTypes.STATS[key].name).to_lower()):
			return Color(str(EnemyTypes.STATS[key].color))
	return Color("8a3030") if is_hostile else Color("e0d8c0")

func set_grid(x: int, y: int) -> void:
	grid_x = x
	grid_y = y
	_move_from = Vector2(x, y)
	_move_to = _move_from
	_move_t = 1.0
	position = _move_to * GameConfig.TILE_SIZE

func move_to(x: int, y: int) -> void:
	if x == grid_x and y == grid_y:
		return
	face_towards(x, y)
	grid_x = x
	grid_y = y
	var cur := position / float(GameConfig.TILE_SIZE)
	var dest := Vector2(x, y)
	# Pájaros: despegan, cruzan por el aire y aterrizan en el destino
	if motion_style(look) == "fly" and cur.distance_to(dest) > 1.5:
		_move_from = cur
		_move_to = dest
		_move_t = 1.0
		_fly_t = 0.0
		_fly_dur = maxf(FLIGHT_MIN, cur.distance_to(dest) * FLIGHT_PER_TILE)
		return
	if cur.distance_to(dest) > TELEPORT_DISTANCE:
		set_grid(x, y)  # reaparece lejos: sin deslizarse
		return
	_move_from = cur
	_move_to = dest
	_move_t = 0.0
	_steps += 1

func set_hp(value: int, new_max: int = -1) -> void:
	if new_max > 0:
		max_hp = new_max
	if value < hp:
		_flash = HIT_DURATION
		_hit_t = 0.0
	hp = clampi(value, 0, max_hp)
	queue_redraw()

## El NPC ataca a la casilla (x, y): se echa atrás y se lanza hacia ella
func play_attack(x: int, y: int) -> void:
	if _attack_t < 1.0:
		return  # ya está embistiendo
	var d := Vector2(x - grid_x, y - grid_y)
	if d == Vector2.ZERO:
		return
	_attack_dir = d.normalized()
	_attack_t = 0.0
	face_towards(x, y)

func die() -> void:
	is_alive = false
	hp = 0
	queue_redraw()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.8)

static func motion_style(lk: String) -> String:
	return MOTION_BY_LOOK.get(lk, "walk")

static func _ease_in_out(t: float) -> float:
	return 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0

func _ready() -> void:
	_phase = float(hash(id if id != "" else str(get_instance_id())) % 1000) / 1000.0 * TAU

func _process(delta: float) -> void:
	_anim_time += delta
	if _move_t < 1.0:
		_move_t = minf(1.0, _move_t + delta / MOVE_DURATION)
		position = _move_from.lerp(_move_to, _ease_in_out(_move_t)) * GameConfig.TILE_SIZE
	if _fly_t < 1.0:
		_fly_t = minf(1.0, _fly_t + delta / _fly_dur)
		position = _move_from.lerp(_move_to, _ease_in_out(_fly_t)) * GameConfig.TILE_SIZE
	if _hit_t < 1.0:
		_hit_t = minf(1.0, _hit_t + delta / HIT_DURATION)
	if _attack_t < 1.0:
		_attack_t = minf(1.0, _attack_t + delta / ATTACK_DURATION)
	if _flash > 0.0:
		_flash -= delta
		# Destello rojo que se apaga (sin tocar modulate, que usa la animación de muerte)
		self_modulate = Color.WHITE.lerp(Color(1, 0.45, 0.45), clampf(_flash / HIT_DURATION, 0.0, 1.0))
	if is_alive and is_visible_in_tree():
		update_pose()
		queue_redraw()

## Calcula la pose del frame (respiración, paso según el estilo, embestida y golpe)
func update_pose() -> void:
	var lk := look if look != "" else resolve_look(kind, npc_type, display_name, hostile)
	var style := motion_style(lk)
	var t := _anim_time
	var off := Vector2.ZERO
	var rot := 0.0
	var sc := Vector2.ONE
	var shadow := 1.0
	var facing := -1.0 if heading == 3 else 1.0
	# Reposo: respiración / flotación
	var breath := sin(t * TAU / 1.7 + _phase)
	match style:
		"hover":
			off.y = -4.0 + sin(t * TAU / 0.9 + _phase) * 2.5
			sc.x = 1.0 + sin(t * TAU / 0.25 + _phase) * 0.06  # aleteo
			shadow = 0.7
		"blob":
			sc = Vector2(1.0 - breath * 0.05, 1.0 + breath * 0.06)
		_:
			sc = Vector2(1.0 - breath * 0.012, 1.0 + breath * 0.025)
	# Paso entre casillas
	var moving := _move_t < 1.0
	if moving:
		var p := _move_t
		var arc := sin(p * PI)
		var step_sign := 1.0 if _steps % 2 else -1.0
		match style:
			"walk":
				off.y -= arc * 3.0
				rot = step_sign * arc * 0.09
			"gallop":
				off.y -= arc * 4.0
				rot = -facing * sin(p * TAU) * 0.1
				sc *= Vector2(1.0 + arc * 0.06, 1.0 - arc * 0.04)
			"scuttle":
				off.y -= absf(sin(p * PI * 4.0)) * 1.5
				off.x += sin(p * PI * 8.0) * 0.8
			"blob":  # se aplasta, salta y aterriza estirado
				var squash := sin(p * TAU)
				off.y -= arc * 6.0
				sc *= Vector2(1.0 - squash * 0.12, 1.0 + squash * 0.15)
			"hover":
				rot = facing * arc * 0.12
		if style != "hover":
			shadow = 1.0 - arc * 0.15
	# Vuelo de pájaro: arco de altura, aleteo rápido y sombra pequeña
	if _fly_t < 1.0:
		var lift := sin(_fly_t * PI)
		off.y -= lift * FLIGHT_HEIGHT
		sc.y *= 1.0 + sin(t * 22.0) * 0.25 * minf(1.0, lift * 4.0)
		rot = -facing * 0.15 * lift
		shadow = maxf(0.3, 1.0 - lift * 0.7)
		moving = true
	# Embestida al atacar: se echa atrás un poco y luego se lanza
	if _attack_t < 1.0:
		var ap := _attack_t
		var lunge := -sin(ap / 0.3 * PI / 2.0) * 0.35 if ap < 0.3 else sin((ap - 0.3) / 0.7 * PI)
		off += _attack_dir * lunge * 8.0
		rot += _attack_dir.x * lunge * 0.12
	# Golpe recibido: temblor y aplastamiento
	var flash := 0.0
	if _hit_t < 1.0:
		var k := 1.0 - _hit_t
		flash = k
		off.x += sin(_hit_t * PI * 6.0) * 2.5 * k
		sc *= Vector2(1.0 + 0.06 * k, 1.0 - 0.08 * k)
	pose = {"offset": off, "rotation": rot, "scale": sc, "shadow": shadow, "flash": flash, "moving": moving}
	# Pivote en los pies para que respire/se aplaste desde el suelo
	var ts := float(GameConfig.TILE_SIZE)
	var pivot := Vector2(ts * 0.5, ts - 2.0)
	_pose_xf = Transform2D(rot, sc, 0.0, pivot + off) * Transform2D(0.0, -pivot)

## draw_set_transform compuesto con la pose del frame
func _set_body_transform(pos: Vector2 = Vector2.ZERO, rot: float = 0.0, sc: Vector2 = Vector2.ONE) -> void:
	draw_set_transform_matrix(_pose_xf * Transform2D(rot, sc, 0.0, pos))

## Aspecto según quién es: cada oficio de ciudad lleva su ropa y herramienta
## (casco y lanza el guardia, mandil y martillo el herrero...) y cada enemigo
## tiene su propia silueta (cuadrúpedos, arañas, murciélagos, limos, gólems...).
## Todo con primitivas de _draw para que siga siendo barato en móvil.
func _draw() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	# Sombra en el suelo (se queda abajo y se encoge al saltar/volar)
	var sw: float = (ts - 8) * float(pose.shadow)
	var sx: float = ts * 0.5 + pose.offset.x * 0.5 - sw * 0.5
	draw_rect(Rect2(Vector2(sx, ts - 6), Vector2(sw, 4)), Color(0, 0, 0, 0.3))
	_set_body_transform()
	var lk := look
	if lk == "":
		lk = resolve_look(kind, npc_type, display_name, hostile)
	if lk == "bonfire":
		_draw_bonfire(ts)
	elif CREATURE_LOOKS.has(lk):
		_draw_creature(lk)
	else:
		_draw_person(lk)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
	if pet_owner != "":
		label = "%s de %s" % [display_name, pet_owner]
	var fs := 9
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tpos := Vector2(ts * 0.5 - tw * 0.5, -ts * 0.15 if kind != "town" else -ts * 0.62)
	draw_string(font, tpos + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK)
	var label_color := Color("ffd34d") if kind == "town" else Color.WHITE
	if pet_owner != "":
		label_color = Color("4ade80")
	draw_string(font, tpos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, label_color)

## Aspecto visual de un NPC: rol de ciudad ("guard", "priest"...), tipo de enemigo
## de EnemyTypes ("wolf", "dragon"...) o "" (aldeano / criatura genérica).
static func resolve_look(k: String, type: String, n: String, is_hostile: bool) -> String:
	var t := type.to_lower()
	if EnemyTypes.STATS.has(t):
		return t
	var lower := n.to_lower()
	if k != "town":
		# Primero el nombre más largo ("Troll de montaña" antes que "Troll")
		var best := ""
		var best_len := 0
		for key in EnemyTypes.STATS:
			var en := str(EnemyTypes.STATS[key].name).to_lower()
			for cand in [en, str(key).replace("_", " "), str(key)]:
				if (lower.contains(cand) or t.contains(str(key))) and cand.length() > best_len:
					best = str(key)
					best_len = cand.length()
		if best != "":
			return best
	for key in ROLE_BY_PREFIX:
		if t.begins_with(key):
			return ROLE_BY_PREFIX[key]
	for word in ROLE_BY_NAME:
		if lower.contains(word):
			return ROLE_BY_NAME[word]
	return "monster" if (is_hostile and k != "town") else ""

const ROLE_BY_PREFIX := {
	"banker": "banker", "blacksmith": "blacksmith", "merchant": "merchant", "alchemist": "alchemist",
	"trainer": "trainer", "training": "trainer", "priest": "priest", "guard": "guard", "guide": "guide",
	"bonfire": "bonfire",
	"recruiter_kingdom": "recruiter_kingdom", "recruiter_armada": "recruiter_armada", "recruiter": "recruiter_kingdom",
}
const ROLE_BY_NAME := {
	"banquer": "banker", "herrer": "blacksmith", "mercader": "merchant", "alquimist": "alchemist",
	"maestro": "trainer", "entrenador": "trainer", "sacerdot": "priest", "clérigo": "priest", "clerigo": "priest",
	"guardia": "guard", "guía": "guide", "guia": "guide", "capitán": "recruiter_kingdom", "almirante": "recruiter_armada",
}
const CREATURE_LOOKS := ["horse", "chicken", "bird", "worm", "cow", "sheep", "wolf", "bear", "mountain_goat", "spider", "bat", "slime", "dragon", "great_dragon", "lion", "monoloco", "elemental", "cave_golem", "skeleton", "scorpion", "crab", "wyrmling", "magma_dragon", "giant_lizard", "majorera_goat", "camel", "tibicena", "guayota", "monster"]

## Ropa y piel por rol/raza: [túnica, piel]
const PERSON_COLORS := {
	"banker": ["34344a", "f5d0a9"], "blacksmith": ["7a4a2a", "c68642"], "merchant": ["2f7d4a", "e0ac69"],
	"alchemist": ["6b2f90", "ffdeba"], "trainer": ["c0502a", "8d5524"], "priest": ["f2f2e6", "f5d0a9"],
	"guard": ["8a929c", "e0ac69"], "guide": ["3f6fa6", "ffdeba"], "recruiter_kingdom": ["2d4fa0", "f5d0a9"],
	"recruiter_armada": ["1f2f55", "c68642"],
	"goblin": ["6b5030", "4f8a3a"], "orc": ["4a3a2a", "3f6b2a"], "bandit": ["3a3028", "e0ac69"],
	"troll": ["5a4630", "5d7052"], "cave_troll": ["3a3a30", "4c5a48"], "mountain_troll": ["e8eef2", "52625a"],
	"mountain_giant": ["6a5038", "c9a27a"], "demon": ["2a1018", "8a1c2b"], "ancient_guardian": ["c8a640", "c8a640"],
}
## Escala de la silueta humanoide (los grandes desbordan un poco la casilla)
const PERSON_SCALE := {
	"goblin": 0.72, "orc": 1.05, "troll": 1.18, "cave_troll": 1.12, "mountain_troll": 1.2,
	"mountain_giant": 1.3, "ancient_guardian": 1.12, "demon": 1.05,
}

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)

func _poly(pts: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), c)

## Humanoide de frente (mismo formato que el jugador) con ropa y accesorios del rol.
## Hoguera (NPC `bonfire`): piedras, troncos cruzados, espada clavada y llama
func _draw_bonfire(ts: float) -> void:
	var cx := ts * 0.5
	var base := ts * 0.82
	draw_circle(Vector2(cx, base - ts * 0.2), ts * 0.55, Color(1.0, 0.6, 0.2, 0.18))
	for i in 6:
		var ang := PI * float(i) / 5.0
		draw_circle(Vector2(cx + cos(ang) * ts * 0.36, base - sin(ang) * ts * 0.06), ts * 0.07, Color("6b6b6b"))
	draw_line(Vector2(cx - ts * 0.3, base), Vector2(cx + ts * 0.22, base - ts * 0.12), Color("5a3a1e"), ts * 0.11)
	draw_line(Vector2(cx + ts * 0.3, base), Vector2(cx - ts * 0.22, base - ts * 0.12), Color("5a3a1e"), ts * 0.11)
	draw_line(Vector2(cx, base - ts * 0.08), Vector2(cx, base - ts * 0.72), Color("c9ccd3"), ts * 0.05)
	draw_line(Vector2(cx - ts * 0.1, base - ts * 0.6), Vector2(cx + ts * 0.1, base - ts * 0.6), Color("8a6a2a"), ts * 0.05)
	for fl in [[Color("ff5a1f"), 0.26, 0.55], [Color("ffb02e"), 0.18, 0.42], [Color("fff2a8"), 0.09, 0.26]]:
		var w: float = fl[1]
		var h: float = fl[2]
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - ts * w, base - ts * 0.08), Vector2(cx - ts * w * 0.6, base - ts * h * 0.6),
			Vector2(cx, base - ts * h), Vector2(cx + ts * w * 0.6, base - ts * h * 0.6), Vector2(cx + ts * w, base - ts * 0.08)
		]), fl[0])

func _draw_person(lk: String) -> void:
	var ts := float(GameConfig.TILE_SIZE)
	var cols: Array = PERSON_COLORS.get(lk, [body_color.to_html(false), "ffdeba"])
	var tunic := Color(cols[0])
	var skin := Color(cols[1])
	var s: float = PERSON_SCALE.get(lk, 1.0)
	# Escala anclada a los pies (centro inferior de la casilla)
	_set_body_transform(Vector2(ts * 0.5 * (1.0 - s), (ts - 2) * (1.0 - s)), 0.0, Vector2(s, s))
	# Capas detrás del cuerpo
	match lk:
		"demon":  # alas de murciélago
			_poly([Vector2(6, 10), Vector2(-6, 2), Vector2(-4, 18), Vector2(6, 20)], Color("4a0f18"))
			_poly([Vector2(26, 10), Vector2(38, 2), Vector2(36, 18), Vector2(26, 20)], Color("4a0f18"))
		"guide", "recruiter_armada":  # capa
			_r(1, 14, 30, 16, tunic.darkened(0.35))
	# Túnica con sombra lateral, inferior y brillo (como el jugador)
	_r(2, 2, 28, 28, tunic)
	_r(26, 13.2, 4, 16.8, tunic.darkened(0.4))
	_r(2, 26, 28, 4, tunic.darkened(0.5))
	var hl := tunic.lightened(0.3)
	hl.a = 0.4
	_r(4, 13.2, 6, 8.4, hl)
	# Cabeza
	var hp_ := Vector2(4.1, 3.4)
	var hs := Vector2(23.8, 12.6)
	if lk == "ancient_guardian":
		skin = Color("b8962e")
	draw_rect(Rect2(hp_, hs), skin)
	_draw_outfit(lk, tunic, skin, hp_, hs)
	# Ojos según la dirección
	var eye_col := Color.BLACK
	if hostile and kind != "town":
		eye_col = Color("d02020")
	match lk:
		"demon", "cave_troll":
			eye_col = Color("ffd030")
		"ancient_guardian":
			eye_col = Color("60d0ff")
	if lk != "bandit" or heading != 1:
		for e in eye_offsets(heading):
			draw_rect(Rect2(hp_ + e, Vector2(2, 2)), eye_col)
	_draw_face_extra(lk, hp_, hs)

## Ropa, sombreros y herramientas que identifican a cada uno
func _draw_outfit(lk: String, tunic: Color, skin: Color, hp_: Vector2, hs: Vector2) -> void:
	var gold := Color("e6c050")
	var steel := Color("9aa3ad")
	var wood := Color("6b4a2a")
	match lk:
		"banker":  # traje, camisa, botones de oro, sombrero de copa y moneda
			_poly([Vector2(12, 16), Vector2(20, 16), Vector2(16, 24)], Color.WHITE)
			_r(15, 22, 2, 2, gold); _r(15, 26, 2, 2, gold)
			_r(hp_.x + 2, hp_.y - 2, hs.x - 4, 3, Color("15151c"))
			_r(hp_.x + 5, hp_.y - 9, hs.x - 10, 8, Color("15151c"))
			_r(hp_.x + 5, hp_.y - 3, hs.x - 10, 2, gold)
			draw_circle(Vector2(30, 22), 3.5, gold); draw_circle(Vector2(30, 22), 2, Color("b08a20"))
		"blacksmith":  # calvo con barba, mandil de cuero y martillo
			_r(hp_.x, hp_.y + hs.y - 3, hs.x, 3, Color("2a1a10"))
			_r(9, 16, 14, 14, Color("4a3a2a")); _r(9, 16, 14, 2, Color("2a1e14"))
			_r(29, 14, 2, 14, wood); _r(26, 11, 8, 5, Color("5a5f66"))
		"merchant":  # sombrero de ala ancha, cinturón con bolsa y fardo
			_r(hp_.x - 3, hp_.y - 1, hs.x + 6, 3, Color("7a5a30"))
			_r(hp_.x + 4, hp_.y - 6, hs.x - 8, 6, Color("7a5a30"))
			_r(2, 22, 28, 2, Color("3a2a18")); _r(20, 23, 5, 5, Color("a07a40"))
			_r(-2, 12, 6, 10, Color("a08050"))
		"alchemist":  # sombrero puntiagudo con estrella y matraz verde
			var c := tunic.darkened(0.25)
			_r(hp_.x - 2, hp_.y - 1, hs.x + 4, 2, c)
			_poly([hp_ + Vector2(3, -1), hp_ + Vector2(hs.x - 3, -1), hp_ + Vector2(hs.x * 0.5 + 4, -12)], c)
			_r(hp_.x + hs.x * 0.5 - 1, hp_.y - 6, 2, 2, gold)
			_r(28, 16, 3, 3, Color("d8e0e0")); draw_circle(Vector2(29.5, 22), 3.5, Color("40e070"))
		"trainer":  # cinta roja en la frente, cinturón negro y espada
			_r(hp_.x, hp_.y + 1, hs.x, 3, Color("d02020")); _r(hp_.x + hs.x, hp_.y + 2, 4, 2, Color("d02020"))
			_poly([Vector2(16, 16), Vector2(10, 22), Vector2(22, 22)], skin.darkened(0.1))
			_r(2, 22, 28, 3, Color("181818"))
			_r(31, 8, 2, 16, steel); _r(29, 23, 6, 2, gold); _r(31, 25, 2, 4, wood)
		"priest":  # capucha, estola dorada y cruz
			var hood := Color("e6e0c8")
			_r(hp_.x - 1, hp_.y - 2, hs.x + 2, 3, hood)
			_r(hp_.x - 1, hp_.y, 2, hs.y, hood); _r(hp_.x + hs.x - 1, hp_.y, 2, hs.y, hood)
			_r(8, 16, 3, 14, gold); _r(21, 16, 3, 14, gold)
			_r(15, 18, 2, 8, gold); _r(12, 20, 8, 2, gold)
		"guard":  # armadura, tabardo azul, casco con cresta, lanza y escudo
			_r(10, 16, 12, 14, Color("2d4fa0")); _r(15, 18, 2, 6, gold)
			_r(hp_.x - 1, hp_.y - 2, hs.x + 2, 4, steel)
			_r(hp_.x + hs.x * 0.5 - 1, hp_.y - 6, 2, 4, Color("c03030"))
			_r(30, -4, 2, 34, wood); _poly([Vector2(29, -4), Vector2(33, -4), Vector2(31, -10)], steel)
			_r(-3, 15, 7, 10, Color("2d4fa0")); _r(-3, 15, 7, 2, steel)
		"guide":  # sombrero de viajero, bastón y mapa
			_r(hp_.x - 3, hp_.y - 1, hs.x + 6, 2, Color("5a3a20"))
			_r(hp_.x + 3, hp_.y - 5, hs.x - 6, 5, Color("5a3a20")); _r(hp_.x + 3, hp_.y - 2, hs.x - 6, 1, Color("c03030"))
			_r(-1, 2, 2, 28, wood); draw_circle(Vector2(0, 2), 2.5, Color("80c0ff"))
			_r(18, 18, 8, 6, Color("efe2b8")); _r(20, 20, 4, 1, Color("a07a40"))
		"recruiter_kingdom":  # tabardo real con corona y gorra con pluma
			_r(9, 16, 14, 14, Color("c8a640")); _r(10, 17, 12, 12, tunic.lightened(0.1))
			_poly([Vector2(12, 24), Vector2(12, 20), Vector2(14, 22), Vector2(16, 19), Vector2(18, 22), Vector2(20, 20), Vector2(20, 24)], gold)
			_r(hp_.x + 1, hp_.y - 3, hs.x - 2, 4, Color("8a1c2b"))
			_poly([hp_ + Vector2(hs.x - 4, -2), hp_ + Vector2(hs.x + 4, -10), hp_ + Vector2(hs.x, -1)], Color.WHITE)
		"recruiter_armada":  # casaca naval con charreteras y tricornio
			_r(1, 15, 6, 3, gold); _r(25, 15, 6, 3, gold)
			_r(15, 17, 2, 13, gold)
			_poly([hp_ + Vector2(-4, 1), hp_ + Vector2(hs.x + 4, 1), hp_ + Vector2(hs.x * 0.5, -8)], Color("15151c"))
			_r(hp_.x + hs.x * 0.5 - 1, hp_.y - 5, 2, 2, gold)
		"goblin":  # orejas puntiagudas enormes y daga
			_poly([hp_ + Vector2(0, 3), hp_ + Vector2(-9, -3), hp_ + Vector2(0, 8)], skin)
			_poly([hp_ + Vector2(hs.x, 3), hp_ + Vector2(hs.x + 9, -3), hp_ + Vector2(hs.x, 8)], skin)
			_r(30, 16, 2, 7, steel); _r(29, 23, 4, 3, wood)
		"orc":  # pelo negro en cresta, hombrera y hacha
			_r(hp_.x + hs.x * 0.5 - 3, hp_.y - 4, 6, 5, Color("181410"))
			_r(0, 13, 8, 4, Color("6a6058"))
			_r(30, 6, 2, 22, wood); _poly([Vector2(31, 6), Vector2(38, 4), Vector2(38, 14), Vector2(31, 12)], steel)
		"bandit":  # capucha oscura, máscara y cuchillo
			_r(hp_.x - 1, hp_.y - 3, hs.x + 2, 4, Color("201a16"))
			_r(hp_.x - 1, hp_.y, 2, hs.y, Color("201a16")); _r(hp_.x + hs.x - 1, hp_.y, 2, hs.y, Color("201a16"))
			_r(2, 22, 28, 2, Color("6b4a32"))
			_r(30, 15, 2, 8, steel); _r(29, 23, 4, 2, wood)
		"troll", "cave_troll", "mountain_troll":  # garrote, taparrabos; el de montaña con pieles
			_r(6, 22, 20, 8, tunic)
			if lk == "cave_troll":
				_r(hp_.x + 2, hp_.y, 6, 2, Color("4a7a3a")); _r(4, 14, 5, 3, Color("4a7a3a"))
			if lk == "mountain_troll":
				_r(0, 12, 32, 5, Color("e8eef2"))
			_r(28, 4, 4, 24, Color("5a3a1a")); draw_circle(Vector2(30, 6), 5, Color("5a3a1a"))
		"mountain_giant":  # barba gris, túnica de pieles y roca
			_r(hp_.x + 2, hp_.y + hs.y - 4, hs.x - 4, 9, Color("b0b0b0"))
			_r(2, 22, 28, 3, Color("3a2a18"))
			draw_circle(Vector2(31, 18), 6, Color("7a7a7a")); draw_circle(Vector2(29, 16), 2, Color("9a9a9a"))
		"demon":  # cuernos negros y cola con punta
			_poly([hp_ + Vector2(2, 0), hp_ + Vector2(-2, -9), hp_ + Vector2(7, 0)], Color("181010"))
			_poly([hp_ + Vector2(hs.x - 2, 0), hp_ + Vector2(hs.x + 2, -9), hp_ + Vector2(hs.x - 7, 0)], Color("181010"))
			_r(29, 24, 6, 2, skin); _poly([Vector2(34, 21), Vector2(38, 25), Vector2(34, 29)], skin)
		"ancient_guardian":  # yelmo cerrado con visera brillante, runas y espadón
			_r(hp_.x - 1, hp_.y - 3, hs.x + 2, 4, Color("e6c050"))
			_r(hp_.x + hs.x * 0.5 - 1, hp_.y - 8, 2, 5, Color("e6c050"))
			_r(hp_.x + 2, hp_.y + 5, hs.x - 4, 3, Color("101820"))
			_r(12, 18, 8, 8, Color("8a7020")); _r(15, 19, 2, 6, Color("60d0ff"))
			_r(31, -2, 3, 26, Color("c8d0d8")); _r(28, 22, 9, 3, Color("8a7020"))
		"":  # aldeano: pelo
			_r(hp_.x, hp_.y, hs.x, 2, Color("6b4a2a"))

## Detalles de la cara que van por encima de los ojos (máscaras, colmillos, narices)
func _draw_face_extra(lk: String, hp_: Vector2, hs: Vector2) -> void:
	if heading == 1:
		return  # de espaldas no se ve la cara
	match lk:
		"bandit":
			_r(hp_.x, hp_.y + hs.y - 5, hs.x, 5, Color("181818"))
		"orc":
			_r(hp_.x + 5, hp_.y + hs.y - 4, 2, 4, Color.WHITE); _r(hp_.x + hs.x - 7, hp_.y + hs.y - 4, 2, 4, Color.WHITE)
		"troll", "cave_troll", "mountain_troll":
			_r(hp_.x + hs.x * 0.5 - 2, hp_.y + 6, 4, 5, Color(0, 0, 0, 0.25))
		"blacksmith", "mountain_giant":
			pass

## Criaturas no humanoides, de perfil (miran al este; al oeste se reflejan)
func _draw_creature(lk: String) -> void:
	var ts := float(GameConfig.TILE_SIZE)
	if heading == 3:
		_set_body_transform(Vector2(ts, 0), 0.0, Vector2(-1, 1))
	var c := body_color
	var red := Color("ff3030")
	match lk:
		"wolf":
			c = Color("7a7a80")
			_poly([Vector2(4, 14), Vector2(-2, 8), Vector2(0, 16)], c.darkened(0.2))  # cola
			_r(4, 12, 18, 10, c); _r(4, 18, 18, 4, c.darkened(0.25))
			for lx in [5, 9, 16, 20]:
				_r(lx, 22, 3, 7, c.darkened(0.3))
			_r(19, 6, 10, 9, c); _r(27, 10, 5, 4, c.lightened(0.15))  # cabeza y hocico
			_poly([Vector2(20, 6), Vector2(21, 1), Vector2(24, 6)], c.darkened(0.3))
			_poly([Vector2(24, 6), Vector2(26, 1), Vector2(28, 6)], c.darkened(0.3))
			_r(31, 10, 2, 2, Color.BLACK); _r(25, 8, 2, 2, Color("ffd030"))
		"bear":
			c = Color("6a4326")
			_r(2, 9, 22, 15, c); _r(2, 20, 22, 4, c.darkened(0.25))
			for lx in [3, 9, 15, 19]:
				_r(lx, 24, 5, 5, c.darkened(0.3))
			_r(18, 5, 12, 11, c); _r(27, 10, 5, 5, Color("b08a60"))
			draw_circle(Vector2(20, 5), 3, c); draw_circle(Vector2(27, 5), 3, c)
			_r(31, 11, 2, 2, Color.BLACK); _r(24, 8, 2, 2, Color.BLACK)
		"giant_lizard":  # lagarto gigante canario (mismo dibujo que la web)
			c = Color("4a4a3a")
			_poly([Vector2(2, 20), Vector2(-6, 24), Vector2(-6, 26), Vector2(4, 24)], c.darkened(0.15))
			_r(2, 16, 20, 8, c); _r(2, 22, 20, 2, c.darkened(0.3))
			for lx in [3, 8, 15, 19]: _r(lx, 24, 3, 4, c.darkened(0.3))
			for sx in [5, 10, 15]: _r(sx, 17, 2, 2, Color("7a7a5a"))
			_r(20, 14, 11, 7, c); _r(29, 17, 3, 3, c.darkened(0.1))
			_r(22, 18, 4, 2, Color("5a8ac8")); _r(27, 15, 2, 2, Color.BLACK)
		"tibicena":  # perro demoníaco guanche (mismo dibujo que la web)
			c = Color("1c1a1e")
			var dark := Color("0c0b0e")
			_poly([Vector2(4, 13), Vector2(-3, 6), Vector2(-1, 9), Vector2(1, 15)], c.darkened(0.2))
			_r(4, 12, 18, 10, c); _r(4, 19, 18, 3, dark)
			_poly([Vector2(12, 12), Vector2(14, 6), Vector2(16, 12)], Color("2c2830"))
			_poly([Vector2(16, 12), Vector2(18, 5), Vector2(20, 11)], Color("2c2830"))
			for lx in [5, 9, 16, 20]: _r(lx, 22, 3, 7, dark)
			_r(19, 6, 11, 9, c); _r(27, 10, 6, 4, Color("26232a"))
			_poly([Vector2(20, 6), Vector2(21, 0), Vector2(24, 6)], dark)
			_poly([Vector2(24, 6), Vector2(26, 0), Vector2(28, 6)], dark)
			_r(24, 7, 4, 4, Color(1, 0.16, 0.16, 0.35)); _r(25, 8, 2, 2, Color("ff2020"))
			_r(29, 14, 1, 2, Color.WHITE); _r(31, 14, 1, 2, Color.WHITE)
		"guayota":  # demonio del volcán: basalto con grietas de lava y corona de fuego
			c = Color("3a1a14")
			_r(9, 22, 5, 8, c.darkened(0.3)); _r(18, 22, 5, 8, c.darkened(0.3))
			_r(7, 10, 18, 13, c)
			_r(10, 13, 1, 6, Color("ff7a18")); _r(15, 12, 1, 8, Color("ff9a30")); _r(21, 14, 1, 5, Color("ff7a18")); _r(11, 18, 5, 1, Color("ff7a18"))
			_r(2, 11, 5, 11, c); _r(25, 11, 5, 11, c)
			_r(2, 21, 5, 3, Color("ff5a10")); _r(25, 21, 5, 3, Color("ff5a10"))
			_r(10, 1, 12, 10, c)
			_poly([Vector2(11, 1), Vector2(13, -4), Vector2(16, 0), Vector2(19, -4), Vector2(21, 1)], Color("ff8a20"))
			_poly([Vector2(10, 3), Vector2(5, -6), Vector2(12, 1)], Color("e8dcc0"))
			_poly([Vector2(22, 3), Vector2(27, -6), Vector2(20, 1)], Color("e8dcc0"))
			_r(12, 5, 3, 2, Color("ffd030")); _r(17, 5, 3, 2, Color("ffd030"))
			_r(13, 8, 6, 2, Color("ff6a10"))
		"majorera_goat":  # cabra majorera pinta
			c = Color("8a5a32")
			_r(4, 12, 18, 9, c); _r(10, 12, 7, 6, Color("f0ece4")); _r(4, 18, 18, 3, c.darkened(0.2))
			for lx in [5, 9, 16, 20]: _r(lx, 21, 2, 8, Color("3a2618"))
			_r(20, 6, 8, 8, Color("f0ece4")); _r(26, 9, 4, 4, Color("e0d8cc")); _r(24, 8, 4, 2, c)
			_r(24, 14, 2, 4, Color("c8c0b0"))
			_poly([Vector2(21, 7), Vector2(17, 1), Vector2(15, 3), Vector2(19, 8)], Color("5a4a30"))
			_r(25, 9, 2, 2, Color.BLACK)
		"camel":  # dromedario
			c = Color("c8a064")
			_r(4, 12, 20, 8, c); draw_circle(Vector2(13, 11), 5, c); _r(4, 18, 20, 2, c.darkened(0.2))
			for lx in [5, 9, 18, 22]: _r(lx, 20, 2, 10, c.darkened(0.15))
			_poly([Vector2(22, 13), Vector2(26, 6), Vector2(28, 6), Vector2(25, 14)], c)
			_r(25, 3, 8, 5, c); _r(31, 5, 2, 3, c.darkened(0.15))
			_r(28, 4, 2, 2, Color.BLACK); _r(1, 13, 3, 2, c.darkened(0.3))
		"mountain_goat":
			c = Color("d9d0b8")
			_r(4, 12, 18, 9, c); _r(4, 18, 18, 3, c.darkened(0.2))
			for lx in [5, 9, 16, 20]:
				_r(lx, 21, 2, 8, Color("4a3a2a"))
			_r(20, 6, 8, 8, c); _r(26, 9, 4, 4, c.darkened(0.1))
			_r(24, 14, 3, 4, Color("b0a890"))  # barba
			_poly([Vector2(20, 7), Vector2(16, -1), Vector2(12, 4), Vector2(15, 3), Vector2(18, 8)], Color("6a5a40"))  # cuerno
			_r(24, 8, 2, 2, Color.BLACK)
		"spider":
			c = Color("2b2233")
			for i in 4:
				var y := 14.0 + i * 3
				draw_line(Vector2(14, y), Vector2(2 - i, y - 6 + i * 4), c.lightened(0.15), 2)
				draw_line(Vector2(2 - i, y - 6 + i * 4), Vector2(0 - i, y + 4 + i * 2), c.lightened(0.15), 2)
				draw_line(Vector2(18, y), Vector2(30 + i, y - 6 + i * 4), c.lightened(0.15), 2)
				draw_line(Vector2(30 + i, y - 6 + i * 4), Vector2(32 + i, y + 4 + i * 2), c.lightened(0.15), 2)
			draw_circle(Vector2(12, 18), 8, c)
			_r(9, 15, 6, 2, Color("c02020")); _r(11, 13, 2, 6, Color("c02020"))  # marca roja
			draw_circle(Vector2(22, 19), 5, c.lightened(0.1))
			for e in [Vector2(23, 17), Vector2(25, 18), Vector2(23, 20), Vector2(25, 21)]:
				_r(e.x, e.y, 1.5, 1.5, red)
		"bat":
			c = Color("3a2f3f")
			_poly([Vector2(14, 14), Vector2(0, 6), Vector2(3, 12), Vector2(0, 18), Vector2(6, 16), Vector2(10, 20)], c.lightened(0.1))
			_poly([Vector2(18, 14), Vector2(32, 6), Vector2(29, 12), Vector2(32, 18), Vector2(26, 16), Vector2(22, 20)], c.lightened(0.1))
			draw_circle(Vector2(16, 15), 5, c)
			_poly([Vector2(12, 11), Vector2(13, 6), Vector2(15, 11)], c); _poly([Vector2(17, 11), Vector2(19, 6), Vector2(20, 11)], c)
			_r(13, 13, 2, 2, red); _r(17, 13, 2, 2, red)
			_r(14, 17, 1, 2, Color.WHITE); _r(17, 17, 1, 2, Color.WHITE)
		# ── Animales no hostiles (mismo dibujo que GodotEnemySprites.js de la web) ──
		"horse":
			var coat: Array = HORSE_COATS[posmod(variant, HORSE_COATS.size())]
			c = Color(coat[0])
			var mane := Color(coat[1])
			_poly([Vector2(5, 11), Vector2(0, 13), Vector2(1, 22), Vector2(4, 15)], mane)  # cola
			for lx in [5, 9, 18, 21]:
				_r(lx, 19, 2.5, 10, c.darkened(0.25)); _r(lx, 28, 2.5, 1.5, Color("2a1a10"))
			_r(4, 10, 20, 10, c); _r(4, 17, 20, 3, c.darkened(0.2))
			if coat[2] != "":  # manchas (pío)
				var patch := Color(coat[2])
				_r(6, 11, 6, 5, patch); _r(15, 13, 5, 5, patch); _r(22, 3, 4, 3, patch)
			_poly([Vector2(18, 11), Vector2(21, 3), Vector2(26, 3), Vector2(24, 13)], c)  # cuello
			_r(22, 2, 6, 6, c); _r(26, 5, 5, 4, c.lightened(0.15))
			_poly([Vector2(19, 4), Vector2(21, 1), Vector2(23, 2), Vector2(21, 12), Vector2(18, 12)], mane)  # crin
			_r(23, 0, 2, 3, c.darkened(0.2)); _r(25, 4, 1.5, 1.5, Color.BLACK)
		"cow":
			c = Color("f0ece4")
			var spot := Color("2a2a2a")
			var pink := Color("e8a0a8")
			_r(2, 11, 3, 8, c.darkened(0.2))
			for lx in [4, 8, 17, 21]:
				_r(lx, 21, 3, 8, c.darkened(0.15))
			_r(3, 11, 22, 11, c); _r(3, 19, 22, 3, c.darkened(0.12))
			_r(7, 12, 6, 5, spot); _r(16, 15, 5, 4, spot); _r(4, 17, 3, 3, spot)
			_r(13, 22, 5, 2, pink)
			_r(22, 8, 8, 9, c); _r(26, 13, 6, 5, pink)
			_r(22, 6, 2, 3, Color("e0d8b0")); _r(28, 6, 2, 3, Color("e0d8b0"))
			_r(20, 9, 3, 2, spot); _r(26, 10, 2, 2, Color.BLACK); _r(29, 15, 1, 1, Color.BLACK)
		"sheep":
			c = Color("f2efe6")
			var dark := Color("3a3030")
			for lx in [6, 10, 17, 21]:
				_r(lx, 20, 2, 9, dark)
			for w in [Vector3(7, 14, 5), Vector3(12, 11, 5), Vector3(18, 11, 5), Vector3(22, 15, 5), Vector3(10, 18, 5), Vector3(17, 18, 5)]:
				draw_circle(Vector2(w.x, w.y), w.z, c.darkened(0.08))
			for w in [Vector3(8, 13, 4), Vector3(13, 10, 4), Vector3(18, 10, 4), Vector3(21, 14, 4), Vector3(11, 17, 4), Vector3(17, 17, 4)]:
				draw_circle(Vector2(w.x, w.y), w.z, c)
			_r(23, 9, 7, 7, dark); _r(22, 10, 3, 2, dark)
			draw_circle(Vector2(25, 9), 3, c)
			_r(26, 12, 2, 1.5, Color.WHITE)
		"chicken":
			c = Color("f5f2ea")
			var leg := Color("e0a020")
			draw_line(Vector2(13, 24), Vector2(12, 29), leg, 1.2); draw_line(Vector2(17, 24), Vector2(18, 29), leg, 1.2)
			_r(10, 29, 4, 1, leg); _r(16, 29, 4, 1, leg)
			_poly([Vector2(9, 19), Vector2(5, 12), Vector2(8, 13), Vector2(7, 9), Vector2(11, 15)], c.darkened(0.1))
			draw_circle(Vector2(15, 20), 6, c)
			_poly([Vector2(12, 19), Vector2(18, 19), Vector2(15, 23)], c.darkened(0.12))
			draw_circle(Vector2(20, 13), 3.5, c)
			_r(18.5, 8, 3, 3, Color("d02020"))
			_poly([Vector2(23, 12), Vector2(26, 13.5), Vector2(23, 15)], Color("f0b020"))
			_r(20, 15.5, 2, 2.5, Color("d02020")); _r(21, 12, 1.5, 1.5, Color.BLACK)
		"bird":
			var plumage: Array = BIRD_COLORS[posmod(variant, BIRD_COLORS.size())]
			c = Color(plumage[0])
			draw_line(Vector2(14, 26), Vector2(13, 29), Color("c08040"), 1.0); draw_line(Vector2(17, 26), Vector2(17, 29), Color("c08040"), 1.0)
			_poly([Vector2(10, 21), Vector2(4, 19), Vector2(5, 23)], c.darkened(0.3))
			draw_circle(Vector2(14, 23), 4.5, c)
			_r(11, 24, 7, 2.5, Color(plumage[1]))
			_poly([Vector2(10, 20), Vector2(17, 19), Vector2(14, 25)], c.darkened(0.25))
			draw_circle(Vector2(19, 19), 3, c)
			_poly([Vector2(21.5, 18), Vector2(24.5, 19.5), Vector2(21.5, 20.5)], Color(plumage[2]))
			_r(19.5, 18, 1.2, 1.2, Color.BLACK)
		"worm":
			c = Color("e08a8a")
			for s in [Vector2(7, 27), Vector2(10, 25.5), Vector2(13, 26.5), Vector2(16, 27.5), Vector2(19, 26.5), Vector2(22, 25)]:
				draw_circle(s, 2.6, c)
			for sx in [9.5, 13, 16.5, 20]:
				_r(sx, 24.5, 0.8, 4, c.darkened(0.2))
			draw_circle(Vector2(24.5, 23.5), 2.8, c.lightened(0.1))
			_r(25, 22.5, 1.2, 1.2, Color.BLACK)
		"slime":
			c = Color(0.44, 0.82, 0.42, 0.85)
			_poly([Vector2(3, 28), Vector2(4, 18), Vector2(9, 11), Vector2(16, 9), Vector2(23, 11), Vector2(28, 18), Vector2(29, 28)], c)
			_r(3, 26, 26, 2, c.darkened(0.3))
			var shine := Color(1, 1, 1, 0.55)
			_r(9, 14, 4, 3, shine); _r(8, 17, 2, 3, shine)
			_r(18, 17, 3, 4, Color.BLACK); _r(23, 17, 3, 4, Color.BLACK)
			_r(18, 17, 1, 1, Color.WHITE); _r(23, 17, 1, 1, Color.WHITE)
		"monoloco":
			# Mono verde menta de brazos en aro (agarra sus pies) y cara blanca sonriente
			c = Color("7fb3a3")
			var mdk := c.darkened(0.2)
			var face := Color("efe9d6")
			for seg in [[12, 13, 6, 15], [6, 15, 5, 23], [5, 23, 11, 27], [20, 13, 26, 15], [26, 15, 27, 23], [27, 23, 21, 27]]:
				draw_line(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), c, 3.5)
			for j in [Vector2(6, 15), Vector2(5, 23), Vector2(26, 15), Vector2(27, 23)]:
				draw_circle(j, 1.75, c)
			_poly([Vector2(12, 12), Vector2(20, 12), Vector2(19, 24), Vector2(13, 24)], c)
			_r(13, 23, 2.5, 6, mdk); _r(16.5, 23, 2.5, 6, mdk)
			_r(11.5, 28, 4, 2.5, mdk); _r(16.5, 28, 4, 2.5, mdk)
			_r(9.5, 26, 4, 2, c.darkened(0.1)); _r(18.5, 26, 4, 2, c.darkened(0.1))
			draw_circle(Vector2(10.8, 7.5), 1.8, mdk); draw_circle(Vector2(21.2, 7.5), 1.8, mdk)
			draw_circle(Vector2(16, 6.5), 5.2, c)
			draw_circle(Vector2(16, 7.6), 4.3, face); _r(12, 6.5, 8, 2, face)
			_r(13.2, 5, 2, 2.4, Color.BLACK); _r(17.2, 4.6, 2.4, 2.8, Color.BLACK)
			_r(13.5, 5.3, 0.8, 0.8, Color.WHITE); _r(17.6, 4.9, 0.9, 0.9, Color.WHITE)
			draw_line(Vector2(15.2, 8.4), Vector2(16, 9), Color.BLACK, 0.7); draw_line(Vector2(16, 9), Vector2(16.8, 8.4), Color.BLACK, 0.7)
			draw_arc(Vector2(16, 9.4), 2.2, 0.15 * PI, 0.85 * PI, 12, Color.BLACK, 0.9)
		"lion":
			c = Color("c8902e")
			_poly([Vector2(4, 16), Vector2(-4, 10), Vector2(-3, 13), Vector2(3, 18)], c.darkened(0.2))  # cola
			_r(4, 14, 20, 10, c)  # cuerpo
			for lx in [5, 10, 17, 21]:
				_r(lx, 24, 3, 6, c.darkened(0.2))
			_r(18, 4, 14, 14, Color("7a3f12"))  # melena
			_r(22, 8, 8, 8, c)  # cara
			_r(24, 10, 2, 2, Color.BLACK); _r(28, 10, 2, 2, Color.BLACK)
			_r(25, 14, 4, 2, Color("3a2010")); _r(25, 16, 1, 2, Color.WHITE); _r(28, 16, 1, 2, Color.WHITE)
		"dragon", "great_dragon", "magma_dragon", "wyrmling":
			# [cuerpo, alas, vientre] (mismos colores que el cliente web)
			var pal: Array = {
				"dragon": ["b0302a", "7a1a18", "e0a040"], "great_dragon": ["6a1414", "7a1a18", "e0a040"],
				"magma_dragon": ["2e2628", "4a1c12", "ff7a18"], "wyrmling": ["d0682a", "a03a1a", "f0c060"],
			}[lk]
			c = Color(pal[0])
			_poly([Vector2(8, 14), Vector2(-6, 18), Vector2(-8, 12), Vector2(-4, 16)], c.darkened(0.2))  # cola
			if lk == "wyrmling":
				_poly([Vector2(11, 13), Vector2(8, 3), Vector2(14, 6), Vector2(19, 1), Vector2(19, 13)], Color(pal[1]))  # ala corta
			else:
				_poly([Vector2(10, 12), Vector2(4, -8), Vector2(14, -2), Vector2(22, -10), Vector2(20, 12)], Color(pal[1]))  # ala
			_r(4, 12, 22, 12, c); _r(6, 20, 18, 4, Color(pal[2]))  # vientre
			if lk == "magma_dragon":
				draw_polyline(PackedVector2Array([Vector2(6, 15), Vector2(12, 18), Vector2(17, 15), Vector2(24, 18)]), Color("ff8a20"), 1.2)  # lava
				for sx in [7, 12, 17]:
					_poly([Vector2(sx, 12), Vector2(sx + 2, 8), Vector2(sx + 4, 12)], Color("1a1416"))  # pinchos
			for lx in [6, 11, 18, 22]:
				_r(lx, 24, 4, 6, c.darkened(0.3))
			_r(22, 4, 8, 10, c); _r(28, 8, 8, 6, c)  # cuello/cabeza
			_poly([Vector2(23, 4), Vector2(20, -3), Vector2(26, 4)], Color("e8e0c8"))  # cuerno
			_r(27, 6, 2, 2, Color("ffd030")); _r(35, 10, 1, 1, Color.BLACK)
			_poly([Vector2(36, 11), Vector2(42, 9), Vector2(41, 13)], Color("ff9020"))  # fuego
		"scorpion":
			c = Color("a8742e")
			for i in 3:
				draw_line(Vector2(10 + i * 4, 24), Vector2(7 + i * 4, 29), c.darkened(0.3), 1.5)
				draw_line(Vector2(12 + i * 4, 24), Vector2(15 + i * 4, 29), c.darkened(0.3), 1.5)
			_r(6, 19, 18, 6, c); _r(6, 23, 18, 2, c.darkened(0.25))
			draw_polyline(PackedVector2Array([Vector2(7, 20), Vector2(3, 14), Vector2(5, 7), Vector2(11, 5)]), c, 3.0)  # cola
			_poly([Vector2(11, 3), Vector2(15, 6), Vector2(11, 7)], Color("3a2010"))  # aguijón
			draw_line(Vector2(23, 21), Vector2(27, 17), c, 2.0); draw_line(Vector2(23, 23), Vector2(28, 25), c, 2.0)
			_poly([Vector2(26, 14), Vector2(31, 15), Vector2(28, 18)], c.darkened(0.15))
			_poly([Vector2(27, 23), Vector2(32, 25), Vector2(28, 27)], c.darkened(0.15))
			_r(22, 19, 2, 2, Color.BLACK); _r(22, 22, 1.5, 1.5, Color.BLACK)
		"crab":
			c = Color("d8482a")
			for i in 3:
				draw_line(Vector2(9 - i, 22 + i), Vector2(3 - i, 27 + i), c.darkened(0.25), 1.6)
				draw_line(Vector2(23 + i, 22 + i), Vector2(29 + i, 27 + i), c.darkened(0.25), 1.6)
			_poly([Vector2(6, 22), Vector2(8, 15), Vector2(16, 13), Vector2(24, 15), Vector2(26, 22), Vector2(16, 25)], c)
			_r(8, 21, 16, 2, c.darkened(0.2))
			draw_line(Vector2(9, 16), Vector2(5, 10), c, 2.0); draw_line(Vector2(23, 16), Vector2(27, 10), c, 2.0)
			draw_circle(Vector2(4, 8), 4, c.lightened(0.1)); draw_circle(Vector2(28, 8), 4, c.lightened(0.1))  # pinzas
			draw_line(Vector2(13, 14), Vector2(13, 10), c.darkened(0.3), 1.0); draw_line(Vector2(19, 14), Vector2(19, 10), c.darkened(0.3), 1.0)
			draw_circle(Vector2(13, 9.5), 1.6, Color.WHITE); draw_circle(Vector2(19, 9.5), 1.6, Color.WHITE)
			_r(12.5, 9, 1, 1, Color.BLACK); _r(18.5, 9, 1, 1, Color.BLACK)
		"elemental":
			var core := Color("3fa7d6")
			var glow := Color(0.5, 0.85, 1.0, 0.35)
			draw_circle(Vector2(16, 16), 14, glow)
			_poly([Vector2(6, 28), Vector2(4, 16), Vector2(9, 18), Vector2(10, 4), Vector2(15, 12), Vector2(18, 0), Vector2(22, 12), Vector2(26, 6), Vector2(28, 28)], core)
			_poly([Vector2(10, 28), Vector2(11, 20), Vector2(16, 14), Vector2(21, 20), Vector2(22, 28)], Color("bfe8ff"))
			_r(12, 18, 3, 3, Color.WHITE); _r(18, 18, 3, 3, Color.WHITE)
		"cave_golem":
			c = Color("75716a")
			_r(4, 10, 24, 14, c); _r(4, 22, 24, 2, c.darkened(0.3))
			_r(0, 12, 6, 12, c.darkened(0.15)); _r(26, 12, 6, 12, c.darkened(0.15))  # brazos de roca
			_r(7, 24, 7, 6, c.darkened(0.25)); _r(18, 24, 7, 6, c.darkened(0.25))
			_r(9, 1, 14, 10, c.lightened(0.1))
			draw_line(Vector2(10, 14), Vector2(16, 19), c.darkened(0.45), 1); draw_line(Vector2(16, 19), Vector2(14, 23), c.darkened(0.45), 1)
			_r(19, 14, 4, 3, Color("6fb04a"))  # musgo
			_r(11, 5, 3, 2, Color("ff9020")); _r(18, 5, 3, 2, Color("ff9020"))
		"skeleton":
			var bone := Color("e8e4d4")
			_r(13, 4, 8, 4, bone)  # cráneo
			_r(11, 2, 10, 9, bone); _r(13, 9, 6, 3, bone)
			_r(13, 5, 2, 3, Color.BLACK); _r(17, 5, 2, 3, Color.BLACK)
			_r(15, 12, 2, 10, bone)  # columna
			for i in 3:
				_r(11, 13 + i * 3, 10, 1.5, bone)
			_r(8, 13, 2, 9, bone); _r(22, 13, 2, 9, bone)  # brazos
			_r(12, 21, 8, 2, bone)  # pelvis
			_r(12, 23, 2, 7, bone); _r(18, 23, 2, 7, bone)
			_r(24, 8, 2, 14, Color("8a8070")); _r(22, 20, 6, 2, Color("5a4a3a"))  # espada oxidada
		_:  # criatura genérica (tipo desconocido del servidor)
			_r(4, 8, 24, 20, c); _r(4, 24, 24, 4, c.darkened(0.4))
			_r(4, 5, 4, 3, c.darkened(0.3)); _r(24, 5, 4, 3, c.darkened(0.3))
			_r(10, 13, 3, 3, red); _r(19, 13, 3, 3, red)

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
