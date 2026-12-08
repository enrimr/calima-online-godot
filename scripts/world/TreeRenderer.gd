extends Node2D
class_name TreeRenderer

## Árboles grandes como en la web, en dos pasadas:
## - canopy_only = false: el árbol entero, por debajo de jugadores y NPCs.
## - canopy_only = true: solo la franja de la copa que sobresale por encima de
##   la casilla del árbol, por encima de jugadores y NPCs. Así quien camina por
##   detrás del árbol (al norte del tronco) queda oculto bajo la copa.

var canopy_only := false
var _trees: Array = []  # [tile, x, y] ordenados de arriba abajo

func _init(p_canopy_only: bool = false) -> void:
	canopy_only = p_canopy_only

func set_layers(layers: Dictionary) -> void:
	_trees.clear()
	var base: Array = layers.get("map", [])
	for y in range(base.size()):
		var row: Array = base[y]
		for x in range(row.size()):
			if CozyTrees.is_tree(row[x]):
				_trees.append([row[x], x, y])
	queue_redraw()

func _draw() -> void:
	var ts := GameConfig.TILE_SIZE
	for t in _trees:
		var tex := CozyTrees.pick_texture(t[0], t[1], t[2])
		if tex == null:
			continue
		var tile_pos := Vector2(t[1] * ts, t[2] * ts)
		var pos := tile_pos + CozyTrees.draw_offset(t[1], t[2], ts)
		if canopy_only:
			var h := minf(tex.get_height(), tile_pos.y - pos.y)
			if h > 0:
				draw_texture_rect_region(tex, Rect2(pos, Vector2(tex.get_width(), h)),
					Rect2(0, 0, tex.get_width(), h))
		else:
			draw_texture(tex, pos)
