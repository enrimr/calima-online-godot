extends SceneTree

## Objetos con rareza (estilo Diablo): el id compuesto del servidor (BASE~RAREZA~afijos)
## se entiende en Godot (nombre, stats del objeto base, inventario).
## Ejecutar: godot --headless --path . --script res://tests/test_item_rarity.gd

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ ", msg)
	else:
		failures += 1
		printerr("  ✗ ", msg)

func _initialize() -> void:
	await process_frame
	var id := "SWORD_IRON~R~str4.def2"
	var d := GameData.item(id)
	var base := GameData.item("SWORD_IRON")
	check(d.get("name") == str(base.get("name")) + " del Oso", "nombre con sufijo: %s" % d.get("name"))
	check(d.get("damage") == base.get("damage"), "conserva el daño del objeto base")
	check(d.get("rarity") == "rare" and d.affixes.str == 4 and d.affixes.def == 2, "rareza y propiedades")
	check(GameData.item("SWORD~L~str99").affixes.str == 8, "valores manipulados se recortan")
	check(GameData.item("SWORD~X~str3").is_empty() and GameData.item("NOPE~M~str3").is_empty(), "ids inválidos no existen")
	check(ItemIcon.kind_of(id) == ItemIcon.kind_of("SWORD_IRON"), "mismo icono que el objeto base")
	var p = load("res://scripts/entities/Player.gd").new()
	check(ItemSystem.add_item(p, id, 1), "entra en el inventario")
	check(ItemSystem.label(id).ends_with("del Oso"), "etiqueta del botín con su nombre")
	p.free()
	print("FALLOS: %d" % failures)
	quit(1 if failures > 0 else 0)
