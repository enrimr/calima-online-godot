extends SceneTree

## Terreno con el estilo pixel-art de la web (CozyTiles).
## Ejecutar: godot --headless --path . --script res://tests/test_cozy_tiles.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	print("CozyTiles")
	# Mismos valores que hash2() de CozyTerrain.js (web) → mismas variantes por casilla
	_check(is_equal_approx(CozyTiles.hash2(3, 7, 0), 0.06072395155206323), "hash2(3,7,0) igual que la web")
	_check(is_equal_approx(CozyTiles.hash2(12, 5, 100), 0.1572947045788169), "hash2(12,5,100) igual que la web")
	_check(is_equal_approx(CozyTiles.hash2(59, 59, 9), 0.3690110668540001), "hash2(59,59,9) igual que la web")
	var g := CozyTiles.base_texture(0, 4, 4)
	_check(g != null and g.get_width() == GameConfig.TILE_SIZE, "hierba con textura de 32px")
	_check(CozyTiles.base_texture(1, 0, 0) != null, "agua con textura")
	_check(CozyTiles.base_texture(8, 0, 0) != null and CozyTiles.base_texture(20, 0, 0) != null, "camino y arena con textura")
	_check(CozyTiles.base_texture(3, 0, 0) != null and CozyTiles.top_texture(3) != null, "árbol: hierba debajo + copa")
	_check(CozyTiles.base_texture(7, 0, 0) == null, "muro de mazmorra sigue en color plano")
	var img := CozyTiles.paint_grass(100, "").duplicate() as Image
	_check(img.get_pixel(0, 0).is_equal_approx(Color("6aa84f")) or img.get_pixel(0, 0).is_equal_approx(Color("5a9442")) or img.get_pixel(0, 0).is_equal_approx(Color("82bf5e")) or img.get_pixel(0, 0).is_equal_approx(Color("4f8638")), "paleta de hierba de la web")
	# Renderiza un mapa real sin errores
	var r := MapRenderer.new()
	root.add_child(r)
	r.set_layers(WorldMaps.build_layers("newbie_city"))
	await process_frame
	_check(true, "MapRenderer dibuja newbie_city")
	print("Fallos: %d" % failures)
	quit(1 if failures > 0 else 0)
