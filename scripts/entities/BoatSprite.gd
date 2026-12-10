class_name BoatSprite
extends Node2D

## Barca de vela bajo el personaje cuando navega (drawBoat de EntityRenderers.js del web).
## Se usan dos nodos: la parte de atrás (vela, mástil y borda trasera) por detrás del
## personaje y el casco delantero por delante, para que se vea "dentro" de la barca.

const HULL := Color("8b5a2b")
const HULL_DARK := Color("5c3a1a")
const SAIL := Color("f5f0e1")
const MAST := Color("4a2f14")

var front := false:
	set(v):
		front = v
		z_index = 1 if v else -1
		queue_redraw()

func _ready() -> void:
	z_index = 1 if front else -1

func _draw() -> void:
	var t := float(GameConfig.TILE_SIZE)
	if front:
		# Casco delantero que tapa las piernas
		var hull := PackedVector2Array([
			Vector2(-t * 0.15, t * 0.62), Vector2(t * 1.15, t * 0.62),
			Vector2(t * 0.92, t * 1.0), Vector2(t * 0.08, t * 1.0)])
		draw_colored_polygon(hull, HULL)
		draw_line(Vector2(-t * 0.15, t * 0.62), Vector2(t * 1.15, t * 0.62), HULL_DARK, maxf(1.0, t * 0.06))
		draw_line(Vector2(t * 0.05, t * 0.8), Vector2(t * 0.95, t * 0.8), HULL_DARK, maxf(1.0, t * 0.03))
		return
	# Borda trasera, mástil y vela
	draw_colored_polygon(PackedVector2Array([
		Vector2(-t * 0.1, t * 0.55), Vector2(t * 1.1, t * 0.55),
		Vector2(t * 1.15, t * 0.66), Vector2(-t * 0.15, t * 0.66)]), HULL_DARK)
	draw_line(Vector2(t * 0.85, t * 0.6), Vector2(t * 0.85, -t * 0.45), MAST, maxf(1.0, t * 0.06))
	draw_colored_polygon(PackedVector2Array([
		Vector2(t * 0.88, -t * 0.4), Vector2(t * 1.3, t * 0.4), Vector2(t * 0.88, t * 0.4)]), SAIL)
	# Ondas de agua alrededor
	draw_arc(Vector2(t * 0.5, t * 1.02), t * 0.62, PI * 0.15, PI * 0.85, 10, Color(1, 1, 1, 0.45), maxf(1.0, t * 0.04))
