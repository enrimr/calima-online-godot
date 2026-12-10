extends SceneTree

## Tests headless de Opciones: tamaño de botones táctiles, sonidos y música.
## Ejecutar: godot --headless --path . --script res://tests/test_options.gd

const UIScale = preload("res://scripts/ui/UIScale.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	await process_frame  # que los autoloads ejecuten _ready
	var settings = root.get_node_or_null("Settings")
	var audio = root.get_node_or_null("AudioManager")
	check(settings != null, "autoload Settings")
	check(audio != null, "autoload AudioManager")
	if not settings or not audio:
		quit(1)
		return
	settings.save_enabled = false
	settings.set_value("button_scale", 1.0)

	# Audio: buses y efectos sintetizados
	check(AudioServer.get_bus_index("SFX") != -1 and AudioServer.get_bus_index("Music") != -1, "buses SFX y Music")
	for n in audio.SFX_NAMES:
		var s = audio.sfx.get(n)
		check(s is AudioStreamWAV and s.data.size() > 100, "efecto '%s' generado" % n)
	audio.play_sfx("attack")
	var bar: PackedByteArray = audio._make_bar(0)
	check(bar.size() == audio.bar_samples() * 2, "compás de música sintetizado")

	settings.set_value("sfx_enabled", false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "desactivar sonidos silencia el bus SFX")
	settings.set_value("sfx_enabled", true)
	settings.set_value("sfx_volume", 0.5)
	var sfx_idx := AudioServer.get_bus_index("SFX")
	check(not AudioServer.is_bus_mute(sfx_idx) and absf(AudioServer.get_bus_volume_db(sfx_idx) - linear_to_db(0.5)) < 0.01, "volumen de sonidos aplicado")
	settings.set_value("music_volume", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "música a 0 silencia el bus Music")
	settings.set_value("music_volume", 0.5)
	settings.set_value("music_enabled", false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "desactivar música silencia el bus Music")
	settings.set_value("music_enabled", true)

	# Tamaño de botones táctiles
	UIScale.override_scale = 2.0
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._setup_mobile_controls(true)
	await process_frame
	var mc = game.mobile_controls
	var r_normal: float = mc.button_radius
	var top_normal: float = mc.controls_top()
	settings.set_value("button_scale", 0.6)
	await process_frame
	check(mc.button_radius < r_normal * 0.7, "botones más pequeños con escala 60%")
	check(mc.controls_top() > top_normal, "botones pequeños dejan más pantalla libre")
	check(game.hud.bottom_y() < mc.controls_top(), "HUD por encima de los controles (pequeños)")
	settings.set_value("button_scale", 1.6)
	await process_frame
	check(mc.button_radius >= r_normal, "botones más grandes con escala 160%")
	var gap: Vector2 = mc.center_gap()
	check(gap.y > gap.x, "cruceta y botones grandes no se solapan")
	check(game.hud.bottom_y() < mc.controls_top(), "HUD por encima de los controles (grandes)")
	settings.set_value("button_scale", 99.0)
	check(settings.button_scale == settings.BUTTON_SCALE_MAX, "escala limitada al máximo")

	# Menú: Opciones accesible y con controles enlazados
	var menu = game.game_menu if "game_menu" in game else null
	if menu == null:
		menu = game.find_child("GameMenu", true, false)
	check(menu != null, "menú del juego")
	if menu:
		menu.open_menu()
		menu._on_options_pressed()
		check(menu.options_container.visible and not menu.menu_container.visible, "pantalla de Opciones visible")
		var slider: HSlider = menu.option_controls.get("button_scale")
		check(slider != null, "slider de tamaño de botones")
		slider.value = 1.2
		check(absf(settings.button_scale - 1.2) < 0.001, "slider cambia el tamaño de botones")
		var music_check: CheckButton = menu.option_controls.get("music_enabled")
		music_check.button_pressed = false
		check(not settings.music_enabled, "casilla desactiva la música")
		menu.option_controls.get("sfx_volume").value = 0.25
		check(absf(settings.sfx_volume - 0.25) < 0.001, "slider cambia el volumen de sonidos")
		menu._show_main_options()
		check(not menu.options_container.visible and menu.menu_container.visible, "Volver regresa al menú")
		# Opciones del menú web
		for id in ["continue", "options", "minimap", "stats", "spells", "music", "sfx", "controls"]:
			check(menu.menu_buttons.has(id), "opción de menú '%s'" % id)
		menu._on_stats_pressed()
		check(menu.stats_container.visible and menu.stats_label.text.contains("Nivel:"), "pantalla de Estadísticas")
		menu._show_main_options()
		var music_before: bool = settings.music_enabled
		menu.menu_buttons.music.pressed.emit()
		check(settings.music_enabled != music_before and not menu.is_menu_open, "Música on/off cambia el ajuste y cierra el menú")
		check(menu.option_controls.music_enabled.button_pressed == settings.music_enabled, "casilla de Música sincronizada")
		var sfx_before: bool = settings.sfx_enabled
		menu.open_menu()
		menu.menu_buttons.sfx.pressed.emit()
		check(settings.sfx_enabled != sfx_before, "Efectos on/off cambia el ajuste")
		settings.set_value("sfx_enabled", true)
		var mm_before: bool = game.minimap.visible
		menu.open_menu()
		menu.menu_buttons.minimap.pressed.emit()
		check(game.minimap.visible != mm_before, "Minimapa desde el menú")
		game.minimap.visible = mm_before
		menu.open_menu()
		menu.menu_buttons.spells.pressed.emit()
		check(game.panels.is_open(), "Hechizos desde el menú abre el panel")
		game.panels.close()
		menu.open_menu()
		menu.menu_buttons.controls.pressed.emit()
		check(not mc.visible and menu.menu_buttons.controls.text == "Mostrar controles", "Ocultar controles")
		check(game._base_free_area().end.y > mc.controls_top(), "sin controles el juego usa toda la altura")
		menu.open_menu()
		menu.menu_buttons.controls.pressed.emit()
		check(mc.visible and menu.menu_buttons.controls.text == "Ocultar controles", "Mostrar controles")
		check(menu.manual_url() == "", "sin WEB_URL no hay Manual (escritorio)")
		menu.close_menu()
	paused = false
	quit(1 if failures > 0 else 0)
