class_name GameData
extends RefCounted

## Datos de objetos, hechizos y tiendas, extraídos del front web
## (js/systems/ItemTypes.js, js/systems/SpellTypes.js, js/entities/NPCTypes.js).
## Para regenerar: ver data/README.md

const PATH := "res://data/game_data.json"
static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
		if _data.is_empty():
			push_error("GameData: no se pudo cargar " + PATH)
			_data = {"items": {}, "spells": {}, "shops": {}}
	return _data

static func item(id: String) -> Dictionary:
	if id.contains("~"):
		return rarity_item(id)
	return data().items.get(id, {})

## Objetos con rareza (estilo Diablo). Los genera el servidor al soltar el botín
## (calima-online-server/src/data/itemRarity.js) con el id BASE~RAREZA~afijos,
## p. ej. "SWORD_IRON~R~str4.def2": la definición es la del objeto base con nombre y propiedades.
const RARITIES := {
	"M": {"key": "magic", "name": "Mágico", "color": "#4f8cff"},
	"R": {"key": "rare", "name": "Raro", "color": "#f2d22e"},
	"L": {"key": "legendary", "name": "Legendario", "color": "#ff8a1f"},
}
const AFFIXES := {
	"str": {"suffix": "del Oso", "max": 8, "text": "+%d fuerza (daño)"},
	"def": {"suffix": "de la Tortuga", "max": 6, "text": "+%d%% defensa"},
	"xp": {"suffix": "del Búho", "max": 15, "text": "+%d%% experiencia"},
}
static var _rarity_cache: Dictionary = {}

static func rarity_item(id: String) -> Dictionary:
	if _rarity_cache.has(id):
		return _rarity_cache[id]
	var parts := id.split("~")
	var base: Dictionary = data().items.get(parts[0], {})
	var out: Dictionary = {}
	if not base.is_empty() and parts.size() >= 3 and RARITIES.has(parts[1]):
		var affixes: Dictionary = {}
		var lines: Array = []
		var top := ""
		for part in parts[2].split("."):
			var key := part.rstrip("0123456789")
			var num := part.substr(key.length())
			if not AFFIXES.has(key) or not num.is_valid_int():
				continue
			var v := mini(int(num), int(AFFIXES[key].max))
			affixes[key] = v
			lines.append(AFFIXES[key].text % v)
			if top == "" or float(v) / AFFIXES[key].max > float(affixes[top]) / AFFIXES[top].max:
				top = key
		if top != "":
			var r: Dictionary = RARITIES[parts[1]]
			out = base.duplicate()
			out["name"] = "%s %s" % [str(base.get("name", parts[0])), AFFIXES[top].suffix]
			out["base_id"] = parts[0]
			out["rarity"] = r.key
			out["rarity_name"] = r.name
			out["rarity_color"] = r.color
			out["affixes"] = affixes
			out["description"] = "%s · %s: %s" % [str(base.get("description", "")), r.name, ", ".join(lines)]
	_rarity_cache[id] = out
	return out

static func spell(key: String) -> Dictionary:
	return data().spells.get(key, {})

## Inventario de la tienda de un NPC (por su tipo: "merchant_general", "blacksmith_ullathorpe"...)
static func shop(npc_type: String) -> Array:
	return data().shops.get(npc_type, [])

static func item_name(id: String) -> String:
	return str(item(id).get("name", id))
