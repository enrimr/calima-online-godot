extends SceneTree

## Tests headless de ServerStatus (indicador online/offline y jugadores conectados).
## Ejecutar: godot --headless --path . --script res://tests/test_server_status.gd

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _initialize() -> void:
	print("ServerStatus")
	_check(ServerStatus.health_url("http://localhost:3000/api") == "http://localhost:3000/health", "health_url quita /api")
	_check(ServerStatus.health_url("https://x.app/api/") == "https://x.app/health", "health_url con barra final")
	_check(ServerStatus.health_url("https://x.app") == "https://x.app/health", "health_url sin /api")
	var ok := ServerStatus.parse_health(200, '{"success":true,"onlinePlayers":3}')
	_check(ok.online and ok.players == 3, "online con 3 jugadores")
	var old := ServerStatus.parse_health(200, '{"success":true}')
	_check(old.online and old.players == -1, "servidor antiguo sin onlinePlayers")
	_check(not ServerStatus.parse_health(503, "").online, "503 = offline")
	_check(not ServerStatus.parse_health(200, "<html>").online, "respuesta no JSON = offline")
	_check(ServerStatus.status_text(false) == "Servidor offline", "texto offline")
	_check(ServerStatus.status_text(true, 1) == "Servidor online - 1 jugador conectado", "texto singular")
	_check(ServerStatus.status_text(true, 5) == "Servidor online - 5 jugadores conectados", "texto plural")
	_check(ServerStatus.status_text(true, -1) == "Servidor online - Conectado", "texto sin recuento")
	_check(ServerStatus.parse_api_url(" https://s.app/api ") == "https://s.app/api", "API_URL válida")
	_check(ServerStatus.parse_api_url("") == "", "API_URL vacía")
	_check(ServerStatus.parse_api_url("${API_URL}") == "", "API_URL sin sustituir")
	_check(ServerStatus.parse_api_url("javascript:alert(1)") == "", "API_URL no http")
	print("FALLOS: %d" % failures)
	quit(1 if failures > 0 else 0)
