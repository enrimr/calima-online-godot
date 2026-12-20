extends SceneTree

## Tests headless de NPCs, enemigos, techos y diálogos (paridad con el front web).
## Ejecutar: godot --headless --path . --script res://tests/test_npcs.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	print("EnemyTypes")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var cfg: Dictionary = WorldMaps.get_map("dark_forest_center").enemies
	var plan := EnemyTypes.spawn_plan(cfg, rng)
	_check(plan.size() > 0 and plan.size() <= EnemyTypes.MAX_PER_MAP, "plan de spawn limitado (%d)" % plan.size())
	_check(EnemyTypes.spawn_plan({"enabled": false}, rng).is_empty(), "mapa sin enemigos no genera spawns")
	_check(EnemyTypes.scaled("wolf", 3).hp > EnemyTypes.get_stats("wolf").hp, "stats escalan con el nivel")
	for map_id in WorldMaps.list_maps():
		var c = WorldMaps.get_map(map_id).get("enemies", {})
		if c is Dictionary:
			for t in c.get("types", []):
				_check(EnemyTypes.STATS.has(t.type), "%s: tipo %s definido" % [map_id, t.type])
	_check(NPCController.step_towards(Vector2i(0, 0), Vector2i(3, 1)) == Vector2i.RIGHT, "persecución: eje mayor primero")

	print("Techos")
	var city := WorldMaps.build_layers("newbie_city")
	var roofs := RoofRenderer.new()
	roofs.set_layers(city)
	_check(roofs.buildings.size() >= 4, "newbie_city tiene edificios con techo (%d)" % roofs.buildings.size())
	_check(roofs.building_at(7, 7) >= 0, "dentro de un edificio se oculta su techo")
	_check(roofs.building_at(int(city.spawn.x), int(city.spawn.y)) == -1, "en la calle se ven los techos")
	roofs.free()

	print("Juego offline")
	var gs = root.get_node_or_null("GameState")
	gs.is_online = false
	gs.current_map = "newbie_city"
	var game = load("res://scripts/core/Game.gd").new()
	root.add_child(game)
	await process_frame
	_check(gs.npcs.size() == WorldMaps.get_map("newbie_city").npcs.size(), "NPCs de ciudad colocados (%d)" % gs.npcs.size())
	_check(gs.enemies.is_empty(), "sin enemigos en zona segura")
	var banker = gs.npcs[0]
	_check(gs.check_npc_collision(banker.grid_x, banker.grid_y), "los NPCs bloquean el paso")
	gs.player.set_grid_position(banker.grid_x, banker.grid_y + 1)
	_check(game.npc_controller.interact(banker.grid_x, banker.grid_y), "hablar con el banquero")
	_check(game.ui_layer.get_node_or_null("NPCDialog") != null, "se abre el diálogo")
	game.npc_controller.close_dialog()

	game.load_map("dark_forest_center", -1, -1, true)
	_check(gs.enemies.size() > 0, "enemigos locales en dark_forest_center (%d)" % gs.enemies.size())
	var e = gs.enemies[0]
	var free_spot := Vector2i(-1, -1)
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if gs.is_walkable(e.grid_x + d.x, e.grid_y + d.y) and not game.npc_controller._occupied(e.grid_x + d.x, e.grid_y + d.y):
			free_spot = Vector2i(e.grid_x + d.x, e.grid_y + d.y)
			break
	gs.player.set_grid_position(free_spot.x, free_spot.y)
	var gold_before: int = gs.player.gold
	var hits := 0
	while e.is_alive and hits < 200:
		game.npc_controller.attack_at(e.grid_x, e.grid_y)
		hits += 1
	_check(not e.is_alive and gs.player.gold > gold_before, "matar un enemigo da oro (%d golpes)" % hits)
	_check(not gs.enemies.has(e), "el enemigo muerto sale de la lista")

	print("Eventos de NPCs del servidor")
	var nc = game.npc_controller
	nc._on_npc_spawned({"instanceId": "n1", "name": "Lobo Salvaje", "position": {"x": 5, "y": 5, "map": gs.current_map},
		"stats": {"hp": 40, "maxHp": 40, "level": 3}, "behavior": {"hostile": true}, "isAlive": true})
	nc._on_npc_spawned({"instanceId": "n2", "name": "Otro", "position": {"x": 6, "y": 6, "map": "otro_mapa"}, "stats": {"hp": 1, "maxHp": 1}})
	_check(gs.synced_npcs.has("n1") and not gs.synced_npcs.has("n2"), "npc_spawned solo añade NPCs del mapa actual")
	nc._on_npc_spawned({"instanceId": "pet1", "name": "Lobo", "position": {"x": 9, "y": 9, "map": gs.current_map},
		"stats": {"hp": 40, "maxHp": 40, "level": 3}, "behavior": {"hostile": true}, "isAlive": true, "petOf": {"name": "Ana"}})
	_check(gs.synced_npcs.pet1.pet_owner == "Ana", "la mascota de un Domador sabe quién es su dueño")
	var before_pet: int = gs.synced_npcs.pet1.hp
	nc.attack_at(9, 9)
	_check(gs.synced_npcs.pet1.hp == before_pet, "no se ataca a la mascota de otro jugador")
	nc._on_npc_combat_action({"instanceId": "pet1", "targetInstanceId": "n1", "damage": 3})
	nc._on_npc_died({"instanceId": "pet1", "despawn": true})
	nc._on_npc_moved({"instanceId": "n1", "position": {"x": 6, "y": 5}})
	_check(gs.synced_npcs.n1.grid_x == 6 and gs.check_npc_collision(6, 5), "npc_moved actualiza posición y colisión")
	nc._on_npc_hp_changed({"instanceId": "n1", "hp": 10, "maxHp": 40})
	_check(gs.synced_npcs.n1.hp == 10, "npc_hp_changed actualiza la vida")
	nc._on_npc_died({"instanceId": "n1"})
	_check(not gs.synced_npcs.has("n1"), "npc_died elimina el NPC")
	nc._on_map_changed({"newMap": gs.current_map, "npcs": [{"instanceId": "n3", "name": "Goblin", "position": {"x": 7, "y": 7, "map": gs.current_map}, "stats": {"hp": 5, "maxHp": 5}}]})
	_check(gs.synced_npcs.size() == 1 and gs.synced_npcs.has("n3"), "map_changed reemplaza la lista de NPCs")

	print("Muerte y resurrección online (la decide el servidor)")
	var was_online: bool = gs.is_online
	gs.is_online = true
	gs.player.resurrect()
	gs.player.hp = 5
	nc._on_npc_attacked_player({"npcName": "Goblin", "damage": 10})
	_check(not gs.player.is_alive and gs.player.is_ghost, "vida 0 por daño del servidor → fantasma")
	_check(nc._awaiting_resurrection, "se pedirá la resurrección al servidor")
	nc._on_hp_corrected({"hp": 100, "maxHp": 100})
	_check(gs.player.is_ghost, "un fantasma no revive por una corrección de vida")
	var death_pos := Vector2i(gs.player.grid_x, gs.player.grid_y)
	await create_timer(3.5).timeout
	_check(gs.player.is_ghost and Vector2i(gs.player.grid_x, gs.player.grid_y) == death_pos, "no hay resurrección automática: sigues fantasma donde caíste")
	var priest := NPCEntity.new()
	priest.setup_town({"type": "priest", "name": "Sacerdote", "x": 1, "y": 1})
	var vendor := NPCEntity.new()
	vendor.setup_town({"type": "merchant", "name": "Mercader", "x": 1, "y": 1})
	_check(NPCController.can_resurrect(priest) and not NPCController.can_resurrect(vendor), "solo el sacerdote resucita")
	_check(not nc.resurrect_with(vendor) and gs.player.is_ghost, "otro NPC no te resucita")
	nc._on_resurrect_result({"success": true, "hp": 120, "maxHp": 120})
	_check(gs.player.is_alive and gs.player.hp == 120 and gs.player.max_hp == 120, "revive con la vida que dice el servidor")
	_check(not nc.resurrect_with(priest), "si estás vivo el sacerdote no hace nada")
	gs.is_online = false
	gs.player.die("Lobo")
	nc._on_local_player_died("Lobo")
	_check(gs.player.is_ghost, "offline: también quedas fantasma")
	_check(nc.resurrect_with(priest) and gs.player.is_alive and not gs.player.is_ghost and gs.player.hp == gs.player.max_hp, "offline: el sacerdote te resucita con la vida llena")
	# Hogueras (offline): descansar la hace tuya; de fantasma solo reavivas en la tuya
	var fire_a := NPCEntity.new()
	fire_a.setup_town({"type": "bonfire", "name": "Hoguera A", "x": 3, "y": 3})
	var fire_b := NPCEntity.new()
	fire_b.setup_town({"type": "bonfire", "name": "Hoguera B", "x": 9, "y": 9})
	_check(NPCController.is_bonfire(fire_a) and not NPCController.is_bonfire(priest), "la hoguera se reconoce")
	gs.player.hp = 1
	_check(nc.use_bonfire(fire_a) and gs.player.hp == gs.player.max_hp, "descansar en la hoguera te cura")
	gs.player.die("Lobo")
	nc._on_local_player_died("Lobo")
	_check(not nc.use_bonfire(fire_b) and gs.player.is_ghost, "otra hoguera no te reaviva")
	_check(nc.use_bonfire(fire_a) and not gs.player.is_ghost, "reavivas en tu hoguera")
	nc._on_bonfire_result({"success": false, "reason": "x"})
	_check(not gs.player.is_ghost, "un rechazo no cambia tu estado")
	fire_a.free()
	fire_b.free()
	priest.free()
	vendor.free()
	gs.is_online = was_online
	game.queue_free()
	await process_frame

	print("Animales")
	for lk in ["horse", "chicken", "bird", "worm", "cow", "sheep"]:
		var an := NPCEntity.new()
		an.setup_synced({"instanceId": "a-" + lk, "name": lk, "look": lk, "behavior": {"hostile": false, "animal": true}, "position": {"x": 3, "y": 3}})
		_check(an.look == lk and NPCEntity.CREATURE_LOOKS.has(lk), "animal %s con dibujo propio" % lk)
		an.free()
	_check(NPCEntity.hash_string("abc") == 440920331, "misma FNV-1a que el servidor y la web")
	var h1 := NPCEntity.new()
	h1.setup_synced({"instanceId": "h1", "name": "Caballo", "look": "horse", "variant": 4, "position": {"x": 1, "y": 1}})
	_check(h1.variant == 4, "el caballo usa el pelaje que manda el servidor")
	h1.free()
	var h2 := NPCEntity.new()
	h2.setup_synced({"instanceId": "abc", "name": "Pájaro", "look": "bird", "position": {"x": 1, "y": 1}})
	_check(h2.variant == 440920331 % NPCEntity.BIRD_COLORS.size(), "sin variant, el color sale del instanceId")
	h2.free()
	var bird := NPCEntity.new()
	bird.setup_synced({"instanceId": "b1", "name": "Pájaro", "look": "bird", "position": {"x": 2, "y": 2}})
	bird.move_to(14, 2)
	_check(bird._fly_t == 0.0 and bird.position.x < 3 * GameConfig.TILE_SIZE, "el pájaro despega en vez de aparecer de golpe")
	bird._process(bird._fly_dur * 0.5)
	bird.update_pose()
	_check(bird.pose.offset.y < -30.0, "a mitad del vuelo va por el aire")
	bird._process(bird._fly_dur)
	_check(bird.position == Vector2(14, 2) * GameConfig.TILE_SIZE, "aterriza en el destino")
	bird.free()

	print("Apariencias")
	for t in EnemyTypes.STATS:
		_check(NPCEntity.resolve_look("enemy", t, "", true) == t, "enemigo %s tiene aspecto propio" % t)
	_check(NPCEntity.resolve_look("synced", "", "Troll de montaña", true) == "mountain_troll", "online: nombre más específico gana (troll de montaña)")
	_check(NPCEntity.resolve_look("synced", "", "Lobo gris", true) == "wolf", "online: 'Lobo gris' se dibuja como lobo")
	_check(NPCEntity.resolve_look("synced", "", "Cosa rara", true) == "monster", "online: tipo desconocido → criatura genérica")
	_check(NPCEntity.resolve_look("synced", "", "Guardia Real", false) == "guard", "online: NPC pacífico por nombre → rol")
	var role_by_type := {}
	for map_id in WorldMaps.list_maps():
		for n in WorldMaps.get_map(map_id).get("npcs", []):
			if n is Dictionary and n.has("type"):
				role_by_type[str(n.type)] = NPCEntity.resolve_look("town", str(n.type), str(n.get("name", "")), false)
	for t in role_by_type:
		_check(role_by_type[t] != "", "NPC %s tiene aspecto de oficio (%s)" % [t, role_by_type[t]])
	_check(NPCEntity.resolve_look("town", "training_master", "", false) == "trainer", "training_master → entrenador")
	var drawn: Array = []
	for t in EnemyTypes.STATS.keys() + ["monster"]:
		var en := NPCEntity.new()
		if t == "monster":
			en.setup_synced({"name": "Cosa rara", "behavior": {"hostile": true}})
		else:
			en.setup_enemy(t, 2, 1, 1)
		en.heading = 3
		root.add_child(en)
		drawn.append(en)
	for t in role_by_type:
		var n := NPCEntity.new()
		n.setup_town({"type": t, "name": t, "x": 1, "y": 1})
		root.add_child(n)
		drawn.append(n)
	await process_frame
	await process_frame
	_check(drawn.size() > 20, "se dibujan todos los aspectos sin errores (%d)" % drawn.size())
	for d in drawn:
		d.queue_free()

	print("Animación de enemigos")
	_check(NPCEntity.motion_style("wolf") == "gallop" and NPCEntity.motion_style("bat") == "hover" and NPCEntity.motion_style("slime") == "blob" and NPCEntity.motion_style("spider") == "scuttle" and NPCEntity.motion_style("orc") == "walk", "estilo de movimiento por tipo")
	var w := NPCEntity.new()
	w.setup_enemy("wolf", 1, 5, 5)
	root.add_child(w)
	var ts := float(GameConfig.TILE_SIZE)
	w.move_to(6, 5)
	_check(w.grid_x == 6 and w.position.x < 6 * ts, "se desliza en vez de saltar de casilla")
	w._process(NPCEntity.MOVE_DURATION * 0.5)
	_check(w.position.x > 5 * ts and w.position.x < 6 * ts and w.pose.moving, "a mitad del paso está entre casillas")
	_check(w.pose.offset.y < 0.0, "el lobo se eleva al galopar")
	w._process(NPCEntity.MOVE_DURATION)
	_check(is_equal_approx(w.position.x, 6 * ts) and not w.pose.moving, "llega a la casilla destino")
	w.move_to(20, 5)
	_check(is_equal_approx(w.position.x, 20 * ts), "si reaparece lejos no se desliza")
	w.set_hp(w.hp - 1)
	w._process(0.05)
	_check(w.pose.flash > 0.0 and w.pose.scale.y < 1.0, "destello y aplastamiento al recibir daño")
	w._process(NPCEntity.HIT_DURATION)
	_check(w.pose.flash == 0.0, "el golpe se apaga")
	w.play_attack(21, 5)
	w._process(NPCEntity.ATTACK_DURATION * 0.6)
	_check(w.pose.offset.x > 2.0, "embiste hacia el objetivo")
	w._process(NPCEntity.ATTACK_DURATION)
	var y0: float = w.pose.scale.y
	w._process(0.4)
	_check(not is_equal_approx(y0, w.pose.scale.y), "respira en reposo")
	w.queue_free()

	print("Jefes del tubo volcánico y mar de nubes")
	_check("tibicena" in NPCEntity.CREATURE_LOOKS and "guayota" in NPCEntity.CREATURE_LOOKS, "Tibicena y Guayota tienen dibujo")
	_check(WorldMaps.has_map("lava_tube"), "existe el Tubo Volcánico")
	var crater_portals: Array = WorldMaps.get_map("volcano_crater").get("portals", [])
	_check(crater_portals.any(func(p): return str(p.get("targetMap", "")) == "lava_tube"), "el cráter lleva al tubo")
	_check(CloudSea.is_high_map("roque_nublo") and not CloudSea.is_high_map("newbie_city"), "mar de nubes solo en mapas altos")
	var a := CloudSea.layout(Vector2(800, 600), Vector2.ZERO, 32.0, 0.0)
	var b := CloudSea.layout(Vector2(800, 600), Vector2.ZERO, 32.0, 10.0)
	_check(a.size() == CloudSea.CLOUDS and a[1].pos != b[1].pos, "las nubes se desplazan")
	for lk in ["tibicena", "guayota"]:
		var boss := NPCEntity.new()
		root.add_child(boss)
		boss.set("look", lk)
		boss.queue_redraw()
		boss.queue_free()
	print("OK (%d fallos)" % failures if failures == 0 else "FALLOS: %d" % failures)
	quit(1 if failures > 0 else 0)
