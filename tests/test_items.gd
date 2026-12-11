extends SceneTree

## Tests headless de inventario, equipo, comercio, hechizos, criminalidad y minimapa.
## Ejecutar: godot --headless --path . --script res://tests/test_items.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	var p = load("res://scripts/entities/Player.gd").new()
	p.gold = 200
	p.hp = 50
	print("Comercio")
	_check(ItemSystem.shop_items("merchant_general").size() == 5, "el mercader general vende 5 objetos (con el serrucho)")
	_check(ItemSystem.buy(p, "merchant_general", "POTION_RED", 3).ok, "comprar 3 pociones rojas")
	_check(p.gold == 140 and ItemSystem.count(p, "POTION_RED") == 3, "cobra 60 de oro y las añade")
	_check(not ItemSystem.buy(p, "merchant_general", "SWORD", 1).ok, "no vende lo que no tiene")
	_check(not ItemSystem.buy(p, "blacksmith_ullathorpe", "SWORD_IRON", 1).ok, "sin oro suficiente no compra")
	_check(ItemSystem.sell_price("merchant_general", "POTION_RED") == 10, "compra a mitad de precio")
	_check(ItemSystem.sell(p, "merchant_general", "POTION_RED", 1).ok and p.gold == 150, "vender 1 poción")
	print("Inventario")
	var r := ItemSystem.use_item(p, "POTION_RED")
	_check(r.ok and p.hp == 100 and ItemSystem.count(p, "POTION_RED") == 1, "la poción roja cura y se consume")
	ItemSystem.add_item(p, "ARROW", 150)
	_check(ItemSystem.count(p, "ARROW") == 150, "las flechas se apilan")
	print("Equipo")
	p.gold = 5000
	ItemSystem.buy(p, "blacksmith_ullathorpe", "SWORD", 1)
	ItemSystem.buy(p, "blacksmith_ullathorpe", "ARMOR_LEATHER", 1)
	ItemSystem.use_item(p, "SWORD")
	ItemSystem.toggle_equip(p, "ARMOR_LEATHER")
	_check(ItemSystem.weapon_damage(p) == 15 and ItemSystem.armor_defense(p) == 15, "espada +15 daño, cuero +15 defensa")
	p.take_damage(10)
	_check(p.hp == 95, "la armadura reduce el daño")
	ItemSystem.sell(p, "blacksmith_ullathorpe", "SWORD", 1)
	_check(not p.equipment.has("weapon"), "vender el arma equipada la desequipa")
	print("Hechizos")
	ItemSystem.buy(p, "mage_city", "SPELLBOOK_MAGIC_ARROW", 1)
	_check(ItemSystem.use_item(p, "SPELLBOOK_MAGIC_ARROW").ok and ItemSystem.has_spell(p, "MAGIC_ARROW"), "aprender del libro")
	_check(ItemSystem.count(p, "SPELLBOOK_MAGIC_ARROW") == 0, "el libro se consume")
	var saved := ItemSystem.save_data(p)
	var q = load("res://scripts/entities/Player.gd").new()
	ItemSystem.load_from(q, {"inventory": saved.inventory, "equipment": saved.equipment, "spells": saved.spells, "criminalStatus": 30})
	_check(q.inventory.size() == p.inventory.size() and q.equipment.get("armor") == "ARMOR_LEATHER" and ItemSystem.has_spell(q, "MAGIC_ARROW"), "guardar y cargar (formato del servidor)")
	print("Criminalidad")
	_check(q.criminal_points == 30 and Criminality.status_text(30) == "Criminal Menor", "carga criminalStatus")
	var msgs := Criminality.change(q, 25)
	_check(Criminality.is_criminal(q.criminal_points) and msgs.size() == 2, "pasar a criminal avisa")
	_check(Criminality.needs_warning(p, false) and not Criminality.needs_warning(p, false), "aviso solo antes del primer ataque")
	print("Partida")
	var gs = root.get_node("GameState")
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var panels = game.panels
	_check(panels != null and game.minimap != null, "Game crea paneles y minimapa")
	gs.player.gold = 500
	var merchant = null
	for n in gs.npcs:
		if n.npc_type == "merchant_general":
			merchant = n
	_check(merchant != null, "hay mercader en la ciudad")
	if merchant:
		game.npc_controller.open_dialog(merchant)
		var tb = game.npc_controller.get_dialog().find_child("Trade", true, false)
		_check(tb != null, "el diálogo del mercader tiene botón Comerciar")
		tb.pressed.emit()
		await process_frame
		_check(panels.tab == "trade", "abre el panel de comercio")
		panels.find_child("Buy_POTION_BLUE", true, false).pressed.emit()
		_check(ItemSystem.count(gs.player, "POTION_BLUE") == 1, "comprar desde la UI")
	game._toggle_panel("inventory")
	_check(panels.find_child("Slot1", true, false) != null, "panel de inventario")
	game._toggle_panel("spells")
	await process_frame
	_check(panels.tab == "spells", "panel de hechizos")
	gs.enemies.clear()
	ItemSystem.learn_spell(gs.player, "HEAL_WOUNDS")
	gs.player.hp = 10
	gs.player.mana = 100
	game._cast_spell("HEAL_WOUNDS", false)
	_check(gs.player.hp > 10 and gs.player.mana == 85, "curar heridas cura y gasta maná")
	game.minimap.queue_redraw()
	await process_frame
	print("Kit inicial del servidor")
	# Como llega en game_joined: JSON de Mongo (números float, _id extra) con el kit del arquero
	var cd = JSON.parse_string('{"inventory":[{"_id":"a","slot":1,"itemId":"BOW","quantity":1},' +
		'{"_id":"b","slot":2,"itemId":"ARROW","quantity":200},{"_id":"c","slot":3,"itemId":"POTION_RED","quantity":5}],' +
		'"equipment":{"weapon":"BOW","shield":null,"helmet":null,"armor":null},"spells":[]}')
	game._on_online_game_joined({"characterData": cd})
	_check(ItemSystem.count(gs.player, "ARROW") == 200 and ItemSystem.count(gs.player, "POTION_RED") == 5,
		"game_joined carga el inventario del servidor")
	_check(gs.player.equipment.get("weapon") == "BOW", "y equipa el arma del kit")
	game.panels.close()
	game._update_ui()  # con una ventana abierta las barras se ocultan
	game.quick_bars.refresh()
	var icons: Array = game.quick_bars.find_children("Icon", "ItemIcon", true, false)
	_check(icons.size() >= 3, "la barra rápida muestra los objetos del kit")
	print("Montones e inventario de 30")
	var pq = load("res://scripts/entities/Player.gd").new()
	_check(ItemSystem.MAX_SLOTS == 30, "el inventario tiene 30 huecos")
	ItemSystem.add_item(pq, "SWORD", 1)
	ItemSystem.add_item(pq, "SWORD", 1)
	_check(pq.inventory.size() == 1 and int(pq.inventory[0].quantity) == 2, "dos espadas ocupan un solo hueco con 2 unidades")
	ItemSystem.load_from(pq, {"inventory": [{"slot": 1, "itemId": "SWORD", "quantity": 1}, {"slot": 2, "itemId": "SWORD", "quantity": 1}]})
	_check(pq.inventory.size() == 1 and ItemSystem.count(pq, "SWORD") == 2, "las partidas antiguas con espadas repetidas se agrupan")
	gs.player.inventory = [{"slot": 1, "itemId": "POTION_RED", "quantity": 5}]
	game.panels.open("inventory")
	game.panels.selected_slot = 1
	game.panels.refresh()
	var drop_btn = game.panels.find_child("Drop", true, false)
	drop_btn.pressed.emit()
	var spin = game.panels.find_child("DropQty", true, false)
	_check(spin != null and int(spin.max_value) == 5, "al tirar un montón pregunta cuántas unidades")
	var dropped := []
	game.panels.drop_requested.connect(func(id, n): dropped.append([id, n]))
	spin.value = 2
	game.panels.find_child("DropConfirm", true, false).pressed.emit()
	_check(dropped.size() >= 1 and dropped[-1] == ["POTION_RED", 2], "tira solo las unidades elegidas")
	game.panels.close()

	print("FALLOS: %d" % failures)
	quit(1 if failures else 0)
