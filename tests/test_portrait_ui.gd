extends SceneTree

## Tests headless: móvil en vertical (viewport estrecho y alto). La barra superior
## (HUD + botones de inventario/hechizos/menú) no se solapa, solo hay un chat (oculto en táctil)
## y la pantalla de login se agranda.
## Ejecutar: godot --headless --path . --script res://tests/test_portrait_ui.gd

const UIScale = preload("res://scripts/ui/UIScale.gd")
const LoginScreen = preload("res://scripts/ui/LoginScreen.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	root.size = Vector2i(1280, 2780)
	UIScale.override_scale = 3.0
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._setup_mobile_controls(true)
	await process_frame
	await process_frame
	var vp: Vector2 = root.get_visible_rect().size
	var hud_rect := Rect2(game.hud.position, game.hud.size)
	check(hud_rect.end.x <= vp.x, "HUD dentro de la pantalla")
	var rects := []
	for n in ["InventoryButton", "SpellsButton", "MenuButton"]:
		var b = game.ui_layer.get_node(n)
		var r := Rect2(b.position, b.size)
		check(not r.intersects(hud_rect), n + " no pisa el HUD")
		check(r.end.x <= vp.x + 0.5, n + " dentro de la pantalla")
		for o in rects:
			check(not r.intersects(o), n + " no pisa otro botón")
		rects.append(r)
	var mm = game.minimap
	var mr := Rect2(mm.position, mm.size)
	for r in rects:
		check(not mr.intersects(r), "minimapa no pisa los botones")
	check(game.free_ui_area().position.y >= rects[0].end.y, "zona libre por debajo de la barra superior")
	# Un solo chat, y oculto en modo táctil
	var chats := 0
	for c in game.ui_layer.get_children():
		if c.has_method("set_mobile_mode"):
			chats += 1
	for c in game.get_node("CanvasLayer").get_children():
		if c.has_method("set_mobile_mode"):
			chats += 1
	check(chats == 1, "solo hay un chat en pantalla")
	check(not game.ui_layer.get_node("ChatBox").visible, "chat oculto en móvil hasta pulsar CHAT")
	# Fase 4: ventanas contenidas en vertical y minimapa apartado mientras hay una abierta
	var pl = game.game_state.player
	for i in 12:
		ItemSystem.add_item(pl, ["POTION_RED", "POTION_BLUE", "SWORD"][i % 3], 1)
	for t in ["inventory", "equipment", "spells"]:
		game._toggle_panel(t)
		await process_frame
		await process_frame
		await process_frame
		var p: Control = game.panels._panel
		check(p.size.y <= vp.y * game.panels.MAX_HEIGHT_FRACTION + 1.0, "ventana %s contenida en vertical (%d px)" % [t, int(p.size.y)])
		check(p.get_global_rect().end.x <= vp.x + 0.5, "ventana %s dentro de la pantalla" % t)
		game._update_ui()
		check(game.minimap.covered, "minimapa apartado con la ventana %s abierta" % t)
	game.panels.close()
	game._update_ui()
	check(not game.minimap.covered, "minimapa visible al cerrar la ventana")
	check(game.minimap.side() <= 130.0 * 3.0 + 0.5, "minimapa de tamaño contenido")
	game.queue_free()
	await process_frame

	# Login: escala limitada para que quepa y agrandada en vertical
	check(LoginScreen.compute_login_scale(Vector2(1280, 2780), 3.0) > 1.7, "login agrandado en vertical")
	check(LoginScreen.compute_login_scale(Vector2(1280, 832), 1.0) == 1.0, "login igual en escritorio")
	var login = load("res://scenes/LoginScreen.tscn").instantiate()
	root.add_child(login)
	await process_frame
	await process_frame
	var f: float = login.login_scale
	check(f > 1.7, "pantalla de login escalada (%.2f)" % f)
	var panel = login.get_node("MainContainer/VBox/PanelContainer")
	check(panel.get_global_rect().end.x <= vp.x, "panel de login cabe en el ancho")
	check(login.theme.get_font_size("font_size", "Button") >= 16 * f - 1, "botones con fuente escalada")
	UIScale.override_scale = 0.0
	quit(1 if failures > 0 else 0)
