extends Node

## API Client for HTTP requests to Calima Online server
## Ported from calima-online-client/js/api/ApiClient.js

signal request_completed(result: Dictionary)

var base_url: String = "http://localhost:3000/api"
var token: String = ""
var http_request: HTTPRequest = null

func _ready() -> void:
	# Load token from config file if exists
	_load_token()
	# En la versión web desplegada, la URL del servidor viene de /config.json (API_URL)
	var configured := ServerStatus.read_web_api_url()
	if not configured.is_empty():
		base_url = configured
	print("✅ ApiClient initialized - Server: %s" % base_url)

func _load_token() -> void:
	# TODO: Load from user://token.save when implementing persistence
	pass

func _save_token() -> void:
	# TODO: Save to user://token.save when implementing persistence
	pass

## Make HTTP request to server
func request(endpoint: String, method: HTTPClient.Method, body: Dictionary = {}) -> Dictionary:
	var url = base_url + endpoint
	var headers = ["Content-Type: application/json"]
	
	# Add auth token if exists
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	
	# Create HTTPRequest node if not exists
	if not http_request:
		http_request = HTTPRequest.new()
		add_child(http_request)
	
	var method_name = _get_method_name(method)
	print("📤 API Request: %s %s" % [method_name, endpoint])
	
	# Make request
	var body_string = ""
	if not body.is_empty():
		body_string = JSON.stringify(body)
	
	var error = http_request.request(url, headers, method, body_string)
	
	if error != OK:
		print("❌ Error making request: %d" % error)
		return {"success": false, "message": "Connection error"}
	
	# Wait for response
	var response = await http_request.request_completed
	
	var result_code = response[1]
	var response_body = response[3]
	
	# Parse JSON response
	var json = JSON.new()
	var parse_error = json.parse(response_body.get_string_from_utf8())
	
	if parse_error != OK:
		print("❌ Error parsing JSON response")
		return {"success": false, "message": "Invalid server response"}
	
	var data = json.data
	
	print("📥 API Response: %d - %s" % [result_code, data.get("message", "OK")])
	
	return data

# ==================== AUTHENTICATION ====================

func register(username: String, email: String, password: String) -> Dictionary:
	var response = await request("/auth/register", HTTPClient.METHOD_POST, {
		"username": username,
		"email": email,
		"password": password
	})
	
	if response.get("success", false) and response.has("data") and response.data.has("token"):
		set_token(response.data.token)
	
	return response

func login(username: String, password: String) -> Dictionary:
	var response = await request("/auth/login", HTTPClient.METHOD_POST, {
		"username": username,
		"password": password
	})
	
	if response.get("success", false) and response.has("data") and response.data.has("token"):
		set_token(response.data.token)
	
	return response

func get_profile() -> Dictionary:
	return await request("/auth/me", HTTPClient.METHOD_GET)

func verify_token() -> Dictionary:
	return await request("/auth/verify-token", HTTPClient.METHOD_GET)

func validate_token(token: String) -> Dictionary:
	var headers = [
		"Content-Type: application/json",
		"Authorization: Bearer " + token
	]
	
	return await request("/auth/validate-token", HTTPClient.METHOD_GET)

func logout() -> void:
	clear_token()

# ==================== CHARACTERS ====================

func get_characters() -> Dictionary:
	return await request("/characters", HTTPClient.METHOD_GET)

func get_character(character_id: String) -> Dictionary:
	return await request("/characters/" + character_id, HTTPClient.METHOD_GET)

func create_character(name: String, character_class: String, appearance: Dictionary) -> Dictionary:
	return await request("/characters", HTTPClient.METHOD_POST, {
		"name": name,
		"class": character_class,
		"appearance": appearance
	})

func update_character(character_id: String, updates: Dictionary) -> Dictionary:
	return await request("/characters/" + character_id, HTTPClient.METHOD_PUT, updates)

func delete_character(character_id: String) -> Dictionary:
	return await request("/characters/" + character_id, HTTPClient.METHOD_DELETE)

func select_character(character_id: String) -> Dictionary:
	return await request("/characters/" + character_id + "/select", HTTPClient.METHOD_POST)

func disconnect_character(character_id: String, game_state: Dictionary = {}) -> Dictionary:
	return await request("/characters/" + character_id + "/disconnect", HTTPClient.METHOD_POST, game_state)

func check_name_availability(name: String) -> Dictionary:
	return await request("/characters/check-name/" + name, HTTPClient.METHOD_GET)

# ==================== TOKEN MANAGEMENT ====================

func set_token(new_token: String) -> void:
	token = new_token
	_save_token()
	print("🔑 Token saved")

func get_token() -> String:
	return token

func clear_token() -> void:
	token = ""
	_save_token()
	print("🔑 Token cleared")

func is_authenticated() -> bool:
	return not token.is_empty()

# ==================== CONFIGURATION ====================

func set_base_url(url: String) -> void:
	base_url = url
	print("🌐 Server URL updated: %s" % url)

func get_base_url() -> String:
	return base_url

# Helper para obtener nombre del método HTTP
func _get_method_name(method: HTTPClient.Method) -> String:
	match method:
		HTTPClient.METHOD_GET: return "GET"
		HTTPClient.METHOD_POST: return "POST"
		HTTPClient.METHOD_PUT: return "PUT"
		HTTPClient.METHOD_DELETE: return "DELETE"
		HTTPClient.METHOD_HEAD: return "HEAD"
		HTTPClient.METHOD_OPTIONS: return "OPTIONS"
		HTTPClient.METHOD_PATCH: return "PATCH"
		_: return "UNKNOWN"
