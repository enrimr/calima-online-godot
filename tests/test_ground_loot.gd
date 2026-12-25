extends SceneTree

## Tests headless: el botín de los monstruos (online) cae al suelo del servidor y se recoge pidiéndolo.
## Ejecutar: godot --headless --path . --script res://tests/test_ground_loot.gd

var failures := 0

class FakeSocket extends Node:
	var sent: Array = []
	func emit_message(ev: String, data: Dictionary = {}) -> void:
		sent.append([ev, data])
	func off_target(_t: Object) -> void:
		pass

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	var gs = root.get_node_or_null("GameState")
	var p = load("res://scripts/entities/Player.gd").new()
	p.grid_x = 5
	p.grid_y = 7
	gs.player = p
	gs.current_map = "bosque"
	gs.dropped_items.clear()
	var g := GroundItems.new()
	g.game_state = gs
	root.add_child(g)
	var sock := FakeSocket.new()
	g.socket_client = sock
	var msgs: Array = []
	g.message.connect(func(t, _k): msgs.append(t))

	print("Botín en el suelo")
	g.add_server_drop({"dropId": "l1", "itemId": "PELT", "qty": 2, "map": "bosque", "x": 5, "y": 7})
	g.add_server_drop({"dropId": "l1", "itemId": "PELT", "qty": 2, "map": "bosque", "x": 5, "y": 7})
	_check(gs.dropped_items.size() == 1, "el montón aparece una vez (sin duplicar)")
	_check(ItemSystem.count(p, "PELT") == 0, "no va al inventario al matar")
	_check(g.items_at(5, 7).size() == 1, "se ve en la casilla donde murió")

	print("Recoger")
	g.pick_up_at(p, 5, 7)
	g.pick_up_at(p, 5, 7)
	_check(sock.sent.size() == 1 and sock.sent[0][0] == "ground_pickup" and sock.sent[0][1].dropId == "l1", "pide ground_pickup al servidor una vez")
	_check(ItemSystem.count(p, "PELT") == 0, "espera la respuesta del servidor")
	g.on_ground_picked({"dropId": "l1", "itemId": "PELT", "qty": 2, "inventory": [{"slot": 0, "itemId": "PELT", "quantity": 2}]})
	_check(ItemSystem.count(p, "PELT") == 2, "ground_picked pone el inventario del servidor")
	_check(gs.dropped_items.is_empty(), "desaparece del suelo")

	print("Oro del suelo")
	p.gold = 10
	g.add_server_drop({"dropId": "g1", "itemId": "GOLD", "qty": 40, "map": "bosque", "x": 5, "y": 7})
	g.on_ground_picked({"dropId": "g1", "itemId": "GOLD", "qty": 40, "gold": 50, "inventory": [{"slot": 0, "itemId": "PELT", "quantity": 2}]})
	_check(p.gold == 50, "ground_picked de oro pone el oro del servidor")
	_check(ItemSystem.count(p, "PELT") == 2 and ItemSystem.count(p, "GOLD") == 0, "el oro no entra en el inventario")
	_check(gs.dropped_items.is_empty(), "el oro desaparece del suelo")

	print("Otros casos")
	g.on_ground_items({"map": "bosque", "items": [{"dropId": "a", "itemId": "FANG", "qty": 1, "map": "bosque", "x": 1, "y": 1}]})
	_check(gs.dropped_items.size() == 1, "ground_items carga la lista del mapa")
	g.remove_server_drop("a")
	_check(gs.dropped_items.is_empty(), "ground_item_removed lo quita")
	g.add_server_drop({"dropId": "b", "itemId": "FANG", "qty": 1, "map": "bosque", "x": 5, "y": 7})
	g.pick_up_at(p, 5, 7)
	g.on_pickup_failed({"dropId": "b", "reason": "unknown"})
	_check(gs.dropped_items.is_empty(), "si ya no existe en el servidor se quita")

	if failures == 0:
		print("✅ test_ground_loot OK")
	quit(1 if failures else 0)
