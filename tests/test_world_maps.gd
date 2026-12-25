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
	_check(WorldMaps.get_portal_at(city, 26, 25).get("targetMap") == "dark_forest_center", "piedra de viaje de newbie_city en (26,25)")
	var ce := WorldMaps.get_edge_transition(city, 59, 19, 1, 0)
	_check(ce.get("targetMap") == "training_fields" and ce.get("targetX") == 1, "borde este de newbie_city -> training_fields")
	var tf := WorldMaps.build_layers("training_fields")
	var t := WorldMaps.get_edge_transition(tf, 10, 0, 0, -1)
	_check(t.get("targetMap") == "forest_outskirts_1" and t.get("targetY") == tf.map.size() - 2, "borde norte -> forest_outskirts_1")
	var fo3 := WorldMaps.build_layers("forest_outskirts_3")
	_check(WorldMaps.get_edge_transition(fo3, 59, 19, 1, 0).is_empty(), "sin mapa al este no hay transición")
	# Mundo continuo: mapas contiguos con la misma geometría que la llegada por el borde
	var nbs := WorldMaps.get_neighbors(tf)
	var north: Dictionary = {}
	for n in nbs:
		if n.dir == "north":
			north = n
	_check(not north.is_empty() and north.map_id == "forest_outskirts_1", "training_fields ve al norte forest_outskirts_1")
	if not north.is_empty():
		# El jugador en (10, 0) aparece en (10, H-2) del mapa norte: mismo sitio en pantalla
		var land: Vector2i = Vector2i(t.targetX, t.targetY) + north.offset
		_check(land == Vector2i(10, 0), "la llegada al norte coincide con la casilla del borde (sin salto)")
	var east_off := WorldMaps.neighbor_offset("east", 60, 40, 60, 40)
	_check(Vector2i(ce.targetX, ce.targetY) + east_off == Vector2i(59, 19), "la llegada al este coincide con la casilla del borde")
	var fo3_dirs: Array = WorldMaps.get_neighbors(fo3).map(func(n): return n.dir)
	_check(not fo3_dirs.has("east"), "sin mapa al este no se pinta vecino (borde negro como antes)")
	for id in ["bandit_cave", "forest_crypt", "mountain_dungeon_deep"]:
		_check(WorldMaps.has_map(id), "mapa nuevo %s empaquetado" % id)
	_check(WorldMaps.is_walkable(tf, WorldMaps.find_walkable_near(tf, 0, 0).x, WorldMaps.find_walkable_near(tf, 0, 0).y), "find_walkable_near devuelve casilla caminable")
	# Casilla bloqueada con vecinos libres: debe elegir uno ortogonal, no diagonal
	var fake := {"map": [[0, 0, 0], [0, 4, 0], [0, 0, 0]]}
	var near := WorldMaps.find_walkable_near(fake, 1, 1)
	_check(abs(near.x - 1) + abs(near.y - 1) == 1, "find_walkable_near prioriza casillas ortogonales (%s)" % near)

	print("MobileControls")
	_check(MobileControls.direction_from_vector(Vector2(0.1, 0.1)) == "", "zona muerta")
	_check(MobileControls.direction_from_vector(Vector2(0.9, 0.2)) == "move_right", "derecha")
	_check(MobileControls.direction_from_vector(Vector2(-0.2, -0.8)) == "move_up", "arriba")
	var mc := MobileControls.new()
	root.add_child(mc)
	await process_frame
	var vp_rect := Rect2(Vector2.ZERO, mc.get_viewport_rect().size)
	_check(mc.button_radius >= 90.0 and mc.pad_radius >= 160.0, "controles táctiles grandes")
	var fits := true
	for b in mc._buttons:
		var r: float = mc.button_radius
		fits = fits and vp_rect.encloses(Rect2(b.pos - Vector2(r, r), Vector2(r, r) * 2.0 + Vector2(0, 30.0 * mc._unit)))
		fits = fits and b.pos.distance_to(mc._joy_center) > mc.pad_radius * 1.35 + r * 1.25
		for o in mc._buttons:
			if o != b:
				fits = fits and b.pos.distance_to(o.pos) > r * 2.0
	_check(fits, "botones dentro de pantalla y sin solaparse")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = mc._joy_center + Vector2(0, mc.pad_radius * 0.6)
	mc._input(touch)
	_check(Input.is_action_pressed("move_down"), "tocar joystick abajo pulsa move_down")
	touch.pressed = false
	mc._input(touch)
	_check(Input.is_action_pressed("move_down"), "toque corto: la dirección dura un instante para dar el paso")
	await create_timer(MobileControls.MIN_DIR_HOLD + 0.05).timeout
	await process_frame
	_check(not Input.is_action_pressed("move_down"), "soltar libera move_down")
	touch.index = 1
	touch.pressed = true
	touch.position = mc._buttons[1].pos
	mc._input(touch)
	_check(Input.is_action_pressed("interact"), "botón Hablar pulsa interact")
	touch.pressed = false
	mc._input(touch)
	_check(not Input.is_action_pressed("interact"), "soltar Hablar libera interact")
	var mc2 := MobileControls.new()
	root.add_child(mc2)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = mc2._joy_center + Vector2(-mc2.pad_radius * 0.6, 0)
	mc2._input(click)
	_check(Input.is_action_pressed("move_left"), "sin táctil, el ratón también mueve (izquierda)")
	click.pressed = false
	mc2._input(click)
	await create_timer(MobileControls.MIN_DIR_HOLD + 0.05).timeout
	await process_frame
	_check(not Input.is_action_pressed("move_left"), "soltar ratón libera move_left")
	# Móvil real: Godot entrega primero el clic emulado y después el toque (mismo dedo)
	var mc3 := MobileControls.new()
	root.add_child(mc3)
	await process_frame
	var right := mc3._joy_center + Vector2(mc3.pad_radius * 0.6, 0)
	var up := mc3._joy_center + Vector2(0, -mc3.pad_radius * 0.6)
	var mclick := InputEventMouseButton.new()
	mclick.button_index = MOUSE_BUTTON_LEFT
	mclick.pressed = true
	mclick.position = right
	mc3._input(mclick)
	var t3 := InputEventScreenTouch.new()
	t3.index = 0
	t3.pressed = true
	t3.position = right
	mc3._input(t3)
	_check(Input.is_action_pressed("move_right"), "clic emulado + toque: derecha")
	mclick.pressed = false
	mc3._input(mclick)
	t3.pressed = false
	mc3._input(t3)
	await create_timer(MobileControls.MIN_DIR_HOLD + 0.05).timeout
	await process_frame
	_check(not Input.is_action_pressed("move_right"), "al soltar el dedo no se queda bloqueado a la derecha")
	t3.pressed = true
	t3.position = up
	mc3._input(t3)
	_check(Input.is_action_pressed("move_up") and not Input.is_action_pressed("move_right"), "luego se puede ir hacia otro lado")
	# Fin de toque perdido: un toque nuevo en la cruceta la retoma
	t3.index = 2
	t3.position = right
	mc3._input(t3)
	_check(Input.is_action_pressed("move_right") and not Input.is_action_pressed("move_up"), "toque nuevo retoma la cruceta")
	mc3.release_all()
	_check(not Input.is_action_pressed("move_right"), "release_all suelta la dirección")
	# Pulsación larga: al soltar se libera al momento (no se da un paso de más)
	t3.index = 3
	t3.pressed = true
	t3.position = up
	mc3._input(t3)
	await create_timer(MobileControls.MIN_DIR_HOLD + 0.05).timeout
	t3.pressed = false
	mc3._input(t3)
	_check(not Input.is_action_pressed("move_up"), "pulsación larga: soltar libera al instante")
	mc.queue_free()
	mc2.queue_free()
	mc3.queue_free()
	print("NPCEntity")
	var npc := NPCEntity.new()
	npc.setup_town({"type": "guard", "name": "Guardia", "x": 5, "y": 5})
	npc.face_towards(6, 5)
	_check(npc.heading == 2, "el NPC mira al jugador (este)")
	npc.face_towards(5, 4)
	_check(npc.heading == 1, "el NPC mira al jugador (norte)")
	npc.free()

	print("CharacterCustomization")
	_check(CharacterCustomization.race_to_server("dwarf") == 2, "raza dwarf -> 2")
	_check(CharacterCustomization.race_from_server(3) == "creature", "raza 3 -> creature")
	_check(CharacterCustomization.class_to_server("warrior") == "guerrero", "clase warrior -> guerrero")
	_check(CharacterCustomization.class_from_server("mago") == "mage", "clase mago -> mage")

	_check(CharacterCustomization.can_cast_spells("mage") and CharacterCustomization.can_cast_spells("clerigo"), "mago y clérigo lanzan hechizos")
	_check(not CharacterCustomization.can_cast_spells("warrior") and not CharacterCustomization.can_cast_spells("guerrero"), "el guerrero no lanza hechizos")

	print("Puertas")
	var town := WorldMaps.build_layers("newbie_city")
	# (40,10) es una puerta cerrada (16) con su hoja derecha (41,10) = 18
	_check(not WorldMaps.is_walkable(town, 40, 10), "puerta cerrada bloquea a los NPCs")
	_check(WorldMaps.is_walkable(town, 40, 10, true), "el jugador puede cruzar la puerta")
	_check(WorldMaps.open_door(town, 40, 10), "empujar la puerta la abre")
	_check(WorldMaps.door_at(town, 40, 10) == 9 and WorldMaps.door_at(town, 41, 10) == 17, "se abren las dos hojas de la puerta doble")
	_check(not WorldMaps.open_door(town, 40, 10), "una puerta abierta no se vuelve a abrir")
	_check(WorldMaps.door_at(WorldMaps.build_layers("newbie_city"), 40, 10) == 16, "abrir no modifica los datos del mapa en caché")
	# Puertas online: el servidor manda el estado de cada hoja
	_check(WorldMaps.set_door_open(town, 41, 10, false) and WorldMaps.door_at(town, 41, 10) == 18, "el servidor cierra una hoja (conserva el lado)")
	_check(not WorldMaps.set_door_open(town, 41, 10, false), "cerrar una hoja ya cerrada no cambia nada")
	_check(WorldMaps.set_door_open(town, 41, 10, true) and WorldMaps.door_at(town, 41, 10) == 17, "el servidor abre una hoja")
	_check(not WorldMaps.set_door_open(town, 20, 20, true), "sin puerta no hay nada que abrir")

	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "FALLÓ", failures])
	# Mundo continuo: contenido del otro lado del borde ('neighbor_view'), ya en casillas del mapa actual
	var nv := NeighborView.new()
	nv.apply_view({"map": "training_fields", "players": [{"username": "Ana", "x": 5, "y": -3}],
		"npcs": [{"name": "Lobo", "x": -2, "y": 4, "behavior": {"hostile": true}}], "items": [{"itemId": "GOLD", "x": 61, "y": 9}]})
	var ents := nv.entries("training_fields")
	_check(ents.size() == 3 and ents[0].kind == "player" and ents[0].y == -3, "neighbor_view: jugador del mapa norte en y negativa")
	_check(ents[1].hostile and ents[2].kind == "gold", "neighbor_view: monstruo hostil y oro del suelo")
	_check(nv.entries("newbie_city").is_empty(), "neighbor_view de otro mapa se ignora")
	nv.free()
	quit(1 if failures > 0 else 0)
