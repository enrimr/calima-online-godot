extends SceneTree

## Tests headless: objetos en el suelo, iconos sin emojis, veneno offline y guardias.
## Ejecutar: godot --headless --path . --script res://tests/test_ground_status.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	var gs = root.get_node_or_null("GameState")
	_check(gs != null, "GameState autoload disponible")
	var p = load("res://scripts/entities/Player.gd").new()
	p.grid_x = 10
	p.grid_y = 12
	ItemSystem.add_item(p, "POTION_RED", 5)
	print("Suelo")
	var g := GroundItems.new()
	g.game_state = gs
	root.add_child(g)
	gs.current_map = "newbie_city"
	gs.dropped_items.clear()
	var r: Dictionary = g.drop(p, "POTION_RED", 3)
	_check(r.ok and ItemSystem.count(p, "POTION_RED") == 2, "tirar 3 pociones las quita del inventario")
	_check(g.items_at(10, 12).size() == 1 and int(g.items_at(10, 12)[0].quantity) == 3, "las pociones quedan en el suelo")
	_check(g.get_child_count() == 1, "se dibujan en el mapa")
	gs.current_map = "forest"
	g.pick_up_at(p, 10, 12)
	_check(ItemSystem.count(p, "POTION_RED") == 2, "no se recogen desde otro mapa")
	gs.current_map = "newbie_city"
	g.pick_up_at(p, 10, 12)
	_check(ItemSystem.count(p, "POTION_RED") == 5 and gs.dropped_items.is_empty(), "al pisar la casilla se recogen")
	print("Muerte")
	ItemSystem.add_item(p, "SWORD", 1)
	ItemSystem.equip(p, "SWORD")
	var heaps := g.drop_all(p)
	_check(heaps == 2 and p.inventory.is_empty() and not ItemSystem.is_equipped(p, "SWORD"), "al morir se pierde todo, también lo equipado")
	var total := 0
	for d in gs.dropped_items:
		total += int(d.quantity)
		_check(d.map == "newbie_city" and abs(int(d.x) - 10) <= 2 and abs(int(d.y) - 12) <= 2, "cae a <= 2 casillas del jugador")
	_check(total == 6, "todas las unidades quedan en el suelo")
	for d in gs.dropped_items.duplicate():
		g.pick_up_at(p, int(d.x), int(d.y))
	_check(ItemSystem.count(p, "POTION_RED") == 5 and ItemSystem.count(p, "SWORD") == 1 and gs.dropped_items.is_empty(), "se pueden recoger después")
	ItemSystem.remove_item(p, "SWORD", 1)
	print("Iconos")
	_check(ItemIcon.strip_emoji("⚖️ Criminalidad → 5") == "Criminalidad → 5", "el chat quita emojis pero no flechas")
	_check(ItemIcon.strip_emoji("☠️ Veneno") == "Veneno", "quita ☠️")
	_check(ItemIcon.kind_of("POTION_GREEN") == "potion" and ItemIcon.kind_of("SWORD") == "sword"
		and ItemIcon.kind_of("HELMET_GOLD") == "helmet" and ItemIcon.kind_of("SCROLL_POISON") == "scroll", "categorías de icono")
	_check(not ("📖" in GamePanelsLabel()), "las etiquetas de objeto no llevan emoji")
	print("Veneno y guardias (offline)")
	var nc := NPCController.new()
	root.add_child(nc)
	nc.game_state = gs
	gs.is_online = false
	gs.player = p
	p.hp = 100
	p.max_hp = 100
	p.is_alive = true
	nc.poison_player(4, "Araña")
	_check(p.get_meta("poisoned", false), "la araña envenena")
	nc._tick_player_poison(p, Time.get_ticks_msec() + 5000)
	_check(p.hp == 96, "el veneno hace daño por tick")
	ItemSystem.cure_poison(p)
	_check(not p.get_meta("poisoned", false), "la poción verde / Antídoto lo cura")
	var guard = load("res://scripts/entities/NPCEntity.gd").new()
	guard.setup_town({"type": "guard", "name": "Guardia", "x": 14, "y": 12})
	root.add_child(guard)
	p.criminal_points = 0
	nc._guard_think(guard, p, 1000000)
	_check(guard.grid_x == 14, "no persigue a ciudadanos")
	p.criminal_points = 60
	nc._guard_think(guard, p, 2000000)
	_check(guard.grid_x == 13 or gs.map_layers.is_empty(), "persigue a criminales")
	guard.grid_x = 11
	nc._guard_think(guard, p, 3000000)
	_check(p.hp < 96, "ataca al criminal adyacente")
	print("Guardias (online, los mueve el servidor)")
	gs.current_map = "newbie_city"
	guard.set_meta("map_index", 0)
	gs.npcs.append(guard)
	nc._on_guards_state({"map": "newbie_city", "guards": [{"guardId": "newbie_city#0", "index": 0, "x": 20, "y": 3}]})
	_check(guard.grid_x == 20 and guard.grid_y == 3, "guards_state coloca al guardia")
	nc._on_guard_moved({"guardId": "newbie_city#0", "map": "newbie_city", "index": 0, "x": 21, "y": 3})
	_check(guard.grid_x == 21, "guard_moved mueve al guardia")
	nc._on_guard_moved({"guardId": "x#0", "map": "otro_mapa", "index": 0, "x": 5, "y": 5})
	_check(guard.grid_x == 21, "ignora guardias de otros mapas")
	p.criminal_points = 80
	nc._on_guard_justice({"reduction": 8, "oldStatus": 80, "criminalStatus": 72, "guardName": "Guardia"})
	_check(p.criminal_points == 72, "guard_justice reduce la criminalidad")
	print("Guardias atacables online")
	var was_online: bool = gs.is_online
	gs.is_online = true
	_check(nc.guard_id(guard) == "newbie_city#0", "id del guardia = mapa#índice")
	_check(nc.server_npc("newbie_city#0") == guard, "server_npc encuentra al guardia")
	_check(nc.target_id(guard) == "newbie_city#0", "target_id usa el id del guardia")
	nc._on_guard_hp_changed({"guardId": "newbie_city#0", "map": "newbie_city", "index": 0, "hp": 150, "maxHp": 200})
	_check(guard.hp == 150 and guard.max_hp == 200, "guard_hp_changed actualiza la vida")
	nc._on_npc_status_changed({"instanceId": "newbie_city#0", "effect": "paralyzed", "active": true, "duration": 5000})
	_check(int(guard.get_meta("paralyzed_until", 0)) > 0, "parálisis del guardia")
	nc._on_guard_died({"guardId": "newbie_city#0", "map": "newbie_city", "index": 0})
	_check(not guard.is_alive and nc._guards().is_empty(), "guard_died lo quita de los objetivos")
	nc._on_guard_respawned({"guardId": "newbie_city#0", "map": "newbie_city", "index": 0, "x": 20, "y": 3, "hp": 200, "maxHp": 200})
	_check(guard.is_alive and guard.hp == 200 and guard.grid_x == 20, "guard_respawned lo revive")
	gs.player = p
	p.is_alive = true
	p.hp = 90
	nc._on_hp_corrected({"hp": 40, "maxHp": 100})
	_check(p.hp == 40, "hp_corrected aplica la vida del servidor")
	gs.is_online = was_online
	gs.npcs.erase(guard)
	quit(1 if failures > 0 else 0)

func GamePanelsLabel() -> String:
	return load("res://scripts/ui/GamePanels.gd").item_label("SPELLBOOK_FIREBALL")
