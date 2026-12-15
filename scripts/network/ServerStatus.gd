class_name ServerStatus
extends RefCounted

## Utilidades para comprobar si el servidor está online y cuántos jugadores hay.
## Usa GET <servidor>/health, que devuelve { success, onlinePlayers, ... }
## (el mismo endpoint que usa el cliente web en su pantalla de inicio).

## http://host:3000/api -> http://host:3000/health
static func health_url(api_base_url: String) -> String:
	var url := api_base_url.strip_edges()
	while url.ends_with("/"):
		url = url.substr(0, url.length() - 1)
	if url.ends_with("/api"):
		url = url.substr(0, url.length() - 4)
	return url + "/health"

## Interpreta la respuesta de /health. Devuelve { online: bool, players: int (-1 si no se sabe) }
static func parse_health(http_code: int, body: String) -> Dictionary:
	var result := {"online": false, "players": -1}
	if http_code != 200:
		return result
	var json := JSON.new()
	if json.parse(body) != OK:
		return result
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY or not data.get("success", false):
		return result
	result.online = true
	var n = data.get("onlinePlayers", null)
	if typeof(n) == TYPE_INT or typeof(n) == TYPE_FLOAT:
		result.players = max(0, int(n))
	return result

## Texto para el indicador (mismo formato que el web)
static func status_text(online: bool, players: int = -1) -> String:
	if not online:
		return "Servidor offline"
	if players < 0:
		return "Servidor online - Conectado"
	return "Servidor online - %d %s" % [players, "jugador conectado" if players == 1 else "jugadores conectados"]

## Lee la URL de la API configurada en el despliegue web (/config.json servido por nginx).
## El despliegue devuelve "/api" (proxy en el mismo dominio): se resuelve contra la página.
## Devuelve "" si no hay configuración (p. ej. en escritorio o en local).
static func read_web_api_url() -> String:
	return parse_api_url(read_web_config("API_URL"))

## Lee una clave de texto de /config.json (solo en la versión web); URLs relativas → absolutas.
static func read_web_config(key: String) -> String:
	if not OS.has_feature("web"):
		return ""
	var js := """
		(function () {
			try {
				var xhr = new XMLHttpRequest();
				xhr.open('GET', 'config.json', false);
				xhr.send(null);
				if (xhr.status !== 200) return '';
				var v = JSON.parse(xhr.responseText)[%s];
				if (typeof v !== 'string' || !v) return '';
				return v.charAt(0) === '/' ? new URL(v, window.location.href).href : v;
			} catch (e) { return ''; }
		})()
	""" % JSON.stringify(key)
	var value = JavaScriptBridge.eval(js, true)
	return str(value) if value != null else ""

## Valida la URL de configuración: solo http(s); ignora valores vacíos o sin sustituir.
static func parse_api_url(value: String) -> String:
	var url := value.strip_edges()
	if url.is_empty() or url.contains("${"):
		return ""
	if not (url.begins_with("http://") or url.begins_with("https://")):
		return ""
	return url

## http://host:3000/api -> http://host:3000/api/content/version (nombre/logo y versión del contenido)
static func content_version_url(api_base_url: String) -> String:
	return health_url(api_base_url).trim_suffix("/health") + "/api/content/version"

## Nombre del juego configurado en el servidor (GAME_NAME) o "" si no se sabe
static func parse_game_name(http_code: int, body: String) -> String:
	if http_code != 200:
		return ""
	var json := JSON.new()
	if json.parse(body) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return ""
	var branding = json.data.get("branding", null)
	if typeof(branding) != TYPE_DICTIONARY or typeof(branding.get("name", null)) != TYPE_STRING:
		return ""
	return String(branding.name).strip_edges().left(60)
