class_name CloudSea
extends Node2D
## Mar de nubes en los mapas altos (paridad con js/graphics/renderers/CloudSea.js):
## bancos de nubes blancas muy translúcidas que se deslizan despacio por la franja baja de la
## pantalla, con paralaje respecto a la cámara. Vive en un CanvasLayer (coordenadas de pantalla).

const HIGH_MAPS := ["roque_nublo", "mountain_city", "mountain_pass_lower", "mountain_pass_middle",
	"mountain_pass_upper", "mountain_peak", "volcano_crater"]
const CLOUDS := 16
## Bolas de cada nube sobre un lienzo de 256x96: [x, y, radio]
const PUFFS := [[60, 60, 40], [110, 46, 50], [165, 56, 44], [205, 64, 32], [130, 70, 46]]

var map_id := ""
var camera: Camera2D

static func is_high_map(id: String) -> bool:
	return id in HIGH_MAPS

## Posiciones de las nubes (misma fórmula que la web): [{pos, scale, alpha}]
static func layout(size: Vector2, cam: Vector2, tile: float, t: float) -> Array:
	var span := size.x + 320.0
	var out: Array = []
	for i in CLOUDS:
		var k := fmod(i * 0.618034, 1.0)
		var j := fmod(i * 0.414214, 1.0)
		var speed := 6.0 + 10.0 * j
		var x := fposmod(k * span + t * speed - cam.x * tile * 0.5, span) - 260.0
		var band := (0.02 + 0.12 * j) if i % 4 == 0 else (0.62 + 0.36 * j)
		var y := band * size.y - 48.0 - fmod(cam.y * tile * 0.15, 24.0)
		out.append({"pos": Vector2(x, y), "scale": 0.9 + 0.9 * k, "alpha": 0.22 if i % 4 == 0 else 0.3 + 0.18 * j})
	return out

func set_map(id: String) -> void:
	map_id = id
	visible = is_high_map(id)
	queue_redraw()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not is_high_map(map_id):
		return
	var size := get_viewport_rect().size
	var tile := float(GameConfig.TILE_SIZE)
	var cam := camera.global_position / tile if is_instance_valid(camera) else Vector2.ZERO
	# Bruma blanca en el borde inferior: el horizonte de nubes
	for b in 6:
		var y0 := size.y * (0.7 + 0.05 * b)
		draw_rect(Rect2(0, y0, size.x, size.y * 0.05), Color(0.98, 0.99, 1.0, 0.06 * (b + 1) * 0.9))
	for c in layout(size, cam, tile, Time.get_ticks_msec() / 1000.0):
		var p: Vector2 = c.pos
		var s: float = c.scale
		var a: float = c.alpha
		for puff in PUFFS:
			var center := p + Vector2(puff[0], puff[1]) * s
			var r: float = puff[2] * s
			# Degradado radial aproximado con círculos concéntricos
			for ring in 4:
				var f := 1.0 - ring * 0.22
				draw_circle(center, r * f, Color(1, 1, 1, a * 0.22))
