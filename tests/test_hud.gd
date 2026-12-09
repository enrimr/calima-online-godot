extends SceneTree

## Tests headless del HUD: color de la vida y barra de daño retrasado.
## Ejecutar: godot --headless --path . --script res://tests/test_hud.gd

const GameHUD = preload("res://scripts/ui/GameHUD.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	check(GameHUD.hp_color(1.0) != GameHUD.hp_color(0.4), "color distinto con vida media")
	check(GameHUD.hp_color(0.4) != GameHUD.hp_color(0.1), "color distinto con vida crítica")
	var hud = GameHUD.new()
	root.add_child(hud)
	await process_frame
	hud.update_stats(100, 100, 50, 50, 1, 0, "Ullathorpe", Vector2i(5, 5))
	check(is_equal_approx(hud.hp_trail, 1.0), "la barra retrasada empieza llena")
	hud.update_stats(40, 100, 50, 50, 1, 0, "Ullathorpe", Vector2i(5, 5))
	check(hud.hp_trail > 0.4, "tras el daño la barra retrasada se queda atrás")
	hud._process(5.0)
	check(is_equal_approx(hud.hp_trail, 0.4), "la barra retrasada alcanza a la vida real")
	hud.update_stats(90, 100, 50, 50, 1, 0, "Ullathorpe", Vector2i(5, 5))
	check(is_equal_approx(hud.hp_trail, 0.9), "al curarse la barra retrasada salta")
	# Mismo diseño que el HUD web: alto igual al de los botones (40) y mapa/posición solo si cabe
	check(is_equal_approx(hud.size.y, GameHUD.HEIGHT * hud.ui_scale) and is_equal_approx(GameHUD.HEIGHT, 40.0), "HUD de una fila + barra de experiencia (alto 40)")
	hud.width_override = GameHUD.MIN_WIDTH
	hud._layout()
	check(not hud.shows_location(), "estrecho: sin mapa ni posición (como el web móvil)")
	hud.width_override = GameHUD.BASE_WIDTH
	hud._layout()
	check(hud.shows_location(), "ancho: muestra mapa y posición")
	var btn := Button.new()
	GameHUD.style_top_button(btn, "menu", "Menú")
	check(btn.text == "" and btn.get_meta("hud_icon") == "menu" and btn.tooltip_text == "Menú", "botón superior con icono, sin texto")
	btn.free()
	hud.queue_free()
	print("FALLOS: %d" % failures)
	quit(1 if failures > 0 else 0)
