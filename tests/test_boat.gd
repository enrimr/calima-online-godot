extends SceneTree

## Tests headless de la barca (serrucho, Carpintería, navegación) y de la colocación
## de Inventario/Hechizos para que no tapen al jugador en mitad de la pantalla.
## Ejecutar: godot --headless --path . --script res://tests/test_boat.gd

const UIScale = preload("res://scripts/ui/UIScale.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ ", msg)
	else:
		failures += 1
		printerr("  ✗ ", msg)

func _initialize() -> void:
	await process_frame
	print("Serrucho y Carpintería")
	var p = load("res://scripts/entities/Player.gd").new()
	p.gold = 1000
	check(ItemSystem.shop_items("merchant_general").any(func(e): return e.itemId == "CARPENTER_SAW" and int(e.price) == 150), "el Mercader Andrés vende el serrucho por 150")
	check(ItemIcon.kind_of("CARPENTER_SAW") == "saw", "el serrucho tiene icono propio")
	check(Boat.check_build(p, true).reason == "no_tool", "sin serrucho no se construye")
	check(ItemSystem.buy(p, "merchant_general", "CARPENTER_SAW", 1).ok, "comprar el serrucho")
	check(Boat.check_build(p, true).reason == "low_skill", "con Carpintería 1 no se construye")
	check(not ItemSystem.use_item(p, "CARPENTER_SAW").ok, "sin madera el serrucho no hace nada")
	ItemSystem.add_item(p, "WOOD", 200)
	var r := ItemSystem.use_item(p, "CARPENTER_SAW")
	check(r.ok and ItemSystem.count(p, "WOOD") == 195 and ItemSystem.count(p, "ARROW") == 5, "usar el serrucho: -5 madera, +5 flechas")
	check(p.carpentry == 2, "y sube Carpintería")
	for i in 30:
		ItemSystem.use_item(p, "CARPENTER_SAW")
	check(p.carpentry >= Boat.BOAT_MIN_CARPENTRY, "practicando se llega a Carpintería %d (%d)" % [Boat.BOAT_MIN_CARPENTRY, p.carpentry])
	check(Boat.check_build(p, false).reason == "not_near_water", "hay que estar junto al agua")
	check(Boat.check_build(p, true).reason == "not_enough_wood", "faltan 10.000 de madera")
	ItemSystem.add_item(p, "WOOD", Boat.BOAT_WOOD_COST)
	check(Boat.check_build(p, true).ok, "con todo se puede construir")
	var wood: int = ItemSystem.count(p, "WOOD")
	check(Boat.build_local(p) and p.has_boat and ItemSystem.count(p, "WOOD") == wood - Boat.BOAT_WOOD_COST, "construirla gasta la madera")
	check(Boat.check_build(p, true).reason == "already", "no se construye dos veces")
	var save := ItemSystem.save_data(p)
	check(int(save.skills.carpentry) == p.carpentry, "Carpintería se guarda en el servidor (skills.carpentry)")
	var q = load("res://scripts/entities/Player.gd").new()
	ItemSystem.load_from(q, {"inventory": [], "skills": {"carpentry": 12}, "hasBoat": true})
	check(q.carpentry == 12 and q.has_boat, "game_joined carga Carpintería y la barca")
	ItemSystem.load_from(q, {"inventory": [], "skills": {"carpentry": 3, "tailoring": 7, "cooking": 4, "taming": 2}})
	var resaved := ItemSystem.save_data(q)
	check(int(resaved.skills.tailoring) == 7 and int(resaved.skills.cooking) == 4 and int(resaved.skills.taming) == 2, "las skills de las profesiones nuevas se reenvían al guardar")
	check(Boat.failure_message({"reason": "low_skill", "need": 10}).contains("nivel 10"), "mensaje de boat_build_failed")
	p.free()
	q.free()

	print("Navegación y barca visible")
	root.size = Vector2i(1280, 720)
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var gs = game.game_state
	var pl = gs.player
	# Agua junto al jugador (el mapa inicial puede no tenerla cerca)
	var base: Array = gs.map_layers.get("map", []) if not gs.map_layers.is_empty() else gs.map
	var land0 := Vector2i(pl.grid_x, pl.grid_y)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = land0 + d
		if gs.is_walkable(c.x, c.y, true) and not gs.check_npc_collision(c.x, c.y) and not gs.check_enemy_collision(c.x, c.y):
			base[c.y][c.x] = Boat.WATER_TILE
			break
	var water := _find_water(gs)
	check(water != Vector2i(-1, -1), "el mapa tiene agua junto a tierra (%s)" % water)
	if water != Vector2i(-1, -1):
		var land := _land_next_to(gs, water)
		pl.set_grid_position(land.x, land.y)
		pl.has_boat = false
		check(not pl.try_move(water.x - land.x, water.y - land.y), "sin barca no se entra en el agua")
		check(Boat.near_water(gs, land.x, land.y), "junto al agua")
		pl.has_boat = true
		check(not pl.try_move(water.x - land.x, water.y - land.y), "con barca sin equipar no se entra en el agua")
		ItemSystem.add_item(pl, "BOAT", 1)
		var far := Boat.toggle_board(pl, null)
		check(not far.ok, "sin mapa no te montas")
		var board: Dictionary = ItemSystem.use_item(pl, "BOAT")
		check(board.ok and Boat.is_aboard(pl) and Boat.is_water(gs, pl.grid_x, pl.grid_y), "equipar la barca al borde del agua te monta en el agua: %s" % board.message)
		pl.update_boat()
		var on_water := Vector2i(pl.grid_x, pl.grid_y)
		check(not Boat.can_enter(pl, gs, land.x, land.y, true), "montado no se pisa tierra: hay que desequiparla")
		var leave: Dictionary = ItemSystem.use_item(pl, "BOAT")
		check(leave.ok and not Boat.is_aboard(pl) and not Boat.is_water(gs, pl.grid_x, pl.grid_y), "desequiparla te baja a la orilla")
		check(ItemSystem.use_item(pl, "BOAT").ok and Vector2i(pl.grid_x, pl.grid_y) == on_water or Boat.is_aboard(pl), "se vuelve a montar")
		pl.set_grid_position(land.x, land.y)
		pl.boat_equipped = "BOAT"
		check(pl.try_move(water.x - land.x, water.y - land.y), "con barca se navega por el agua")
		check(pl.get_node_or_null("BoatBack") != null and pl.get_node("BoatBack").visible and pl.get_node("BoatFront").visible, "el personaje se ve dentro de la barca")
		var op = load("res://scripts/entities/OnlinePlayer.gd").new()
		game.add_child(op)
		op.setup({"socketId": "x", "username": "Otro", "position": {"x": water.x, "y": water.y}})
		check(op.is_sailing(), "los demás jugadores en el agua también se ven en barca")
		op.set_grid_position(land.x, land.y, false)
		check(not op.is_sailing(), "y en tierra sin barca")

	print("Inventario y hechizos no tapan al jugador")
	for vp_size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await _check_panels(game, vp_size, false)
	UIScale.override_scale = 3.0
	game._setup_mobile_controls(true)
	for vp_size in [Vector2i(1170, 2532), Vector2i(2532, 1170)]:
		await _check_panels(game, vp_size, true)
	UIScale.override_scale = 0.0
	quit(1 if failures > 0 else 0)

func _check_panels(game, vp_size: Vector2i, mobile: bool) -> void:
	root.size = vp_size
	await process_frame
	game._layout_ui()
	for t in ["inventory", "spells"]:
		game.panels.close()
		game._toggle_panel(t)
		for i in 3:
			await process_frame
		game._process(0.0)
		var vp: Vector2 = root.get_visible_rect().size
		var r: Rect2 = game.panels._panel.get_global_rect()
		var player_screen: Vector2 = vp * 0.5 - game.camera.offset * game.camera.zoom
		var label := "%s %dx%d%s" % [t, vp_size.x, vp_size.y, " (móvil)" if mobile else ""]
		check(not r.has_point(player_screen), "%s: el jugador (%d,%d) queda fuera de la ventana %s" % [label, int(player_screen.x), int(player_screen.y), r])
		check(r.end.x <= vp.x + 0.5 and r.position.x >= -0.5, "%s: ventana dentro de la pantalla" % label)
		if not mobile:
			check(r.end.x >= vp.x - 40.0, "%s: en escritorio va pegada a la derecha" % label)
	game.panels.close()
	game._process(0.0)
	check(game.camera.offset == Vector2.ZERO, "al cerrar, la cámara vuelve a centrar al jugador")

func _find_water(gs) -> Vector2i:
	var base: Array = gs.map_layers.get("map", gs.map) if not gs.map_layers.is_empty() else gs.map
	for y in range(1, base.size() - 1):
		for x in range(1, base[y].size() - 1):
			if int(base[y][x]) == Boat.WATER_TILE and _land_next_to(gs, Vector2i(x, y)) != Vector2i(-1, -1):
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _land_next_to(gs, w: Vector2i) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = w + d
		if gs.is_walkable(c.x, c.y, true) and not gs.check_npc_collision(c.x, c.y) and not gs.check_enemy_collision(c.x, c.y):
			return c
	return Vector2i(-1, -1)
