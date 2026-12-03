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
	chat.queue_free()
	print("OK (%d fallos)" % failures if failures == 0 else "FALLO (%d fallos)" % failures)
	quit(1 if failures > 0 else 0)
