extends SceneTree

## Tests headless de las barras fijas de inventario y hechizos (copiadas del front web).
## Ejecutar: godot --headless --path . --script res://tests/test_quick_bars.gd

const UIScale = preload("res://scripts/ui/UIScale.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	UIScale.override_scale = 2.0
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._setup_mobile_controls(true)
	await process_frame
	var bars = game.quick_bars
	var pl = game.game_state.player
	check(bars != null and bars.player == pl, "barras creadas para el jugador")

	print("Inventario")
	pl.inventory = []
	pl.spells = []
	ItemSystem.add_item(pl, "POTION_RED", 3)
	ItemSystem.add_item(pl, "SWORD", 1)
	game._update_ui()
	var inv = bars.get_node_or_null("InventoryBar")
	check(inv != null, "barra de inventario visible")
	check(bars.get_node_or_null("SpellsBar") == null, "sin hechizos no hay barra de hechizos (como el web)")
	var s1: Button = inv.get_node("Inv1")
	check(s1.get_node_or_null("Badge") != null and s1.get_node("Badge").text == "3" and s1.get_node_or_null("Icon") != null, "casilla con icono y cantidad total")
	check(inv.get_node("Inv3").disabled and inv.get_node("Inv3").text == "-", "casilla vacía con '-'")
	check(bars.slots_per_page() <= 9 and bars.slots_per_page() >= 1, "6/8/9 casillas por página según el ancho")
	inv.get_node("Inv2").pressed.emit()
	check(ItemSystem.is_equipped(pl, "SWORD"), "tocar la espada la equipa")
	pl.hp = 10
	bars.get_node("InventoryBar/Inv1").pressed.emit()
	check(ItemSystem.count(pl, "POTION_RED") == 2, "tocar la poción la usa")

	print("Hechizos")
	pl.character_class = "mago"
	for k in ["MAGIC_ARROW", "FIREBALL", "HEAL_WOUNDS", "PARALYZE", "STRENGTHEN"]:
		ItemSystem.learn_spell(pl, k)
	game._update_ui()
	var sp = bars.get_node_or_null("SpellsBar")
	check(sp != null, "aparece la barra de hechizos")
	check(sp.get_node("Spell1/Badge").text == str(int(GameData.spell("MAGIC_ARROW").manaRequired)), "muestra el coste de maná")
	check(bars.spell_pages() == 2, "5 hechizos = 2 páginas de 4")
	var next: Button = sp.get_child(sp.get_child_count() - 1)
	next.pressed.emit()
	check(bars.spell_page == 1 and bars.get_node("SpellsBar/Spell1").get_node_or_null("Icon") != null, "▶ pasa a la página 2")
	bars.get_node("SpellsBar/Spell1").pressed.emit()
	check(game._last_spell == "STRENGTHEN" and bars.selected_spell == "STRENGTHEN", "tocar un hechizo lo selecciona y lanza")

	print("Disposición")
	game._layout_ui()
	var area: Rect2 = game.free_ui_area()
	var bars_top: float = bars.get_node("InventoryBar").position.y
	check(bars_top >= area.end.y, "chat y diálogos quedan por encima de las barras")
	var mc = game.mobile_controls
	for row in [bars.get_node("InventoryBar"), bars.get_node("SpellsBar")]:
		var r: Rect2 = Rect2(row.position, row.size)
		for b in ["attack", "interact", "chat"]:
			var btn: Dictionary = mc.get_button(b)
			check(not r.has_point(btn.pos), "%s no tapa el botón %s" % [row.name, b])

	for n in ["InventoryBar", "SpellsBar"]:
		var bg = bars.get_node_or_null(n + "Bg")
		var row = bars.get_node(n)
		check(bg is Panel and Rect2(bg.position, bg.size).encloses(Rect2(row.position, row.size)), n + " con fondo de barra como el web")
		check(bg.position.y >= area.end.y - 0.5, n + " (fondo) no invade la zona libre")

	print("\n%s" % ("TODO OK" if failures == 0 else "%d FALLOS" % failures))
	quit(1 if failures > 0 else 0)
