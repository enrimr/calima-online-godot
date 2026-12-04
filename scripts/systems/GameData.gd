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
	return data().items.get(id, {})

static func spell(key: String) -> Dictionary:
	return data().spells.get(key, {})

## Inventario de la tienda de un NPC (por su tipo: "merchant_general", "blacksmith_ullathorpe"...)
static func shop(npc_type: String) -> Array:
	return data().shops.get(npc_type, [])

static func item_name(id: String) -> String:
	return str(item(id).get("name", id))
