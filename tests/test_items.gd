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
	p.gold = 1000
	p.hp = 50
	print("Comercio")
	_check(ItemSystem.shop_items("merchant_general").size() == 4, "el mercader general vende 4 objetos")
	_check(ItemSystem.buy(p, "merchant_general", "POTION_RED", 3).ok, "comprar 3 pociones rojas")
	_check(p.gold == 700 and ItemSystem.count(p, "POTION_RED") == 3, "cobra 300 de oro y las añade")
	_check(not ItemSystem.buy(p, "merchant_general", "SWORD", 1).ok, "no vende lo que no tiene")
	_check(not ItemSystem.buy(p, "blacksmith_ullathorpe", "SWORD_IRON", 1).ok, "sin oro suficiente no compra")
	_check(ItemSystem.sell_price("merchant_general", "POTION_RED") == 50, "compra a mitad de precio")
	_check(ItemSystem.sell(p, "merchant_general", "POTION_RED", 1).ok and p.gold == 750, "vender 1 poción")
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
	print("FALLOS: %d" % failures)
	quit(1 if failures else 0)
