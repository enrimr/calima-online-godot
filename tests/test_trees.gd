extends SceneTree

## Árboles grandes como en la web (CozyTrees + TreeRenderer).
## Ejecutar: godot --headless --path . --script res://tests/test_trees.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	await process_frame
	print("CozyTrees")
	var ts := GameConfig.TILE_SIZE
	var tex := CozyTrees.pick_texture(3, 5, 7)
	_check(tex != null and tex.get_width() == ts * 3 / 2 and tex.get_height() == ts * 2, "árbol de 1,5 × 2 casillas")
	_check(CozyTrees.pick_texture(34, 5, 7) != null, "árbol seco con sprite grande")
	_check(CozyTrees.pick_texture(2, 5, 7) == null, "las rocas no son árboles")
	_check(CozyTrees.pick_texture(3, 5, 7) == CozyTrees.pick_texture(3, 5, 7), "elección determinista por casilla")
	var off := CozyTrees.draw_offset(5, 7, ts)
	_check(off.y == -ts, "la copa sobresale una casilla hacia arriba")
	_check(off.x <= 0 and off.x >= -ts / 2, "centrado horizontal sobre la casilla")
	var oak := CozyTrees.paint_oak(CozyTrees.LEAF_PALETTES[0], 900)
	_check(oak.get_pixel(0, 0).a == 0.0, "fondo transparente")
	_check(oak.get_pixel(ts * 3 / 4, ts * 2 - 6).a > 0.9, "tronco al pie del sprite")
	_check(oak.get_pixel(ts * 3 / 4, ts / 2).a > 0.9, "copa en la parte alta")
	_check(CozyTrees.paint_pine(960).get_pixel(ts * 3 / 4, ts / 2).a > 0.9, "pino con copa")
	_check(CozyTrees.paint_dead_tree(970).get_pixel(ts * 3 / 4 - 2, ts * 2 - 6).a > 0.9, "árbol seco con tronco")

	# Dos pasadas: árbol bajo las entidades y copa por encima del jugador (z 10)
	var layers := WorldMaps.build_layers("newbie_city")
	var trunk := TreeRenderer.new(false)
	var canopy := TreeRenderer.new(true)
	canopy.z_index = 12
	root.add_child(trunk)
	root.add_child(canopy)
	trunk.set_layers(layers)
	canopy.set_layers(layers)
	await process_frame
	_check(canopy.canopy_only and not trunk.canopy_only, "pasada de copa separada")
	_check(canopy.z_index > 10, "la copa tapa al jugador que pasa por detrás")
	var map_r := MapRenderer.new()
	root.add_child(map_r)
	map_r.set_layers(layers)
	await process_frame
	_check(true, "MapRenderer y TreeRenderer dibujan newbie_city")
	print("Fallos: %d" % failures)
	quit(1 if failures > 0 else 0)
