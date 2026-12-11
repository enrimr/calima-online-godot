class_name Boat
extends RefCounted

## Barca (portado de js/systems/Boat.js del web y src/systems/Boat.js del servidor).
## Construirla pide el Serrucho de Carpintero en el inventario, Carpintería nivel 10
## y 10.000 de madera, estando junto al agua. Con barca se puede navegar por el agua
## (el servidor valida igual: MapManager.validateMovement con hasBoat).

const BOAT_WOOD_COST := 10000
const BOAT_TOOL := "CARPENTER_SAW"
const BOAT_MIN_CARPENTRY := 10
## Trabajar madera con el serrucho: gasta madera, da flechas y entrena Carpintería
const CARVE_WOOD_COST := 5
const CARVE_ARROWS := 5
const CARVE_SKILL_EXP := 200
const WATER_TILE := 1
const MAX_SKILL := 100

static func count_wood(player) -> int:
	return ItemSystem.count(player, "WOOD")

static func carpentry_level(player) -> int:
	return clampi(int(player.carpentry), 1, MAX_SKILL)

static func has_tool(player) -> bool:
	return ItemSystem.count(player, BOAT_TOOL) > 0

## Experiencia para pasar de `level` al siguiente
static func exp_needed(level: int) -> int:
	return level * 100

## {ok, tool, level, wood} sin contar estar junto al agua
static func requirements(player) -> Dictionary:
	var tool := has_tool(player)
	var level := carpentry_level(player)
	var wood := count_wood(player)
	return {"ok": tool and level >= BOAT_MIN_CARPENTRY and wood >= BOAT_WOOD_COST, "tool": tool, "level": level, "wood": wood}

## Agua en la capa base (mapas del servidor) o en el mapa generado
static func is_water(game_state, x: int, y: int) -> bool:
	var base: Array = game_state.map_layers.get("map", []) if not game_state.map_layers.is_empty() else game_state.map
	if y < 0 or y >= base.size() or x < 0 or x >= base[y].size():
		return false
	return int(base[y][x]) == WATER_TILE

## Agua en la casilla o alguna de las 8 vecinas
static func near_water(game_state, x: int, y: int) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if is_water(game_state, x + dx, y + dy):
				return true
	return false

## Comprueba si se puede construir. Devuelve {ok, reason, message}
## reason: already | not_near_water | no_tool | low_skill | not_enough_wood
static func check_build(player, is_near_water: bool) -> Dictionary:
	if player.has_boat:
		return {"ok": false, "reason": "already", "message": "⛵ Ya tienes una barca: entra en el agua para navegar."}
	if not is_near_water:
		return {"ok": false, "reason": "not_near_water", "message": "🌊 Tienes que estar junto al agua para construir la barca."}
	var req := requirements(player)
	if not req.tool:
		return {"ok": false, "reason": "no_tool", "message": "🪚 Necesitas un Serrucho de Carpintero en el inventario para construir la barca. Lo vende el Mercader Andrés."}
	if req.level < BOAT_MIN_CARPENTRY:
		return {"ok": false, "reason": "low_skill", "message": "🪚 Necesitas Carpintería nivel %d para construir la barca (tienes %d). Usa el serrucho con madera para practicar." % [BOAT_MIN_CARPENTRY, req.level]}
	if req.wood < BOAT_WOOD_COST:
		return {"ok": false, "reason": "not_enough_wood", "message": "🪵 Necesitas %d de madera para construir la barca (tienes %d)." % [BOAT_WOOD_COST, req.wood]}
	return {"ok": true, "reason": "", "message": ""}

## Construcción local (sin servidor): gasta la madera y da la barca
static func build_local(player) -> bool:
	if not ItemSystem.remove_item(player, "WOOD", BOAT_WOOD_COST):
		return false
	player.has_boat = true
	return true

## Mensaje para boat_build_failed del servidor ({reason, have, need})
static func failure_message(data: Dictionary) -> String:
	match str(data.get("reason", "")):
		"no_tool":
			return "🪚 Necesitas un Serrucho de Carpintero en el inventario para construir la barca."
		"low_skill":
			return "🪚 Necesitas Carpintería nivel %d para construir la barca." % int(data.get("need", BOAT_MIN_CARPENTRY))
		"not_enough_wood":
			return "🪵 Necesitas %d de madera (tienes %d)." % [int(data.get("need", BOAT_WOOD_COST)), int(data.get("have", 0))]
	return "No se ha podido construir la barca."

## Usar el serrucho: CARVE_WOOD_COST de madera -> CARVE_ARROWS flechas y experiencia de Carpintería.
## Devuelve {ok, message, level_up}
static func carve(player) -> Dictionary:
	if count_wood(player) < CARVE_WOOD_COST:
		return {"ok": false, "message": "🪵 Necesitas al menos %d de madera para trabajar con el serrucho. Tala árboles con el hacha." % CARVE_WOOD_COST}
	ItemSystem.remove_item(player, "WOOD", CARVE_WOOD_COST)
	if not ItemSystem.add_item(player, "ARROW", CARVE_ARROWS):
		ItemSystem.add_item(player, "WOOD", CARVE_WOOD_COST)
		return {"ok": false, "message": "🎒 No tienes sitio en el inventario para las flechas."}
	var level := carpentry_level(player)
	player.carpentry = level
	if level >= MAX_SKILL:
		return {"ok": true, "level_up": false, "message": "🪚 Has trabajado %d de madera: +%d flechas." % [CARVE_WOOD_COST, CARVE_ARROWS]}
	player.carpentry_exp = int(player.carpentry_exp) + CARVE_SKILL_EXP
	var up := false
	while player.carpentry < MAX_SKILL and player.carpentry_exp >= exp_needed(player.carpentry):
		player.carpentry_exp -= exp_needed(player.carpentry)
		player.carpentry += 1
		up = true
	if up:
		var msg := "⭐ ¡Tu Carpintería ha subido a nivel %d!" % player.carpentry
		if player.carpentry == BOAT_MIN_CARPENTRY:
			msg += " Ya puedes construir una barca junto al agua."
		return {"ok": true, "level_up": true, "message": msg}
	return {"ok": true, "level_up": false, "message": "🪚 Has trabajado %d de madera: +%d flechas. Carpintería %d/%d para la barca." % [CARVE_WOOD_COST, CARVE_ARROWS, player.carpentry, BOAT_MIN_CARPENTRY]}

# ==================== MONTARSE / BAJARSE ====================
## Como el web (js/systems/Boat.js): equipar la embarcación al borde del agua te monta
## (pasas a la casilla de agua); montado solo te mueves por el agua, y para volver a
## tierra la desequipas junto a la orilla.

const NEIGHBORS := [[0, -1], [1, 0], [0, 1], [-1, 0], [-1, -1], [1, -1], [1, 1], [-1, 1]]

static func is_aboard(player) -> bool:
	return str(player.boat_equipped) != ""

static func _free(gs, x: int, y: int) -> bool:
	if gs.has_method("check_enemy_collision") and gs.check_enemy_collision(x, y):
		return false
	if gs.has_method("check_npc_collision") and gs.check_npc_collision(x, y):
		return false
	return true

static func boarding_tile(gs, x: int, y: int):
	for d in NEIGHBORS:
		if is_water(gs, x + d[0], y + d[1]) and _free(gs, x + d[0], y + d[1]):
			return Vector2i(x + d[0], y + d[1])
	return null

static func landing_tile(gs, x: int, y: int):
	for d in NEIGHBORS:
		var nx: int = x + d[0]
		var ny: int = y + d[1]
		if not is_water(gs, nx, ny) and gs.is_walkable(nx, ny, true) and _free(gs, nx, ny):
			return Vector2i(nx, ny)
	return null

## ¿Puede pisar (x, y)? Sin embarcación: solo tierra. Montado en el agua: solo agua.
## Varado en el agua sin montar (p. ej. al cargar): se le monta solo en su barca.
static func can_enter(player, gs, x: int, y: int, walkable: bool) -> bool:
	var on_water := is_water(gs, player.grid_x, player.grid_y)
	if on_water and not is_aboard(player) and player.has_boat:
		player.boat_equipped = "BOAT"
	if not is_aboard(player):
		return walkable
	if on_water:
		return is_water(gs, x, y)
	return walkable or is_water(gs, x, y)

static func _place(player, x: int, y: int) -> void:
	if player.has_method("set_grid_position"):
		player.set_grid_position(x, y)
	else:
		player.grid_x = x
		player.grid_y = y
	if player.has_signal("moved"):
		player.moved.emit(x, y)

## Equipar/desequipar la embarcación `id`. Devuelve {ok, message, reason?}
static func toggle_board(player, gs, id: String = "BOAT") -> Dictionary:
	var name := str(GameData.item(id).get("name", "Barca"))
	if gs == null:
		return {"ok": false, "message": "No se puede navegar aquí."}
	if is_aboard(player):
		if is_water(gs, player.grid_x, player.grid_y):
			var land = landing_tile(gs, player.grid_x, player.grid_y)
			if land == null:
				return {"ok": false, "reason": "no_shore", "message": "⛵ No hay tierra al lado: acércate a la orilla para bajarte de la %s." % name}
			player.boat_equipped = ""
			_place(player, land.x, land.y)
		else:
			player.boat_equipped = ""
		return {"ok": true, "message": "🏖️ Te has bajado de la %s. Equípala al borde del agua para volver a navegar." % name}
	if not player.has_boat:
		return {"ok": false, "reason": "not_owner", "message": "⛵ Esta barca no es tuya: constrúyela con el serrucho para poder navegar."}
	var spot = Vector2i(player.grid_x, player.grid_y) if is_water(gs, player.grid_x, player.grid_y) else boarding_tile(gs, player.grid_x, player.grid_y)
	if spot == null:
		return {"ok": false, "reason": "not_at_shore", "message": "⛵ Para montarte en la %s tienes que estar al borde del agua." % name}
	player.boat_equipped = id
	_place(player, spot.x, spot.y)
	return {"ok": true, "message": "⛵ Te has montado en la %s. Para volver a tierra, desequípala junto a la orilla." % name}
