extends SceneTree

## Tests headless de mapas del servidor, transiciones, controles táctiles y mapeos de creación.
## Ejecutar: godot --headless --path . --script res://tests/test_world_maps.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	print("WorldMaps")
	var maps := WorldMaps.list_maps()
	_check(maps.size() >= 17, "carga los 17 mapas del servidor (%d)" % maps.size())
	for id in maps:
		var l := WorldMaps.build_layers(id)
		_check(not l.is_empty() and l.map[0].size() == 60, "%s se parsea (60 columnas)" % id)
	var city := WorldMaps.build_layers("newbie_city")
	var sp: Dictionary = city.spawn
	_check(WorldMaps.is_walkable(city, int(sp.x), int(sp.y)), "spawn de newbie_city caminable")
	_check(not WorldMaps.is_walkable(city, -1, 0), "fuera de límites no caminable")
	_check(not WorldMaps.get_portal_at(city, 25, 3).is_empty(), "portal de newbie_city en (25,3)")
	var tf := WorldMaps.build_layers("training_fields")
	var t := WorldMaps.get_edge_transition(tf, 10, 0, 0, -1)
	_check(t.get("targetMap") == "forest_outskirts_1" and t.get("targetY") == tf.map.size() - 2, "borde norte -> forest_outskirts_1")
	_check(WorldMaps.get_edge_transition(tf, 0, 10, -1, 0).is_empty(), "sin mapa al oeste no hay transición")
	_check(WorldMaps.is_walkable(tf, WorldMaps.find_walkable_near(tf, 0, 0).x, WorldMaps.find_walkable_near(tf, 0, 0).y), "find_walkable_near devuelve casilla caminable")

	print("MobileControls")
	_check(MobileControls.direction_from_vector(Vector2(0.1, 0.1)) == "", "zona muerta")
	_check(MobileControls.direction_from_vector(Vector2(0.9, 0.2)) == "move_right", "derecha")
	_check(MobileControls.direction_from_vector(Vector2(-0.2, -0.8)) == "move_up", "arriba")
	var mc := MobileControls.new()
	root.add_child(mc)
	await process_frame
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = mc._joy_center + Vector2(0, 60)
	mc._input(touch)
	_check(Input.is_action_pressed("move_down"), "tocar joystick abajo pulsa move_down")
	touch.pressed = false
	mc._input(touch)
	_check(not Input.is_action_pressed("move_down"), "soltar libera move_down")
	mc.queue_free()

	print("CharacterCustomization")
	_check(CharacterCustomization.race_to_server("dwarf") == 2, "raza dwarf -> 2")
	_check(CharacterCustomization.race_from_server(3) == "creature", "raza 3 -> creature")
	_check(CharacterCustomization.class_to_server("warrior") == "guerrero", "clase warrior -> guerrero")
	_check(CharacterCustomization.class_from_server("mago") == "mage", "clase mago -> mage")

	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "FALLÓ", failures])
	quit(1 if failures > 0 else 0)
