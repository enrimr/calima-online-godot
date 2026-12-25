extends Node2D
class_name NPCController

## NPCs y enemigos del mapa actual, como en el front web:
## - NPCs de ciudad del JSON del mapa (comerciantes, banquero...) con diálogo (tecla E / botón Hablar).
## - Online: NPCs sincronizados del servidor (npc_spawned/moved/hp_changed/died/...).
## - Offline: enemigos locales según la config "enemies" del mapa, con IA simple
##   (deambular, perseguir y atacar al jugador).

signal message(text: String, type: String)
signal loot_on_ground(drops: Array)  # montones del botín en el suelo del servidor (npc_loot_dropped)
## Se abre un diálogo (en móvil, Game cierra el chat para que no se pisen)
signal dialog_opened
## El jugador pide comerciar con un NPC con tienda (Game abre el panel de comercio)
signal trade_requested(npc)

const UIScale = preload("res://scripts/ui/UIScale.gd")
const DIALOG_WIDTH := 480.0
## Daño extra de hechizos por nivel del lanzador (igual que config/balance.js del servidor)
const SPELL_DAMAGE_PER_LEVEL := 3

const NPCEntityScript = preload("res://scripts/entities/NPCEntity.gd")
const WANDER_RADIUS := 5
const MAX_RESPAWN_MS := 60000
## Guardias offline (js/entities/NPC.js guardBehavior + NPCTypes.js combat)
const GUARD_RANGE := 8
const GUARD_DAMAGE := [15, 25]
const GUARD_MOVE_MS := 400
const GUARD_ATTACK_MS := 1000
## Enemigos offline que envenenan: daño por tick (como abilities.canPoison del servidor)
const POISONOUS := {"spider": 3, "slime": 2}
const POISON_CHANCE := 0.25
const POISON_TICKS := 5
const POISON_INTERVAL_MS := 2000

var game_state: Node
var socket_client: Node
var ui_layer: CanvasLayer
var rng := RandomNumberGenerator.new()
var _server_npcs: Array = []  # Última lista de NPCs del servidor (game_joined / map_changed)
## Online: posiciones de los guardias que mueve el servidor (guards_state / guard_moved)
var _guard_map := ""
var _guard_positions := {}  # índice en map.npcs -> Vector2i
var _respawn_queue: Array = []  # [{at_ms, type, level}] (offline)
var _respawn_ms := 30000
var _dialog: PanelContainer = null
## Zona libre para el diálogo (entre el HUD y los controles táctiles). Vacía = automática.
var dialog_area := Rect2()

func setup(p_ui_layer: CanvasLayer) -> void:
	ui_layer = p_ui_layer
	z_index = 5
	game_state = get_node_or_null("/root/GameState")
	socket_client = get_node_or_null("/root/SocketClient")
	if game_state and game_state.is_online and socket_client:
		var handlers := {
			"game_joined": func(d): _server_npcs = _arr(d.get("npcs")),
			"map_changed": _on_map_changed,
			"npc_spawned": _on_npc_spawned,
			"npc_respawned": _on_npc_spawned,
			"npc_moved": _on_npc_moved,
			"npc_hp_changed": _on_npc_hp_changed,
			"npc_died": _on_npc_died,
			"npc_reward": _on_npc_reward,
			"npc_loot_dropped": _on_npc_loot,
			"npc_attacked_player": _on_npc_attacked_player,
			"npc_combat_action": _on_npc_combat_action,
			"npc_breath_charge": _on_npc_breath_charge,
			"attack_npc_result": _on_attack_npc_result,
			"npc_status_changed": _on_npc_status_changed,
			"player_status_changed": _on_player_status_changed,
			"player_poison_tick": _on_player_poison_tick,
			"guards_state": _on_guards_state,
			"guard_moved": _on_guard_moved,
			"guard_justice": _on_guard_justice,
			"guard_hp_changed": _on_guard_hp_changed,
			"guard_died": _on_guard_died,
			"guard_respawned": _on_guard_respawned,
			"hp_corrected": _on_hp_corrected,
			"stats_update": _on_server_stats,
			"player_state_changed": _on_my_state_changed,
			"resurrect_result": _on_resurrect_result,
			"bonfire_result": _on_bonfire_result,
		}
		for ev in handlers:
			socket_client.on(ev, handlers[ev])

func _exit_tree() -> void:
	if socket_client:
		socket_client.off_target(self)

static func _arr(v: Variant) -> Array:
	return v if v is Array else []

# ==================== CARGA DE MAPA ====================

func clear_all() -> void:
	for n in game_state.npcs + game_state.enemies + game_state.synced_npcs.values():
		if is_instance_valid(n):
			n.queue_free()
	game_state.npcs.clear()
	game_state.enemies.clear()
	game_state.synced_npcs.clear()
	_respawn_queue.clear()
	close_dialog()

## Llamar tras cargar un mapa (Game.load_map)
func reload(map_id: String) -> void:
	clear_all()
	var data := WorldMaps.get_map(map_id)
	var npc_list := _arr(data.get("npcs"))
	for i in npc_list.size():
		var n = npc_list[i]
		if n is Dictionary:
			var npc = NPCEntityScript.new()
			npc.setup_town(n)
			npc.set_meta("map_index", i)
			add_child(npc)
			game_state.npcs.append(npc)
	if game_state.is_online:
		_spawn_server_list(_server_npcs)
		_apply_guard_positions()
		return
	var cfg = data.get("enemies", {})
	if data.get("safeZone", false) or not (cfg is Dictionary):
		return
	_respawn_ms = mini(int(cfg.get("respawnTime", 30000)), MAX_RESPAWN_MS)
	for e in EnemyTypes.spawn_plan(cfg, rng):
		_spawn_local_enemy(e.type, e.level)

func _spawn_local_enemy(type: String, level: int) -> void:
	var layers: Dictionary = game_state.map_layers
	var base: Array = layers.get("map", [])
	if base.is_empty():
		return
	var player = game_state.player
	for attempt in 40:
		var x := rng.randi_range(1, base[0].size() - 2)
		var y := rng.randi_range(1, base.size() - 2)
		if player and abs(x - player.grid_x) + abs(y - player.grid_y) < 8:
			continue
		if not WorldMaps.is_walkable(layers, x, y) or _occupied(x, y):
			continue
		if not WorldMaps.get_portal_at(layers, x, y).is_empty():
			continue
		var e = NPCEntityScript.new()
		e.setup_enemy(type, level, x, y)
		e.next_move_ms = Time.get_ticks_msec() + rng.randi_range(0, 1500)
		add_child(e)
		game_state.enemies.append(e)
		return

func _occupied(x: int, y: int) -> bool:
	if game_state.player and game_state.player.grid_x == x and game_state.player.grid_y == y:
		return true
	return game_state.check_enemy_collision(x, y) or game_state.check_npc_collision(x, y)

# ==================== IA OFFLINE ====================

func _process(_delta: float) -> void:
	if not game_state or game_state.is_online:
		return
	var now := Time.get_ticks_msec()
	for r in _respawn_queue.duplicate():
		if now >= r.at_ms:
			_respawn_queue.erase(r)
			_spawn_local_enemy(r.type, r.level)
	var player = game_state.player
	for e in game_state.enemies:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		_think(e, player, now)
	for n in game_state.npcs:
		if is_instance_valid(n) and n.npc_type.begins_with("guard"):
			_guard_think(n, player, now)
	_tick_player_poison(player, now)

## Guardia: persigue y ataca al jugador si es criminal; si no, vuelve a su puesto
func _guard_think(g, player, now: int) -> void:
	if now < int(g.get_meta("paralyzed_until", 0)):
		return
	var chase: bool = player and player.is_alive and not player.is_ghost \
			and Criminality.is_criminal(player.criminal_points)
	var dist := 999
	if chase:
		dist = abs(player.grid_x - g.grid_x) + abs(player.grid_y - g.grid_y)
		chase = dist <= GUARD_RANGE
	if chase and dist == 1:
		if now >= g.next_attack_ms:
			g.next_attack_ms = now + GUARD_ATTACK_MS
			g.play_attack(player.grid_x, player.grid_y)
			var dmg := rng.randi_range(GUARD_DAMAGE[0], GUARD_DAMAGE[1])
			message.emit("%s te ataca por criminal y te causa %d de daño!" % [g.display_name, dmg], "combat")
			player.take_damage(dmg, g.display_name)
			if not player.is_alive:
				var old: int = player.criminal_points
				var reduction: int = maxi(1, old / 10)
				player.criminal_points = maxi(0, old - reduction)
				message.emit("⚖️ La guardia te ha impartido justicia: -%d puntos (%d → %d)" % [reduction, old, player.criminal_points], "info")
				_on_local_player_died(g.display_name)
		return
	if now < g.next_move_ms:
		return
	g.next_move_ms = now + GUARD_MOVE_MS
	if chase:
		_try_step(g, step_towards(Vector2i(g.grid_x, g.grid_y), Vector2i(player.grid_x, player.grid_y)))
	elif Vector2i(g.grid_x, g.grid_y) != g.home:
		g.next_move_ms = now + GUARD_MOVE_MS * 2
		_try_step(g, step_towards(Vector2i(g.grid_x, g.grid_y), g.home))

# ==================== VENENO DEL JUGADOR ====================

## Envenena al jugador local (offline). Online lo gestiona el servidor (player_status_changed).
func poison_player(dmg_per_tick: int, source: String) -> void:
	var player = game_state.player
	if not player or not player.is_alive:
		return
	if not player.get_meta("poisoned", false):
		message.emit("☠️ %s te ha envenenado." % source, "combat")
	player.set_meta("poisoned", true)
	player.set_meta("poison_dmg", dmg_per_tick)
	player.set_meta("poison_ticks", POISON_TICKS)
	player.set_meta("poison_next_ms", Time.get_ticks_msec() + POISON_INTERVAL_MS)

func _tick_player_poison(player, now: int) -> void:
	if not player or not player.get_meta("poisoned", false) or now < int(player.get_meta("poison_next_ms", 0)):
		return
	if not player.is_alive:
		player.set_meta("poisoned", false)
		return
	var dmg := int(player.get_meta("poison_dmg", 1))
	var left := int(player.get_meta("poison_ticks", 0)) - 1
	player.set_meta("poison_ticks", left)
	player.set_meta("poison_next_ms", now + POISON_INTERVAL_MS)
	message.emit("☠️ El veneno te causa %d de daño." % dmg, "combat")
	player.take_damage(dmg, "Veneno")
	if not player.is_alive:
		player.set_meta("poisoned", false)
		_on_local_player_died("el veneno")
	elif left <= 0:
		player.set_meta("poisoned", false)
		message.emit("El veneno ha dejado de hacer efecto.", "info")

func _think(e, player, now: int) -> void:
	if now < int(e.get_meta("paralyzed_until", 0)):
		return
	var target_ok: bool = player and player.is_alive and not player.is_ghost
	var dist := 999
	if target_ok:
		dist = abs(player.grid_x - e.grid_x) + abs(player.grid_y - e.grid_y)
	if target_ok and dist == 1:
		if now >= e.next_attack_ms:
			e.next_attack_ms = now + int(e.stats.attack)
			e.play_attack(player.grid_x, player.grid_y)
			var dmg := rng.randi_range(int(e.stats.dmg[0]), int(e.stats.dmg[1]))
			message.emit("%s te ataca y te causa %d de daño!" % [e.display_name, dmg], "combat")
			player.take_damage(dmg, e.display_name)
			if not player.is_alive:
				_on_local_player_died(e.display_name)
			elif POISONOUS.has(e.npc_type) and rng.randf() < POISON_CHANCE:
				poison_player(int(POISONOUS[e.npc_type]), e.display_name)
		return
	if now < e.next_move_ms:
		return
	e.next_move_ms = now + int(e.stats.move) + rng.randi_range(0, 400)
	var step := Vector2i.ZERO
	if target_ok and dist <= EnemyTypes.AGGRO_RANGE:
		step = step_towards(Vector2i(e.grid_x, e.grid_y), Vector2i(player.grid_x, player.grid_y))
	elif rng.randf() < 0.5:
		step = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][rng.randi_range(0, 3)]
		var dest := Vector2i(e.grid_x, e.grid_y) + step
		if abs(dest.x - e.home.x) + abs(dest.y - e.home.y) > WANDER_RADIUS:
			step = step_towards(Vector2i(e.grid_x, e.grid_y), e.home)
	_try_step(e, step)

## Paso de una casilla hacia el objetivo (eje con mayor distancia primero)
static func step_towards(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	if d == Vector2i.ZERO:
		return Vector2i.ZERO
	if abs(d.x) >= abs(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))

func _try_step(e, step: Vector2i) -> void:
	if step == Vector2i.ZERO:
		return
	var candidates := [step, Vector2i(step.y, step.x), Vector2i(-step.y, -step.x)]
	for s in candidates:
		var x: int = e.grid_x + s.x
		var y: int = e.grid_y + s.y
		if WorldMaps.is_walkable(game_state.map_layers, x, y) and not _occupied(x, y) \
				and WorldMaps.get_portal_at(game_state.map_layers, x, y).is_empty():
			e.move_to(x, y)
			return

## Como en el web (enterGhostMode): al morir quedas como fantasma donde caíste y tienes
## que ir a un sacerdote para resucitar (no hay resurrección automática).
func _on_local_player_died(killer: String) -> void:
	if game_state.is_online:
		if _awaiting_resurrection:
			return
		_awaiting_resurrection = true
	message.emit("💀 ¡Has muerto a manos de %s! Ahora eres un fantasma." % killer, "error")
	message.emit("⛪ Busca un sacerdote para resucitarte.", "warning")

## ¿Puede este NPC resucitar? (NPCTypes.js: services.canResurrect, solo el sacerdote)
static func can_resurrect(npc) -> bool:
	return npc != null and str(npc.npc_type).begins_with("priest")

## Opción «Resucitar» del sacerdote (NPC.resurrectPlayer en el web, gratis)
func resurrect_with(npc) -> bool:
	var player = game_state.player
	if not player or not player.is_ghost or not can_resurrect(npc):
		return false
	close_dialog()
	if game_state.is_online:
		# Online solo revive el servidor (no acepta que un fantasma declare vida): se lo pedimos
		if socket_client:
			_awaiting_resurrection = true
			socket_client.resurrect()
		return true
	player.resurrect()
	message.emit("⛪ %s: ¡Resucitado! Tu alma ha vuelto a tu cuerpo." % npc.display_name, "info")
	return true

# ==================== HOGUERAS ====================
## Hoguera (NPC `bonfire`, idea de Dark Souls): descansar de vivo llena vida y maná y la hace tu hoguera;
## de fantasma solo puedes reavivar en la última en la que descansaste. Online lo decide el servidor.
var _bonfire_key := ""

static func is_bonfire(npc) -> bool:
	return npc != null and str(npc.npc_type) == "bonfire"

func use_bonfire(npc) -> bool:
	var player = game_state.player
	if not player or not is_bonfire(npc):
		return false
	close_dialog()
	if game_state.is_online:
		if socket_client:
			if player.is_ghost:
				_awaiting_resurrection = true
			socket_client.emit_event("bonfire_use", {})
		return true
	var key := "%s:%d,%d" % [game_state.current_map, npc.grid_x, npc.grid_y]
	if player.is_ghost and key != _bonfire_key:
		message.emit("🔥 Esta hoguera no reconoce tu alma: solo puedes reavivar en la última en la que descansaste.", "error")
		return false
	var rekindle: bool = player.is_ghost
	_bonfire_key = key
	player.resurrect()
	message.emit(("🔥 Has reavivado en %s." if rekindle else "🔥 Descansas en %s: vida y maná al máximo.") % npc.display_name, "info")
	return true

func _on_bonfire_result(data: Dictionary) -> void:
	var player = game_state.player
	if not player:
		return
	if not data.get("success", false):
		_awaiting_resurrection = false
		message.emit("🔥 %s" % str(data.get("reason", "No puedes usar la hoguera")), "error")
		return
	_awaiting_resurrection = false
	player.resurrect()
	if data.has("maxHp"):
		player.max_hp = int(data.maxHp)
	if data.has("hp"):
		player.hp = clampi(int(data.hp), 0, player.max_hp)
	player.hp_changed.emit(player.hp, player.max_hp)
	var b: Dictionary = data.get("bonfire", {}) if data.get("bonfire") is Dictionary else {}
	_bonfire_key = "%s:%d,%d" % [str(b.get("map", "")), int(b.get("x", 0)), int(b.get("y", 0))]
	var bname := str(b.get("name", "la hoguera"))
	message.emit(("🔥 Has reavivado en %s." if str(data.get("action", "")) == "rekindle" else "🔥 Descansas en %s: vida y maná al máximo. Si mueres, podrás reavivar aquí.") % bname, "info")

## Online: la vida llega a 0 por daño del servidor (NPCs, guardias, veneno, correcciones)
func _check_online_death(killer: String) -> void:
	var player = game_state.player
	if not game_state.is_online or not player or not player.is_alive or player.hp > 0:
		return
	player.die(killer)
	# Que el servidor registre la muerte cuanto antes (vida 0)
	var game = get_parent()
	if game and game.has_method("_save_character"):
		game._save_character()
	_on_local_player_died(killer)

func _on_server_stats(data: Dictionary) -> void:
	# MultiplayerManager ya aplica los valores; aquí solo detectamos la muerte
	if data.has("hp") and int(data.hp) <= 0:
		_check_online_death("tus heridas")

## Muerte decidida por el servidor (PvP): el servidor nos marca como fantasma
func _on_my_state_changed(data: Dictionary) -> void:
	if not socket_client or not socket_client.is_my_socket_id(str(data.get("socketId", ""))):
		return
	var player = game_state.player
	if player and data.get("isGhost", false) and str(data.get("reason", "")) != "resurrection":
		# MultiplayerManager ya ha puesto is_ghost/is_alive; lanzamos el flujo de muerte si no estaba en marcha
		if not _awaiting_resurrection:
			player.is_alive = true
			player.hp = 0
			_check_online_death(str(data.get("killedBy", "otro jugador")))

var _awaiting_resurrection := false

func _on_resurrect_result(data: Dictionary) -> void:
	var player = game_state.player
	if not player:
		return
	if data.get("success", false) or str(data.get("reason", "")) == "Ya estás vivo":
		_awaiting_resurrection = false
		player.resurrect()
		if data.has("maxHp"):
			player.max_hp = int(data.maxHp)
		if data.has("hp"):
			player.hp = clampi(int(data.hp), 0, player.max_hp)
		player.hp_changed.emit(player.hp, player.max_hp)
		message.emit("Has resucitado.", "info")
	else:
		message.emit("No se pudo resucitar: %s" % str(data.get("reason", "error")), "error")

# ==================== COMBATE ====================

## Ataque del jugador a la casilla (x, y). Devuelve true si había un objetivo.
func attack_at(x: int, y: int) -> bool:
	var player = game_state.player
	if game_state.is_online:
		for iid in game_state.synced_npcs:
			var n = game_state.synced_npcs[iid]
			if is_instance_valid(n) and n.is_alive and n.grid_x == x and n.grid_y == y:
				if n.pet_owner != "":
					message.emit("%s es la mascota de %s." % [n.display_name, n.pet_owner], "system")
					return true
				socket_client.attack_npc(str(iid), player.grid_x, player.grid_y)
				return true
		# Guardias de ciudad (los gestiona el servidor: instanceId = "mapa#índice")
		for g in _guards():
			if g.grid_x == x and g.grid_y == y:
				socket_client.attack_npc(guard_id(g), player.grid_x, player.grid_y)
				return true
		return false
	var e = game_state.get_enemy_at(x, y)
	if not e:
		return false
	var dmg := rng.randi_range(
		GameConfig.PlayerConfig.BASE_DAMAGE_MIN + player.level * GameConfig.PlayerConfig.DAMAGE_PER_LEVEL,
		GameConfig.PlayerConfig.BASE_DAMAGE_MAX + player.level * GameConfig.PlayerConfig.DAMAGE_PER_LEVEL)
	dmg += ItemSystem.weapon_damage(player) + strength_bonus(player)
	e.set_hp(e.hp - dmg)
	message.emit("Atacas a %s y causas %d de daño!" % [e.display_name, dmg], "combat")
	if e.hp <= 0:
		_kill_local_enemy(e)
	return true

func _kill_local_enemy(e) -> void:
	var player = game_state.player
	var xp: int = int(e.stats.exp)
	var gold := rng.randi_range(int(e.stats.gold[0]), int(e.stats.gold[1]))
	e.die()
	game_state.enemies.erase(e)
	get_tree().create_timer(1.0).timeout.connect(e.queue_free)
	message.emit("¡Has matado a %s! +%d EXP y %d oro" % [e.display_name, xp, gold], "combat")
	player.add_experience(xp)
	player.add_gold(gold)
	_respawn_queue.append({"at_ms": Time.get_ticks_msec() + _respawn_ms, "type": e.npc_type, "level": e.level})

# ==================== HECHIZOS ====================

static func strength_bonus(player) -> int:
	return int(player.get_meta("strength_bonus", 0)) if Time.get_ticks_msec() < int(player.get_meta("strength_until", 0)) else 0

## Objetivo más cercano dentro del alcance: NPCs del servidor (online) o enemigos locales
func nearest_target(max_range: int):
	var p = game_state.player
	var best = null
	var best_d := max_range + 1
	var list: Array = game_state.synced_npcs.values() if game_state.is_online else game_state.enemies
	for n in list:
		if is_instance_valid(n) and n.is_alive and n.hp > 0:
			var d: int = abs(n.grid_x - p.grid_x) + abs(n.grid_y - p.grid_y)
			if d < best_d:
				best_d = d
				best = n
	# Online: si no hay otro objetivo, los guardias (para no atacarlos sin querer)
	if not best and game_state.is_online:
		for g in _guards():
			var d: int = abs(g.grid_x - p.grid_x) + abs(g.grid_y - p.grid_y)
			if d < best_d:
				best_d = d
				best = g
	return best

## Id con el que el servidor conoce al objetivo (NPC sincronizado o guardia)
func target_id(n) -> String:
	return guard_id(n) if n.kind == "town" else str(n.id)

## Lanza un hechizo (js/systems/MagicSystem.js). free = sin coste de maná (pergaminos).
## Devuelve true si se lanzó.
func cast_spell(key: String, free: bool = false) -> bool:
	var sp := GameData.spell(key)
	var player = game_state.player
	if sp.is_empty() or not player:
		return false
	if not player.is_alive or player.is_ghost:
		message.emit("No puedes lanzar hechizos estando muerto.", "warning")
		return false
	var now := Time.get_ticks_msec()
	var cds: Dictionary = player.get_meta("spell_cooldowns", {})
	if not free and now < int(cds.get(key, 0)):
		message.emit("%s aún no está listo." % sp.name, "warning")
		return false
	var cost := 0 if free else int(sp.get("manaRequired", 0))
	if player.mana < cost:
		message.emit("No tienes suficiente maná (%d)." % cost, "warning")
		return false
	var target = null
	if str(sp.get("target", "")) == "enemy":
		target = nearest_target(int(sp.get("range", 6)))
		if not target:
			message.emit("No hay ningún enemigo al alcance de %s." % sp.name, "warning")
			return false
	player.consume_mana(cost)
	cds[key] = now + int(sp.get("cooldown", 0))
	player.set_meta("spell_cooldowns", cds)
	player.show_chat_bubble(str(sp.get("words", "")), 1.5)
	match str(sp.get("type", "")):
		"heal":
			var amount: int = rng.randi_range(int(sp.healing.min), int(sp.healing.max)) + int(sp.healing.get("perLevel", 0)) * player.level
			player.heal(amount)
			message.emit("✨ %s: recuperas %d de vida." % [sp.name, amount], "info")
		"buff":
			if sp.get("effect") is Dictionary and sp.effect.has("damageBuff"):
				player.set_meta("strength_bonus", int(sp.effect.damageBuff))
				player.set_meta("strength_until", now + int(sp.get("duration", 30000)))
				message.emit("✨ %s: +%d de daño durante %ds." % [sp.name, int(sp.effect.damageBuff), int(sp.get("duration", 0)) / 1000], "info")
			else:
				ItemSystem.cure_poison(player)
				message.emit("✨ %s: te sientes purificado." % sp.name, "info")
		"damage":
			_spell_hit(target, key, rng.randi_range(int(sp.damage.min), int(sp.damage.max)) + SPELL_DAMAGE_PER_LEVEL * player.level)
		"debuff":
			if game_state.is_online:
				# El servidor aplica la parálisis/veneno y avisa con npc_status_changed / npc_hp_changed
				if socket_client:
					socket_client.emit_message("cast_status_spell", {"instanceId": target_id(target), "spellId": key})
			elif sp.has("duration"):
				target.set_meta("paralyzed_until", now + int(sp.duration))
				message.emit("✨ %s: %s queda paralizado." % [sp.name, target.display_name], "combat")
			if not game_state.is_online and sp.get("damage") is Dictionary:
				for i in int(sp.damage.get("ticks", 1)):
					get_tree().create_timer(int(sp.damage.get("interval", 2000)) * (i + 1) / 1000.0).timeout.connect(func():
						if is_instance_valid(target) and target.is_alive:
							_spell_hit(target, key, rng.randi_range(int(sp.damage.min), int(sp.damage.max))))
				message.emit("✨ %s: %s queda envenenado." % [sp.name, target.display_name], "combat")
	return true

func _spell_hit(target, key: String, dmg: int) -> void:
	if game_state.is_online:
		if socket_client:
			var p = game_state.player
			socket_client.emit_message("attack_npc", {"instanceId": target_id(target), "weaponType": "magic",
				"spellId": key, "position": {"x": p.grid_x, "y": p.grid_y}})
		return
	target.set_hp(target.hp - dmg)
	message.emit("✨ %s causa %d de daño a %s." % [GameData.spell(key).name, dmg, target.display_name], "combat")
	if target.hp <= 0:
		_kill_local_enemy(target)

# ==================== EVENTOS DEL SERVIDOR ====================

func _spawn_server_list(list: Array) -> void:
	for n in game_state.synced_npcs.values():
		if is_instance_valid(n):
			n.queue_free()
	game_state.synced_npcs.clear()
	for d in list:
		if d is Dictionary:
			_on_npc_spawned(d)

# ==================== GUARDIAS (ONLINE, LOS MUEVE EL SERVIDOR) ====================

func _town_npc_by_index(index: int):
	for n in game_state.npcs:
		if is_instance_valid(n) and int(n.get_meta("map_index", -1)) == index:
			return n
	return null

func _apply_guard_positions() -> void:
	if _guard_map != game_state.current_map:
		return
	for index in _guard_positions:
		var g = _town_npc_by_index(index)
		if g:
			var p: Vector2i = _guard_positions[index]
			g.set_grid(p.x, p.y)

func _on_guards_state(data: Dictionary) -> void:
	_guard_map = str(data.get("map", ""))
	_guard_positions.clear()
	for g in _arr(data.get("guards")):
		if g is Dictionary:
			_guard_positions[int(g.get("index", -1))] = Vector2i(int(g.get("x", 0)), int(g.get("y", 0)))
	_apply_guard_positions()
	if _guard_map != game_state.current_map:
		return
	for g in _arr(data.get("guards")):
		if not g is Dictionary:
			continue
		var n = _town_npc_by_index(int(g.get("index", -1)))
		if not n:
			continue
		if g.has("hp"):
			n.max_hp = int(g.get("maxHp", n.max_hp))
			n.set_hp(int(g.hp))
		if g.get("alive", true) == false:
			n.is_alive = false
			n.visible = false

## Id del guardia en el servidor: "mapa#índice en map.npcs" ("" si no es guardia)
func guard_id(n) -> String:
	if not is_instance_valid(n) or not n.npc_type.begins_with("guard") or not n.has_meta("map_index"):
		return ""
	return "%s#%d" % [game_state.current_map, int(n.get_meta("map_index"))]

## Guardias vivos del mapa actual
func _guards() -> Array:
	var out := []
	for n in game_state.npcs:
		if is_instance_valid(n) and n.is_alive and guard_id(n) != "":
			out.append(n)
	return out

## NPC del servidor por id: sincronizado o guardia ("mapa#índice")
func server_npc(iid: String):
	var n = game_state.synced_npcs.get(iid)
	if n:
		return n
	var parts := iid.split("#")
	if parts.size() == 2 and parts[0] == game_state.current_map and parts[1].is_valid_int():
		return _town_npc_by_index(int(parts[1]))
	return null

func _guard_from(data: Dictionary):
	if str(data.get("map", "")) != game_state.current_map:
		return null
	return _town_npc_by_index(int(data.get("index", -1)))

func _on_guard_hp_changed(data: Dictionary) -> void:
	var g = _guard_from(data)
	if g:
		g.set_hp(int(data.get("hp", g.hp)), int(data.get("maxHp", -1)))

func _on_guard_died(data: Dictionary) -> void:
	var g = _guard_from(data)
	if g and g.is_alive:
		g.die()
		message.emit("☠️ %s ha caído." % g.display_name, "combat")

func _on_guard_respawned(data: Dictionary) -> void:
	var g = _guard_from(data)
	if not g:
		return
	g.is_alive = true
	g.visible = true
	g.modulate.a = 1.0
	g.set_grid(int(data.get("x", g.grid_x)), int(data.get("y", g.grid_y)))
	_guard_positions[int(data.get("index", -1))] = Vector2i(g.grid_x, g.grid_y)
	g.set_hp(int(data.get("hp", g.max_hp)), int(data.get("maxHp", -1)))

## El servidor corrige la vida que le hemos reportado (no se fía del cliente)
func _on_hp_corrected(data: Dictionary) -> void:
	var player = game_state.player
	if player and player.is_alive:
		player.max_hp = int(data.get("maxHp", player.max_hp))
		player.hp = clampi(int(data.get("hp", player.hp)), 0, player.max_hp)
		player.hp_changed.emit(player.hp, player.max_hp)
		_check_online_death("tus heridas")

func _on_guard_moved(data: Dictionary) -> void:
	var map_id := str(data.get("map", ""))
	if map_id != _guard_map:
		return
	var index := int(data.get("index", -1))
	var pos := Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	_guard_positions[index] = pos
	if map_id != game_state.current_map:
		return
	var g = _town_npc_by_index(index)
	if g:
		g.move_to(pos.x, pos.y)

## El servidor reduce la criminalidad al morir a manos de la guardia
func _on_guard_justice(data: Dictionary) -> void:
	var player = game_state.player
	if not player:
		return
	var old := int(data.get("oldStatus", player.criminal_points))
	player.criminal_points = int(data.get("criminalStatus", player.criminal_points))
	message.emit("⚖️ La guardia te ha impartido justicia: -%d puntos (%d → %d)" % [int(data.get("reduction", 0)), old, player.criminal_points], "info")

func _on_map_changed(data: Dictionary) -> void:
	_server_npcs = _arr(data.get("npcs"))
	_spawn_server_list(_server_npcs)

func _on_npc_spawned(data: Dictionary) -> void:
	var pos: Dictionary = data.get("position", {}) if data.get("position") is Dictionary else {}
	if pos.has("map") and str(pos.map) != game_state.current_map:
		return
	if data.has("isAlive") and not data.isAlive:
		return
	var iid := str(data.get("instanceId", ""))
	var existing = game_state.synced_npcs.get(iid)
	if is_instance_valid(existing):
		existing.queue_free()
	var npc = NPCEntityScript.new()
	npc.setup_synced(data)
	add_child(npc)
	game_state.synced_npcs[iid] = npc

func _on_npc_moved(data: Dictionary) -> void:
	var npc = game_state.synced_npcs.get(str(data.get("instanceId", "")))
	var pos = data.get("position", {})
	if is_instance_valid(npc) and pos is Dictionary:
		npc.move_to(int(pos.get("x", npc.grid_x)), int(pos.get("y", npc.grid_y)))

func _on_npc_hp_changed(data: Dictionary) -> void:
	var npc = game_state.synced_npcs.get(str(data.get("instanceId", "")))
	if is_instance_valid(npc):
		npc.set_hp(int(data.get("hp", npc.hp)), int(data.get("maxHp", npc.max_hp)))

func _on_npc_died(data: Dictionary) -> void:
	var iid := str(data.get("instanceId", ""))
	var npc = game_state.synced_npcs.get(iid)
	if is_instance_valid(npc):
		npc.die()
		game_state.synced_npcs.erase(iid)
		get_tree().create_timer(1.0).timeout.connect(npc.queue_free)

func _on_npc_reward(data: Dictionary) -> void:
	var parts: Array = []
	if int(data.get("experience", 0)) > 0:
		parts.append("%d EXP" % int(data.experience))
	if int(data.get("gold", 0)) > 0:
		parts.append("%d oro" % int(data.gold))
	if parts.is_empty():
		return
	var text := "Has recibido " + " y ".join(parts)
	if data.get("wasKiller", false):
		text += " (¡Golpe final!)"
	message.emit(text, "info")

## Botín del monstruo que has rematado (el servidor lo manda solo a ti): directo al inventario
func _on_npc_loot(data: Dictionary) -> void:
	# El botín cae al suelo donde murió el monstruo (ground_item_added / GroundItems): solo avisamos
	if data.get("onGround", false):
		var names: Array = []
		for it in _arr(data.get("items")):
			if it is Dictionary:
				names.append(ItemSystem.label(str(it.get("itemId", "?")), int(it.get("amount", 1))))
		if not names.is_empty():
			message.emit("%s ha soltado en el suelo: %s" % [str(data.get("npcName", "El monstruo")), ", ".join(names)], "info")
		loot_on_ground.emit(_arr(data.get("drops")))
		return
	var player = game_state.player if game_state else null
	var got: Array = []
	var lost: Array = []
	for it in _arr(data.get("items")):
		if not (it is Dictionary):
			continue
		var id := str(it.get("itemId", "?"))
		var qty := int(it.get("amount", 1))
		if player and ItemSystem.add_item(player, id, qty):
			got.append(ItemSystem.label(id, qty))
		else:
			lost.append(ItemSystem.label(id, qty))
	if not got.is_empty():
		message.emit("Botín de %s: %s" % [str(data.get("npcName", "el monstruo")), ", ".join(got)], "info")
	if not lost.is_empty():
		message.emit("No te cabe en el inventario: " + ", ".join(lost), "warning")

func _on_npc_attacked_player(data: Dictionary) -> void:
	var dmg := int(data.get("damage", 0))
	var ability := str(data.get("ability", ""))
	if ability == "fire_breath":
		message.emit("¡%s te abrasa con su aliento y te causa %d de daño!" % [str(data.get("npcName", "NPC")), dmg], "combat")
	elif ability == "shadow_leap":
		message.emit("¡%s salta desde la sombra y te muerde: %d de daño!" % [str(data.get("npcName", "NPC")), dmg], "combat")
	elif ability == "lava_eruption":
		message.emit("¡La lava de %s te quema y te causa %d de daño!" % [str(data.get("npcName", "NPC")), dmg], "combat")
	else:
		message.emit("%s te ataca y te causa %d de daño!" % [str(data.get("npcName", "NPC")), dmg], "combat")
	var player = game_state.player
	var attacker = server_npc(str(data.get("instanceId", "")))
	if is_instance_valid(attacker) and player:
		attacker.play_attack(player.grid_x, player.grid_y)
	if player and player.is_alive:
		player.hp = maxi(0, player.hp - dmg)
		player.hp_changed.emit(player.hp, player.max_hp)
		_check_online_death(str(data.get("npcName", "NPC")))

## Un jefe prepara su ataque especial: aviso para apartarse
func _on_npc_breath_charge(data: Dictionary) -> void:
	var npc_name := str(data.get("npcName", "NPC"))
	var ability := str(data.get("ability", "fire_breath"))
	var mine: bool = socket_client and socket_client.is_my_socket_id(str(data.get("targetSocketId", "")))
	if ability == "lava_eruption":
		message.emit("¡%s hace temblar el suelo! Sal del círculo de lava." % npc_name, "combat")
	elif mine and ability == "shadow_leap":
		message.emit("¡%s se agazapa en la sombra para saltar sobre ti! Aléjate." % npc_name, "combat")
	elif mine:
		message.emit("¡%s toma aire para escupir fuego! Aléjate." % npc_name, "combat")

## Otro jugador del mapa recibe un ataque: el NPC embiste hacia él
func _on_npc_combat_action(data: Dictionary) -> void:
	# Mascota de Domador contra un NPC (o al revés)
	if data.get("targetInstanceId") != null:
		var a = server_npc(str(data.get("instanceId", "")))
		var t = server_npc(str(data.get("targetInstanceId", "")))
		if is_instance_valid(a) and is_instance_valid(t):
			a.play_attack(int(t.grid_x), int(t.grid_y))
		return
	var sid := str(data.get("targetSocketId", ""))
	if sid == "" or (socket_client and socket_client.is_my_socket_id(sid)):
		return  # el propio jugador ya lo anima con npc_attacked_player
	var attacker = server_npc(str(data.get("instanceId", "")))
	var target = game_state.online_players.get(sid)
	if is_instance_valid(attacker) and is_instance_valid(target):
		attacker.play_attack(int(target.grid_x), int(target.grid_y))

func _on_npc_status_changed(data: Dictionary) -> void:
	var npc = server_npc(str(data.get("instanceId", "")))
	if not is_instance_valid(npc):
		return
	var npc_name: String = npc.display_name
	match str(data.get("effect", "")):
		"paralyzed":
			if data.get("active", false):
				npc.set_meta("paralyzed_until", Time.get_ticks_msec() + int(data.get("duration", 0)))
				message.emit("✨ %s queda paralizado." % npc_name, "combat")
			else:
				npc.set_meta("paralyzed_until", 0)
		"poisoned":
			npc.set_meta("poisoned", data.get("active", false))
			if data.get("active", false):
				message.emit("✨ %s queda envenenado." % npc_name, "combat")

func _on_player_status_changed(data: Dictionary) -> void:
	var player = game_state.player
	if not player or str(data.get("effect", "")) != "poisoned":
		return
	var active: bool = data.get("active", false)
	var was: bool = player.get_meta("poisoned", false)
	player.set_meta("poisoned", active)
	if active and not was:
		message.emit("☠️ %s te ha envenenado." % str(data.get("source", "Algo")), "combat")
	elif not active and was:
		message.emit("El veneno ha dejado de hacer efecto.", "info")

func _on_player_poison_tick(data: Dictionary) -> void:
	var player = game_state.player
	if not player or not player.is_alive:
		return
	var dmg := int(data.get("damage", 0))
	message.emit("☠️ El veneno te causa %d de daño." % dmg, "combat")
	player.hp = clampi(int(data.get("hp", player.hp - dmg)), 0, player.max_hp)
	player.hp_changed.emit(player.hp, player.max_hp)
	_check_online_death("el veneno")

func _on_attack_npc_result(data: Dictionary) -> void:
	var npc = server_npc(str(data.get("instanceId", "")))
	var npc_name: String = npc.display_name if is_instance_valid(npc) else "NPC"
	if data.get("success", false):
		# El servidor aplica la esquiva y la defensa del monstruo
		if data.get("missed", false):
			message.emit("%s esquiva tu ataque" % npc_name, "combat")
		else:
			message.emit("Atacas a %s y causas %d de daño!" % [npc_name, int(data.get("damage", 0))], "combat")
		if data.get("npcDied", false):
			message.emit("¡Has matado a %s!" % npc_name, "combat")
	else:
		message.emit("%s" % str(data.get("message", data.get("reason", data.get("error", "No puedes atacar")))), "warning")
		# El servidor dice que ese NPC ya no existe o está muerto: quitar el "cadáver" que se quedó visible
		if data.get("npcGone", false) and game_state.synced_npcs.has(str(data.get("instanceId", ""))):
			_on_npc_died(data)

# ==================== DIÁLOGOS ====================

## NPC de ciudad en (x, y) o adyacente al jugador mirando a (x, y)
func town_npc_at(x: int, y: int):
	for n in game_state.npcs:
		if is_instance_valid(n) and n.is_alive and n.grid_x == x and n.grid_y == y:
			return n
	return null

func interact(x: int, y: int) -> bool:
	var npc = town_npc_at(x, y)
	if not npc:
		# Como en el web: también vale hablar con un NPC adyacente aunque no estés mirándolo
		var p = game_state.player
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			npc = town_npc_at(p.grid_x + d.x, p.grid_y + d.y)
			if npc:
				break
	if not npc:
		return false
	open_dialog(npc)
	return true

func open_dialog(npc) -> void:
	close_dialog()
	if game_state and game_state.player:
		npc.face_towards(game_state.player.grid_x, game_state.player.grid_y)
	var greeting := str(npc.dialogue.get("greeting", "..."))
	message.emit("%s: %s" % [npc.display_name, greeting], "info")
	if not ui_layer:
		return
	var f := UIScale.factor(get_viewport_rect().size)
	var touch := UIScale.touch_height(f)
	_dialog = PanelContainer.new()
	_dialog.name = "NPCDialog"
	_dialog.theme = UIScale.make_theme(f, 16.0)
	_dialog.add_theme_stylebox_override("panel", _dialog_style(f))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(8 * f))
	_dialog.add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.text = npc.display_name
	title.add_theme_font_size_override("font_size", UIScale.font(19, f))
	title.add_theme_color_override("font_color", Color("ffd34d"))
	box.add_child(title)
	var text := Label.new()
	text.name = "Text"
	text.text = greeting
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row := HFlowContainer.new()
	row.name = "Options"
	row.add_theme_constant_override("h_separation", int(8 * f))
	row.add_theme_constant_override("v_separation", int(8 * f))
	box.add_child(row)
	if can_resurrect(npc) and game_state.player and game_state.player.is_ghost:
		var rb := Button.new()
		rb.name = "Resurrect"
		rb.text = "Resucitar"
		rb.custom_minimum_size = Vector2(110 * f, touch)
		rb.pressed.connect(func(): resurrect_with(npc))
		row.add_child(rb)
	if is_bonfire(npc) and game_state.player:
		var bb := Button.new()
		bb.name = "Bonfire"
		bb.text = "🔥 Reavivar" if game_state.player.is_ghost else "🔥 Descansar"
		bb.custom_minimum_size = Vector2(130 * f, touch)
		bb.pressed.connect(func(): use_bonfire(npc))
		row.add_child(bb)
	var has_shop := not GameData.shop(npc.npc_type).is_empty()
	if has_shop:
		var tb := Button.new()
		tb.name = "Trade"
		tb.text = "Comerciar"
		tb.custom_minimum_size = Vector2(110 * f, touch)
		tb.pressed.connect(func():
			close_dialog()
			trade_requested.emit(npc))
		row.add_child(tb)
	for key in npc.dialogue:
		if key == "greeting" or key == "farewell" or (key == "trade" and has_shop):
			continue
		var b := Button.new()
		b.text = str(key).capitalize()
		b.custom_minimum_size = Vector2(110 * f, touch)
		b.pressed.connect(func(): text.text = str(npc.dialogue[key]))
		row.add_child(b)
	var close := Button.new()
	close.name = "Close"
	close.text = "Adiós"
	close.custom_minimum_size = Vector2(110 * f, touch)
	close.pressed.connect(func():
		message.emit("%s: %s" % [npc.display_name, str(npc.dialogue.get("farewell", "¡Hasta luego!"))], "info")
		close_dialog())
	row.add_child(close)
	ui_layer.add_child(_dialog)
	_layout_dialog()
	dialog_opened.emit()

## Centrado horizontalmente en la zona libre, debajo del HUD y por encima de los controles
func _layout_dialog() -> void:
	if not is_instance_valid(_dialog):
		return
	var vp := get_viewport_rect().size
	var f := UIScale.factor(vp)
	var area := dialog_area
	if area.size == Vector2.ZERO:
		area = Rect2(10, 90, vp.x - 20, vp.y - 100)
	var w := minf(DIALOG_WIDTH * f, area.size.x)
	_dialog.custom_minimum_size = Vector2(w, 0)
	_dialog.size = Vector2(w, 0)
	_dialog.position = Vector2(area.position.x + (area.size.x - w) * 0.5, area.position.y)
	# El texto con autoajuste calcula su alto real tras el primer reparto: encoger entonces
	if not get_tree().process_frame.is_connected(_shrink_dialog):
		get_tree().process_frame.connect(_shrink_dialog, CONNECT_ONE_SHOT)

func _shrink_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.size = Vector2(_dialog.size.x, 0)

func set_dialog_area(area: Rect2) -> void:
	dialog_area = area
	_layout_dialog()

func get_dialog() -> PanelContainer:
	return _dialog if is_instance_valid(_dialog) else null

static func _dialog_style(f: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.12, 0.92)
	sb.border_color = Color(0.83, 0.69, 0.22)
	sb.set_border_width_all(int(maxf(2.0, 2.0 * f)))
	sb.set_corner_radius_all(int(8 * f))
	sb.set_content_margin_all(12 * f)
	return sb

func close_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null

## Cierra el diálogo si el jugador se aleja del NPC
func on_player_moved(x: int, y: int) -> void:
	if is_instance_valid(_dialog):
		var near := false
		for n in game_state.npcs:
			if is_instance_valid(n) and abs(n.grid_x - x) + abs(n.grid_y - y) <= 2:
				near = true
		if not near:
			close_dialog()
