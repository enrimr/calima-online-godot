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
