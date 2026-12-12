extends SceneTree

## El chat escapa el BBCode de los mensajes de otros jugadores.
## Ejecutar: godot --headless --path . --script res://tests/test_chat_bbcode.gd

func _init() -> void:
	var ChatBox = load("res://scripts/ui/ChatBox.gd")
	var ok := true
	var esc: String = ChatBox.escape_bbcode("[color=red][b]Sistema:[/b][/color] [url=x]hola[/url]")
	if esc.find("[color") != -1 or esc.find("[url") != -1:
		push_error("BBCode sin escapar: " + esc); ok = false
	var lbl := RichTextLabel.new()
	lbl.bbcode_enabled = true
	lbl.text = esc
	if lbl.get_parsed_text() != "[color=red][b]Sistema:[/b][/color] [url=x]hola[/url]":
		push_error("Texto mostrado distinto: " + lbl.get_parsed_text()); ok = false
	lbl.free()
	print("✅ test_chat_bbcode OK" if ok else "❌ test_chat_bbcode FALLA")
	quit(0 if ok else 1)
