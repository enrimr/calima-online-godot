extends SceneTree

## Tests headless del chat en modo táctil: no debe tapar la cruceta ni congelar al jugador.
## Ejecutar: godot --headless --path . --script res://tests/test_chat_mobile.gd

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ✓ " + msg)
	else:
		failures += 1
		print("  ✗ " + msg)

func _initialize() -> void:
	var chat = load("res://scenes/ChatBox.tscn").instantiate()
	root.add_child(chat)
	await process_frame
	chat.set_mobile_mode(true)
	await process_frame
	check(chat.mobile_mode, "modo táctil activado")
	check(chat.anchor_top == 0.0 and chat.anchor_bottom == 0.0, "chat anclado arriba")
	var rect: Rect2 = chat.get_global_rect()
	var vp: Vector2 = root.get_visible_rect().size
	check(rect.end.y < vp.y * 0.5, "chat en la mitad superior (no tapa la cruceta)")
	check(chat.chat_input.placeholder_text.begins_with("Toca"), "placeholder táctil")
	var Chat = load("res://scripts/ui/ChatBox.gd")
	var frac: Rect2 = Chat.screen_fraction(Rect2(100, 50, 400, 40), Vector2(1000, 500))
	check(frac.is_equal_approx(Rect2(0.1, 0.1, 0.4, 0.08)), "input HTML se coloca sobre el campo del chat")
	check(not chat.has_method("_prompt_message"), "sin window.prompt (alert) para escribir")
	await create_timer(0.6).timeout
	var before: int = chat.messages_container.get_child_count()
	chat.send_message("/help")
	await process_frame
	check(chat.messages_container.get_child_count() > before, "lo enviado desde el input se procesa en el chat")
	chat.queue_free()
	print("OK (%d fallos)" % failures if failures == 0 else "FALLO (%d fallos)" % failures)
	quit(1 if failures > 0 else 0)
