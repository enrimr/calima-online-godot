class_name GroundItems
extends Node2D

## Objetos tirados al suelo (como dropItem/pickUpDroppedItem del web, js/systems/Inventory.js
## y js/core/ObjectInteraction.js). Persisten por mapa en GameState.dropped_items:
##   {map, x, y, itemId, quantity}
## Igual que en el web son locales del cliente (el servidor no los sincroniza).
## Se recogen al volver a pisar la casilla.

signal message(text: String, type: String)
signal changed

var game_state: Node

func _ready() -> void:
	z_index = 2
	if not game_state:
		game_state = get_node_or_null("/root/GameState")

## Tira qty unidades de id a la casilla del jugador. Devuelve el resultado para el chat.
func drop(player, id: String, qty: int) -> Dictionary:
	qty = mini(qty, ItemSystem.count(player, id))
	if qty <= 0 or not ItemSystem.remove_item(player, id, qty):
		return {"ok": false, "message": "No tienes ese objeto."}
	game_state.dropped_items.append({"map": game_state.current_map, "x": player.grid_x,
		"y": player.grid_y, "itemId": id, "quantity": qty})
	refresh()
	changed.emit()
	return {"ok": true, "message": "Has tirado %s al suelo." % ItemSystem.label(id, qty)}

## Al morir (enterGhostMode/dropAllPlayerItems del web): todo el inventario (incluido lo
## equipado) cae al suelo en casillas aleatorias a <= 2 del jugador (o en su casilla si no
## es transitable). Devuelve cuántos montones se han tirado.
func drop_all(player) -> int:
	var px: int = player.grid_x
	var py: int = player.grid_y
	var layers: Dictionary = game_state.map_layers
	var dropped := 0
	for e in player.inventory.duplicate():
		var qty := int(e.quantity)
		if qty <= 0:
			continue
		var x := px + randi_range(-2, 2)
		var y := py + randi_range(-2, 2)
		if layers.is_empty() or not WorldMaps.is_walkable(layers, x, y):
			x = px
			y = py
		game_state.dropped_items.append({"map": game_state.current_map, "x": x, "y": y,
			"itemId": str(e.itemId), "quantity": qty})
		dropped += 1
	for k in player.equipment.keys():
		ItemSystem._unequip(player, k)
	player.inventory.clear()
	if dropped > 0:
		refresh()
		changed.emit()
		message.emit("Todos tus objetos (%d) han caído al suelo en (%d, %d)." % [dropped, px, py], "warning")
	return dropped

## Recoge lo que haya en (x, y) del mapa actual
func pick_up_at(player, x: int, y: int) -> void:
	var picked := false
	for d in game_state.dropped_items.duplicate():
		if d.map != game_state.current_map or int(d.x) != x or int(d.y) != y:
			continue
		if ItemSystem.add_item(player, d.itemId, int(d.quantity)):
			game_state.dropped_items.erase(d)
			picked = true
			message.emit("¡Recogiste %s!" % ItemSystem.label(d.itemId, int(d.quantity)), "info")
		else:
			message.emit("¡Inventario lleno! No puedes recoger el objeto.", "warning")
	if picked:
		refresh()
		changed.emit()

func items_at(x: int, y: int) -> Array:
	return game_state.dropped_items.filter(func(d): return d.map == game_state.current_map and int(d.x) == x and int(d.y) == y)

## Redibuja los objetos del mapa actual
func refresh() -> void:
	for c in get_children():
		c.queue_free()
	var t: float = GameConfig.TILE_SIZE
	for d in game_state.dropped_items:
		if d.map != game_state.current_map:
			continue
		var icon := ItemIcon.for_item(d.itemId, t * 0.7)
		icon.size = Vector2(t, t) * 0.7
		icon.position = Vector2(int(d.x), int(d.y)) * t + Vector2(t, t) * 0.15
		add_child(icon)
