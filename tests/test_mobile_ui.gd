extends SceneTree

## Tests headless de la interfaz en modo táctil: HUD, chat, diálogos de NPC y menú
## escalados y sin pisar los controles táctiles.
## Ejecutar: godot --headless --path . --script res://tests/test_mobile_ui.gd

const UIScale = preload("res://scripts/ui/UIScale.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	UIScale.override_scale = 2.0  # como un móvil en horizontal (~0.5 px CSS por px de diseño)
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._setup_mobile_controls(true)
	await process_frame
	await process_frame
	var vp: Vector2 = root.get_visible_rect().size
	var controls_top: float = game.mobile_controls.controls_top()
	var area: Rect2 = game.free_ui_area()
	check(area.size.x >= 300 and area.size.y >= 300, "zona libre para chat/diálogos suficientemente grande")

	# HUD
	var hud = game.hud
	check(hud != null, "HUD creado")
	check(hud.ui_scale == 2.0, "HUD escalado para móvil")
	check(hud.bottom_y() < controls_top, "HUD por encima de los controles")
	game._update_ui()
	check(hud.info_text().begins_with("Nv "), "HUD muestra nivel/oro/mapa")
	hud.update_stats(50, 100, 20, 40, 3, 0, "x", Vector2i.ZERO, 30, 120)
	check(hud.xp == 30 and hud.max_xp == 120, "HUD muestra la barra de experiencia")

	# Botón HECHIZO: solo con clase mágica y algún hechizo aprendido
	var pl = game.game_state.player
	var mc = game.mobile_controls
	pl.spells = []
	pl.character_class = "mago"
	game._update_ui()
	check(mc.get_button("spell").hidden, "sin hechizos no hay botón HECHIZO")
	pl.spells = [{"spellId": "magic_missile", "slot": 1}]
	game._update_ui()
	check(not mc.get_button("spell").hidden, "mago con hechizo aprendido ve el botón HECHIZO")
	var sb: Dictionary = mc.get_button("spell")
	for other in ["attack", "interact", "chat"]:
		check(sb.pos.distance_to(mc.get_button(other).pos) >= mc.button_radius * 2.0, "HECHIZO no se solapa con %s" % other)
	check(hud.bottom_y() < mc.controls_top(), "HUD por encima de los controles con HECHIZO")
	pl.character_class = "guerrero"
	game._update_ui()
	check(mc.get_button("spell").hidden, "el guerrero no ve el botón HECHIZO")
	pl.spells = []
	pl.character_class = ""
	game._update_ui()

	# Chat: oculto al empezar, el botón CHAT lo abre y lo cierra
	var chat = game.ui_layer.get_node("ChatBox")
	check(not chat.visible, "chat oculto al empezar en móvil")
	chat.add_message("Sistema", "hola", "info")
	check(chat.unread and game.mobile_controls.chat_unread, "aviso de mensaje sin leer en el botón CHAT")
	game._on_mobile_chat_requested()
	await process_frame
	check(chat.visible, "el botón CHAT abre el chat")
	check(not game.mobile_controls.chat_unread, "al abrir se borra el aviso")
	var rect: Rect2 = chat.get_global_rect()
	check(rect.position.y >= hud.bottom_y(), "chat debajo del HUD (no lo pisa)")
	check(area.encloses(rect), "chat dentro de la zona libre (no pisa cruceta ni botones)")
	check(rect.end.y <= controls_top or (rect.position.x >= game.mobile_controls.center_gap().x and rect.end.x <= game.mobile_controls.center_gap().y), "chat no se solapa con los controles")
	check(rect.end.x <= vp.x, "chat dentro de la pantalla")
	check(chat.chat_input.get_global_rect().size.y >= UIScale.touch_height(2.0) - 1, "campo de texto con altura táctil")
	check(chat.theme.get_font_size("normal_font_size", "RichTextLabel") == 30, "texto del chat escalado")
	game._on_mobile_chat_requested()
	check(not chat.visible, "el botón CHAT vuelve a cerrar el chat")
	game._on_mobile_chat_requested()

	# Diálogo de NPC: escalado, en la zona libre y cierra el chat
	var npc = Node2D.new()
	npc.set_script(load("res://scripts/entities/NPCEntity.gd"))
	npc.display_name = "Comerciante"
	npc.dialogue = {"greeting": "Bienvenido", "comprar": "Tengo pociones", "farewell": "Adiós"}
	game.add_child(npc)
	game.npc_controller.open_dialog(npc)
	await process_frame
	await process_frame
	var dialog = game.npc_controller.get_dialog()
	check(dialog != null, "diálogo abierto")
	check(not chat.visible, "abrir un diálogo cierra el chat en móvil")
	var d: Rect2 = dialog.get_global_rect()
	check(d.position.y >= hud.bottom_y() and area.encloses(d), "diálogo en la zona libre entre HUD y controles")
	check(d.end.x <= vp.x and d.position.x >= 0, "diálogo dentro de la pantalla")
	var close: Button = dialog.find_child("Close", true, false)
	check(close.get_global_rect().size.y >= UIScale.touch_height(2.0) - 1, "botones del diálogo con altura táctil")

	# Menú: escalado y dentro de la pantalla; confirmación de salida en el propio panel
	game.game_menu.open_menu()
	await process_frame
	var mp: Rect2 = game.game_menu.menu_panel.get_global_rect()
	check(game.game_menu.menu_panel.scale.x > 1.0, "menú escalado")
	check(mp.position.x >= 0 and mp.position.y >= 0 and mp.end.x <= vp.x and mp.end.y <= vp.y, "menú dentro de la pantalla")
	game.game_menu._on_quit_pressed()
	check(game.game_menu.confirm_container.visible and not game.game_menu.menu_container.visible, "confirmación de salida dentro del menú")
	game.game_menu.close_menu()
	paused = false

	var mb: Button = game.ui_layer.get_node("MenuButton")
	check(mb.get_global_rect().end.x <= vp.x and mb.size.y >= 80, "botón MENÚ escalado y visible")

	UIScale.override_scale = 0.0
	print("OK (%d fallos)" % failures if failures == 0 else "FALLO (%d fallos)" % failures)
	quit(1 if failures > 0 else 0)
