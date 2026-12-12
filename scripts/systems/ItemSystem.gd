class_name ItemSystem
extends RefCounted

## Inventario, equipo, hechizos aprendidos y comercio del jugador local
## (lógica portada de js/systems/Inventory.js, EquipmentSystem.js y js/ui/Trading.js).
## Formato igual al del modelo Character del servidor para poder guardarlo:
##   inventory: [{slot: 1..30, itemId, quantity}] (objetos iguales se apilan en un solo hueco)
##   equipment: {weapon, shield, helmet, armor} -> itemId o null (el objeto sigue en el inventario)
##   spells:    [{spellId, slot}]

const MAX_SLOTS := 30
## Tope de un montón de objetos no apilables por definición (espadas, escudos...): se agrupan igual
const DEFAULT_STACK := 9999
const MAX_SPELLS := 10
const SELL_RATIO := 0.5
## slot de ItemTypes.js -> clave de equipment del servidor
const EQUIP_SLOTS := {"weapon": "weapon", "shield": "shield", "head": "helmet", "body": "armor"}

## Stock restante de cada tienda en esta sesión: {npc_type: {itemId: quantity}}
static var shop_stock: Dictionary = {}

# ==================== INVENTARIO ====================

static func count(player, id: String) -> int:
	var n := 0
	for e in player.inventory:
		if e.itemId == id:
			n += int(e.quantity)
	return n

static func entry_at(player, slot: int) -> Dictionary:
	for e in player.inventory:
		if int(e.slot) == slot:
			return e
	return {}

static func _first_of(player, id: String) -> Dictionary:
	for e in player.inventory:
		if e.itemId == id:
			return e
	return {}

static func _free_slot(player) -> int:
	var used := {}
	for e in player.inventory:
		used[int(e.slot)] = true
	for s in range(1, MAX_SLOTS + 1):
		if not used.has(s):
			return s
	return -1

## Cuántos slots nuevos harían falta para añadir qty unidades
static func can_add(player, id: String, qty: int) -> bool:
	var it := GameData.item(id)
	if it.is_empty():
		return false
	var max_stack := _max_stack(it)
	var room := 0
	for e in player.inventory:
		if e.itemId == id:
			room += max(0, max_stack - int(e.quantity))
	var free: int = MAX_SLOTS - player.inventory.size()
	return room + free * max_stack >= qty

## Unidades máximas por hueco: los objetos iguales siempre comparten hueco
static func _max_stack(it: Dictionary) -> int:
	return max(1, int(it.get("maxStack", DEFAULT_STACK))) if it.get("stackable", false) else DEFAULT_STACK

static func add_item(player, id: String, qty: int = 1) -> bool:
	if not can_add(player, id, qty):
		return false
	var it := GameData.item(id)
	var max_stack := _max_stack(it)
	for e in player.inventory:
		if qty <= 0:
			break
		if e.itemId == id and int(e.quantity) < max_stack:
			var add: int = min(qty, max_stack - int(e.quantity))
			e.quantity = int(e.quantity) + add
			qty -= add
	while qty > 0:
		var add: int = min(qty, max_stack)
		player.inventory.append({"slot": _free_slot(player), "itemId": id, "quantity": add})
		qty -= add
	_sort(player)
	return true

static func remove_item(player, id: String, qty: int = 1) -> bool:
	if count(player, id) < qty:
		return false
	for e in player.inventory.duplicate():
		if qty <= 0:
			break
		if e.itemId != id:
			continue
		var take: int = min(qty, int(e.quantity))
		e.quantity = int(e.quantity) - take
		qty -= take
		if int(e.quantity) <= 0:
			player.inventory.erase(e)
	if count(player, id) == 0:
		for k in player.equipment.keys():
			if player.equipment[k] == id:
				_unequip(player, k)
	return true

static func _sort(player) -> void:
	player.inventory.sort_custom(func(a, b): return int(a.slot) < int(b.slot))

## Carga desde characterData del servidor (acepta también el formato del web: {type, quantity})
static func load_from(player, char_data: Dictionary) -> void:
	player.inventory = []
	var inv = char_data.get("inventory", [])
	for e in (inv if inv is Array else []):
		if not (e is Dictionary):
			continue
		var id := str(e.get("itemId", e.get("type", "")))
		if GameData.item(id).is_empty():
			continue
		var qty: int = max(1, int(e.get("quantity", 1)))
		# Partidas antiguas: dos huecos con la misma espada -> un solo hueco con 2 unidades
		var same := _first_of(player, id)
		if not same.is_empty():
			same.quantity = int(same.quantity) + qty
			continue
		var slot := int(e.get("slot", 0))
		if slot < 1 or slot > MAX_SLOTS or not entry_at(player, slot).is_empty():
			slot = _free_slot(player)
		if slot > 0:
			player.inventory.append({"slot": slot, "itemId": id, "quantity": qty})
	_sort(player)
	player.equipment = {}
	var eq = char_data.get("equipment", {})
	if eq is Dictionary:
		for k in EQUIP_SLOTS.values():
			var id = eq.get(k)
			if id is String and count(player, id) > 0:
				equip(player, id)
	player.spells = []
	var sp = char_data.get("spells", [])
	for s in (sp if sp is Array else []):
		var key := str(s.get("spellId", "")) if s is Dictionary else str(s)
		learn_spell(player, key)
	var sk = char_data.get("skills", {})
	player.skills = {}
	if sk is Dictionary:
		for k in sk.keys():
			if (sk[k] is int or sk[k] is float) and int(sk[k]) > 0:
				player.skills[str(k)] = clampi(int(sk[k]), 0, 100)
	if sk is Dictionary and sk.get("carpentry") != null:
		player.carpentry = clampi(int(sk.carpentry), 1, Boat.MAX_SKILL)
	player.has_boat = bool(char_data.get("hasBoat", false))
	if char_data.has("criminalStatus") and char_data.criminalStatus != null:
		player.criminal_points = int(char_data.criminalStatus)

## Datos para update_stats del servidor
static func save_data(player) -> Dictionary:
	var eq := {}
	for k in EQUIP_SLOTS.values():
		eq[k] = player.equipment.get(k)
	return {
		"inventory": player.inventory.duplicate(true),
		"equipment": eq,
		"spells": player.spells.duplicate(true),
		"stats": {"hp": player.hp, "mana": player.mana, "maxMana": player.max_mana, "gold": player.gold},
		"skills": _skills_to_server(player),
	}

## Todas las skills: las guardadas (entrenadas en el web) más las que entrena Godot (Carpintería)
static func _skills_to_server(player) -> Dictionary:
	var out: Dictionary = player.skills.duplicate() if player.skills is Dictionary else {}
	out["carpentry"] = maxi(int(out.get("carpentry", 0)), int(player.carpentry))
	return out

# ==================== USO Y EQUIPO ====================

static func is_equippable(id: String) -> bool:
	return EQUIP_SLOTS.has(str(GameData.item(id).get("slot", "")))

static func is_equipped(player, id: String) -> bool:
	return player.equipment.values().has(id)

## Equipa (o desequipa si ya lo estaba). Devuelve el mensaje para el chat.
static func toggle_equip(player, id: String) -> String:
	var it := GameData.item(id)
	if not is_equippable(id):
		return "No puedes equipar %s." % GameData.item_name(id)
	var key: String = EQUIP_SLOTS[str(it.slot)]
	if player.equipment.get(key) == id:
		_unequip(player, key)
		return "Te quitas %s." % it.name
	equip(player, id)
	return "Te equipas %s." % it.name

static func equip(player, id: String) -> void:
	var it := GameData.item(id)
	var key: String = EQUIP_SLOTS[str(it.slot)]
	if player.equipment.get(key):
		_unequip(player, key)
	player.equipment[key] = id
	var bonus := int(it.get("manaBonus", 0))
	if bonus:
		player.max_mana += bonus

static func _unequip(player, key: String) -> void:
	var id = player.equipment.get(key)
	player.equipment.erase(key)
	if id:
		var bonus := int(GameData.item(id).get("manaBonus", 0))
		if bonus:
			player.max_mana = max(1, player.max_mana - bonus)
			player.mana = min(player.mana, player.max_mana)

static func unequip_slot(player, key: String) -> String:
	var id = player.equipment.get(key)
	if not id:
		return ""
	_unequip(player, key)
	return "Te quitas %s." % GameData.item_name(id)

static func weapon_damage(player) -> int:
	var id = player.equipment.get("weapon")
	return int(GameData.item(id).get("damage", 0)) if id else 0

static func armor_defense(player) -> int:
	var total := 0
	for k in ["shield", "helmet", "armor"]:
		var id = player.equipment.get(k)
		if id:
			total += int(GameData.item(id).get("defense", 0))
	return total

## Usa un objeto: consumibles (pociones, peces), libros de hechizos y pergaminos.
## Devuelve {ok, message, cast_spell (clave de hechizo a lanzar, para pergaminos)}
static func use_item(player, id: String) -> Dictionary:
	var it := GameData.item(id)
	if it.is_empty() or count(player, id) == 0:
		return {"ok": false, "message": "No tienes ese objeto."}
	if not player.is_alive:
		return {"ok": false, "message": "Estás muerto."}
	var type := str(it.get("type", ""))
	if type == "spell":
		var key := str(it.get("spellKey", ""))
		if not CharacterCustomization.can_cast_spells(str(player.character_class)):
			return {"ok": false, "message": "Tu clase no puede aprender hechizos."}
		if has_spell(player, key):
			return {"ok": false, "message": "Ya conoces el hechizo %s." % spell_name(key)}
		if not learn_spell(player, key):
			return {"ok": false, "message": "No puedes aprender más hechizos."}
		remove_item(player, id, 1)
		return {"ok": true, "message": "¡Has aprendido el hechizo %s!" % spell_name(key)}
	if str(it.get("use", "")) == "carpentry":
		return Boat.carve(player)
	if str(it.get("slot", "")) == "boat":
		var loop = Engine.get_main_loop()
		return Boat.toggle_board(player, loop.root.get_node_or_null("GameState") if loop else null, id)
	if is_equippable(id):
		return {"ok": true, "message": toggle_equip(player, id)}
	if type != "consumable":
		return {"ok": false, "message": "No puedes usar %s." % it.name}
	match str(it.get("effect", "")):
		"heal_hp":
			if player.hp >= player.max_hp:
				return {"ok": false, "message": "Ya tienes la vida completa."}
			player.heal(int(it.get("value", 0)))
		"heal_mana":
			if player.mana >= player.max_mana:
				return {"ok": false, "message": "Ya tienes el maná completo."}
			player.restore_mana(int(it.get("value", 0)))
		"cure_poison":
			cure_poison(player)
		"cast_spell":
			remove_item(player, id, 1)
			return {"ok": true, "message": "Lees %s." % it.name, "cast_spell": str(it.get("spellKey", ""))}
		_:
			return {"ok": false, "message": "No puedes usar %s." % it.name}
	remove_item(player, id, 1)
	return {"ok": true, "message": "Usas %s." % it.name}

## Nombre legible (sin emoji) con cantidad
static func label(id: String, qty: int = 1) -> String:
	var s := str(GameData.item(id).get("name", id))
	return s + (" x%d" % qty if qty > 1 else "")

## Cura el veneno local y, online, también en el servidor (que es quien lo aplica)
static func cure_poison(player) -> void:
	player.set_meta("poisoned", false)
	player.set_meta("poison_ticks", 0)
	var tree := Engine.get_main_loop() as SceneTree
	if not tree:
		return
	var gs = tree.root.get_node_or_null("GameState")
	var sc = tree.root.get_node_or_null("SocketClient")
	if gs and gs.is_online and sc:
		sc.emit_message("cure_status", {"effect": "poisoned"})

# ==================== HECHIZOS ====================

static func has_spell(player, key: String) -> bool:
	for s in player.spells:
		if s.spellId == key:
			return true
	return false

static func learn_spell(player, key: String) -> bool:
	if GameData.spell(key).is_empty() or has_spell(player, key) or player.spells.size() >= MAX_SPELLS:
		return false
	player.spells.append({"spellId": key, "slot": player.spells.size() + 1})
	return true

static func spell_name(key: String) -> String:
	return str(GameData.spell(key).get("name", key))

# ==================== COMERCIO ====================

static func shop_items(npc_type: String) -> Array:
	var out := []
	for e in GameData.shop(npc_type):
		var id := str(e.itemType)
		if not shop_stock.has(npc_type):
			shop_stock[npc_type] = {}
		if not shop_stock[npc_type].has(id):
			shop_stock[npc_type][id] = int(e.quantity)
		out.append({"itemId": id, "price": int(e.price), "stock": int(shop_stock[npc_type][id])})
	return out

static func _shop_entry(npc_type: String, id: String) -> Dictionary:
	for e in shop_items(npc_type):
		if e.itemId == id:
			return e
	return {}

## Precio al que el mercader compra (solo lo que él vende, a la mitad, como en el web)
static func sell_price(npc_type: String, id: String) -> int:
	var e := _shop_entry(npc_type, id)
	return int(floor(e.price * SELL_RATIO)) if not e.is_empty() else -1

static func buy(player, npc_type: String, id: String, qty: int) -> Dictionary:
	var e := _shop_entry(npc_type, id)
	if e.is_empty() or qty < 1:
		return {"ok": false, "message": "El mercader no vende eso."}
	if e.stock < qty:
		return {"ok": false, "message": "El mercader solo tiene %d %s." % [e.stock, GameData.item_name(id)]}
	var cost: int = e.price * qty
	if player.gold < cost:
		return {"ok": false, "message": "No tienes suficiente oro (necesitas %d)." % cost}
	if not add_item(player, id, qty):
		return {"ok": false, "message": "No tienes espacio en el inventario."}
	player.add_gold(-cost)
	shop_stock[npc_type][id] -= qty
	return {"ok": true, "message": "Has comprado %d %s por %d oro." % [qty, GameData.item_name(id), cost]}

static func sell(player, npc_type: String, id: String, qty: int) -> Dictionary:
	var price := sell_price(npc_type, id)
	if price < 0:
		return {"ok": false, "message": "El mercader no compra eso."}
	if qty < 1 or count(player, id) < qty:
		return {"ok": false, "message": "No tienes tantos %s." % GameData.item_name(id)}
	remove_item(player, id, qty)
	player.add_gold(price * qty)
	shop_stock[npc_type][id] += qty
	return {"ok": true, "message": "Has vendido %d %s por %d oro." % [qty, GameData.item_name(id), price * qty]}
