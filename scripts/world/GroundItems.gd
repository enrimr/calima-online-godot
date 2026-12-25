class_name GroundItems
extends Node2D

## Objetos tirados al suelo (como dropItem/pickUpDroppedItem del web, js/systems/Inventory.js
## y js/core/ObjectInteraction.js). Persisten por mapa en GameState.dropped_items:
##   {map, x, y, itemId, quantity}
## Lo que se tira desde Godot es local del cliente. El botín de los monstruos (online) lo pone el
## servidor en el suelo compartido del mapa: llega con ground_items / ground_item_added (con dropId) y
## se recoge pidiéndolo al servidor (ground_pickup), que devuelve el inventario (ground_picked).
## Se recogen al volver a pisar la casilla.

signal message(text: String, type: String)
signal changed

var game_state: Node

var socket_client: Node

func _ready() -> void:
	z_index = 2
	if not game_state:
		game_state = get_node_or_null("/root/GameState")
	socket_client = get_node_or_null("/root/SocketClient")
	if game_state and game_state.is_online and socket_client:
		socket_client.on("ground_items", on_ground_items)
		socket_client.on("ground_item_added", add_server_drop)
		socket_client.on("ground_item_removed", func(d): remove_server_drop(str(d.get("dropId", ""))))
		socket_client.on("ground_picked", on_ground_picked)
		socket_client.on("ground_pickup_failed", on_pickup_failed)

func _exit_tree() -> void:
	if socket_client:
		socket_client.off_target(self)

# ==================== SUELO DEL SERVIDOR (botín de monstruos) ====================

func _find_drop(drop_id: String):
	for d in game_state.dropped_items:
		if str(d.get("dropId", "")) == drop_id:
			return d
	return null

## Lista completa de un mapa (al entrar o cambiar de mapa): sustituye los montones del servidor de ese mapa
func on_ground_items(data: Dictionary) -> void:
	var map := str(data.get("map", game_state.current_map))
	game_state.dropped_items = game_state.dropped_items.filter(func(d): return not d.has("dropId") or str(d.map) != map)
	for d in (data.get("items") if data.get("items") is Array else []):
		if d is Dictionary:
			add_server_drop(d, false)
	refresh()

## Montón del servidor (botín de un monstruo u objeto tirado por otro jugador)
func add_server_drop(d: Dictionary, redraw := true) -> void:
	var id := str(d.get("dropId", ""))
	if id == "" or _find_drop(id) != null:
		return
	game_state.dropped_items.append({"map": str(d.get("map", game_state.current_map)), "x": int(d.get("x", 0)),
		"y": int(d.get("y", 0)), "itemId": str(d.get("itemId", "")), "quantity": int(d.get("qty", 1)), "dropId": id})
	if redraw:
		refresh()

func remove_server_drop(drop_id: String) -> void:
	var d = _find_drop(drop_id)
	if d != null:
		game_state.dropped_items.erase(d)
		refresh()

## El servidor nos da el montón: su inventario pasa a ser el nuestro
func on_ground_picked(data: Dictionary) -> void:
	var player = game_state.player
	if player and data.get("inventory") is Array:
		player.inventory.clear()
		for it in data.inventory:
			if it is Dictionary and it.get("itemId"):
				player.inventory.append({"itemId": str(it.itemId), "quantity": int(it.get("quantity", 1))})
	remove_server_drop(str(data.get("dropId", "")))
	# Oro del suelo (tirado por un jugador o soltado por un monstruo): el servidor manda el oro total
	if str(data.get("itemId", "")) == "GOLD":
		if player and data.get("gold") != null:
			player.gold = int(data.gold)
		message.emit("¡Recogiste %d de oro!" % int(data.get("qty", 0)), "info")
		changed.emit()
		return
	message.emit("¡Recogiste %s!" % ItemSystem.label(str(data.get("itemId", "?")), int(data.get("qty", 1))), "info")
	changed.emit()

func on_pickup_failed(data: Dictionary) -> void:
	var d = _find_drop(str(data.get("dropId", "")))
	if d != null:
		d.erase("pending")
	match str(data.get("reason", "")):
		"unknown":
			remove_server_drop(str(data.get("dropId", "")))
		"full":
			message.emit("¡Inventario lleno! No puedes recoger el objeto.", "warning")
		"too_far":
			message.emit("Acércate más para recogerlo.", "warning")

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
		if d.has("dropId"):
			# Del suelo del servidor: se lo pedimos (una vez) y esperamos a ground_picked
			if socket_client and not d.get("pending", false):
				d["pending"] = true
				socket_client.emit_message("ground_pickup", {"dropId": d.dropId, "inventory": player.inventory.duplicate(true)})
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
