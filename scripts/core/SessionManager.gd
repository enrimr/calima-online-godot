extends Node

# SessionManager.gd
# Gestiona el almacenamiento y recuperación de sesiones de usuario

const SESSION_FILE = "user://session.save"
const SESSION_TIMEOUT_DAYS = 30 # Días de validez de la sesión

var _session_data = {}

func _ready():
	pass

# Guarda la sesión del usuario
func save_session(user_id: String, token: String, username: String) -> bool:
	var session = {
		"user_id": user_id,
		"token": token,
		"username": username,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	var file = FileAccess.open(SESSION_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(session))
		file.close()
		_session_data = session
		print("[SessionManager] Sesión guardada para usuario: ", username)
		return true
	else:
		push_error("[SessionManager] Error al guardar sesión: " + str(FileAccess.get_open_error()))
		return false

# Carga la sesión guardada
func load_session() -> Dictionary:
	if not FileAccess.file_exists(SESSION_FILE):
		print("[SessionManager] No hay sesión guardada")
		return {}
	
	var file = FileAccess.open(SESSION_FILE, FileAccess.READ)
	if not file:
		push_error("[SessionManager] Error al cargar sesión: " + str(FileAccess.get_open_error()))
		return {}
	
	var content = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var error = json.parse(content)
	
	if error != OK:
		push_error("[SessionManager] Error al parsear sesión guardada")
		clear_session()
		return {}
	
	var session = json.data
	
	# Verificar si la sesión ha expirado
	if _is_session_expired(session):
		print("[SessionManager] La sesión ha expirado")
		clear_session()
		return {}
	
	_session_data = session
	print("[SessionManager] Sesión cargada para usuario: ", session.get("username", "Unknown"))
	return session

# Verifica si hay una sesión válida guardada
func has_valid_session() -> bool:
	var session = load_session()
	return not session.is_empty()

# Obtiene los datos de la sesión actual
func get_session_data() -> Dictionary:
	return _session_data.duplicate()

# Obtiene el token de la sesión actual
func get_token() -> String:
	return _session_data.get("token", "")

# Obtiene el user_id de la sesión actual
func get_user_id() -> String:
	return _session_data.get("user_id", "")

# Obtiene el username de la sesión actual
func get_username() -> String:
	return _session_data.get("username", "")

# Elimina la sesión guardada
func clear_session() -> void:
	if FileAccess.file_exists(SESSION_FILE):
		DirAccess.remove_absolute(SESSION_FILE)
	_session_data = {}
	print("[SessionManager] Sesión eliminada")

# Verifica si la sesión ha expirado
func _is_session_expired(session: Dictionary) -> bool:
	if not session.has("timestamp"):
		return true
	
	var current_time = Time.get_unix_time_from_system()
	var session_time = session["timestamp"]
	var elapsed_days = (current_time - session_time) / 86400.0 # segundos en un día
	
	return elapsed_days > SESSION_TIMEOUT_DAYS

# Actualiza el timestamp de la sesión
func refresh_session() -> bool:
	if _session_data.is_empty():
		return false
	
	_session_data["timestamp"] = Time.get_unix_time_from_system()
	
	var file = FileAccess.open(SESSION_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_session_data))
		file.close()
		print("[SessionManager] Sesión actualizada")
		return true
	else:
		push_error("[SessionManager] Error al actualizar sesión")
		return false