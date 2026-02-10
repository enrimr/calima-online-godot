# Instrucciones para completar la Sesión Persistente

## Estado Actual

Se ha implementado el sistema de sesión persistente con los siguientes componentes:

### ✅ Completado:

1. **SessionManager** (`scripts/core/SessionManager.gd`)
   - Guarda y carga sesiones del archivo `user://session.save`
   - Validez de sesión: 30 días
   - Métodos para guardar, cargar, limpiar y refrescar sesiones

2. **ApiClient** actualizado
   - Nuevo método `validate_token(token)` para verificar tokens con el servidor
   - Se conecta con el endpoint `/api/auth/validate-token`

3. **Servidor** actualizado
   - Endpoint `/api/auth/validate-token` disponible (usa el mismo que `/api/auth/verify-token`)
   - Valida el token JWT y retorna información del usuario

4. **Autoload registrado**
   - SessionManager está registrado en `project.godot` como autoload global

## ⚠️ Pendiente: Modificar LoginScreen.gd

Necesitas añadir la funcionalidad de auto-login en `scripts/ui/LoginScreen.gd`. Aquí están las modificaciones necesarias:

### Paso 1: Añadir al inicio del archivo _ready()

```gdscript
func _ready() -> void:
	# Configurar para ocupar toda la pantalla
	anchor_right = 1.0
	anchor_bottom = 1.0
	
	# Aplicar tema personalizado
	theme = GameTheme.create_main_theme()
	
	# Crear UI
	_create_ui()
	
	# NUEVO: Intentar auto-login antes de mostrar la pantalla
	await _try_auto_login()
	
	# Mostrar pantalla de inicio solo si no hubo auto-login exitoso
	if user_data.is_empty():
		show_screen(Screen.HOME)
	
	print("✅ LoginScreen inicializado")
```

### Paso 2: Añadir nueva función _try_auto_login()

```gdscript
func _try_auto_login() -> void:
	var session_manager = get_node_or_null("/root/SessionManager")
	if not session_manager:
		print("⚠️ SessionManager no encontrado")
		return
	
	# Verificar si hay una sesión guardada
	if not session_manager.has_valid_session():
		print("ℹ️ No hay sesión guardada")
		return
	
	var session = session_manager.get_session_data()
	var saved_token = session.get("token", "")
	
	if saved_token.is_empty():
		print("⚠️ Token vacío en sesión guardada")
		return
	
	print("🔄 Restaurando sesión guardada...")
	
	# Validar el token con el servidor
	var api_client = get_node("/root/ApiClient")
	var response = await api_client.validate_token(saved_token)
	
	if response.get("success", false) and response.get("valid", false):
		# Token válido, restaurar sesión
		user_data = {
			"username": session.get("username", ""),
			"id": session.get("user_id", ""),
			"role": "user"
		}
		
		# Refrescar el timestamp de la sesión
		session_manager.refresh_session()
		
		print("✅ Sesión restaurada automáticamente para: %s" % user_data.username)
		
		# Cargar personajes y mostrar pantalla de selección
		await _load_characters_from_server()
		show_screen(Screen.CHARACTERS)
	else:
		# Token inválido o expirado, limpiar sesión
		print("⚠️ Sesión expirada o inválida")
		session_manager.clear_session()
```

### Paso 3: Modificar _on_login_pressed() para guardar sesión

Encuentra la función `_on_login_pressed()` y modifica la parte donde se maneja el login exitoso:

```gdscript
if response.get("success", false):
	# Login exitoso
	user_data = {
		"username": response.data.get("username", username),
		"id": response.data.get("userId", ""),
		"role": response.data.get("role", "user")
	}
	
	# NUEVO: Guardar sesión para auto-login futuro
	var session_manager = get_node_or_null("/root/SessionManager")
	if session_manager:
		var token = response.data.get("token", "")
		if not token.is_empty():
			session_manager.save_session(user_data.id, token, user_data.username)
			print("💾 Sesión guardada")
	
	print("✅ Logged in as: %s" % user_data.username)
	
	# Cargar personajes del servidor
	await _load_characters_from_server()
	
	show_screen(Screen.CHARACTERS)
```

### Paso 4: Modificar _on_logout_pressed() para limpiar sesión

```gdscript
func _on_logout_pressed() -> void:
	# NUEVO: Limpiar sesión guardada
	var session_manager = get_node_or_null("/root/SessionManager")
	if session_manager:
		session_manager.clear_session()
		print("🗑️ Sesión eliminada")
	
	user_data.clear()
	characters.clear()
	show_screen(Screen.HOME)
```

## Cómo Probar

1. **Primera vez:**
   - Inicia el juego
   - Haz login con usuario y contraseña
   - Verifica que sale un mensaje "💾 Sesión guardada" en la consola
   - Cierra el juego

2. **Auto-login:**
   - Vuelve a abrir el juego
   - Deberías ver "🔄 Restaurando sesión guardada..." en la consola
   - El juego debe ir directamente a la pantalla de selección de personajes
   - Verifica que aparece "✅ Sesión restaurada automáticamente para: [tu_usuario]"

3. **Logout:**
   - Haz click en "Log Out"
   - Verifica que aparece "🗑️ Sesión eliminada"
   - Cierra y vuelve a abrir el juego
   - Ahora debe mostrarse la pantalla de login normal

4. **Sesión expirada:**
   - Para probar esto, puedes:
     - Modificar temporalmente `SESSION_TIMEOUT_DAYS` en SessionManager a un valor muy bajo (ej: 0.0001)
     - O eliminar manualmente el archivo de sesión desde tu sistema operativo

## Ubicación del Archivo de Sesión

El archivo de sesión se guarda en:
- **macOS**: `~/Library/Application Support/Godot/app_userdata/calima-online-steam/session.save`
- **Windows**: `%APPDATA%/Godot/app_userdata/calima-online-steam/session.save`
- **Linux**: `~/.local/share/godot/app_userdata/calima-online-steam/session.save`

## Mejoras Futuras

1. **Checkbox "Recordar sesión"**: Permitir al usuario elegir si quiere guardar la sesión
2. **Múltiples cuentas**: Soporte para cambiar entre varias cuentas guardadas
3. **Encriptación**: Encriptar el archivo de sesión para mayor seguridad
4. **Refresh tokens**: Implementar tokens de refresco para sesiones más largas sin comprometer seguridad

## Menú del Juego

Se ha añadido un menú durante el juego con las siguientes características:

- **Abrir menú**: Presiona `ESC` o haz clic en el botón "☰ MENÚ" en la esquina superior derecha
- **Opciones disponibles**:
  - Continuar: Cierra el menú y vuelve al juego
  - Salir de la Partida: Muestra confirmación y vuelve a la selección de personajes

**Nota**: Al salir de la partida, la sesión se mantiene guardada y vuelves directamente a la pantalla de selección de personajes. Esto te permite cambiar de personaje sin tener que hacer login nuevamente.

### Comportamiento al Salir:

1. Se limpia el jugador actual del mundo
2. Se limpian las entidades (enemigos, NPCs)
3. La sesión del usuario se mantiene guardada
4. Vuelves a la pantalla de selección de personajes
5. Puedes elegir otro personaje o hacer logout completo desde ahí

## Troubleshooting

- **La sesión no se guarda**: Verifica que SessionManager esté registrado como autoload en project.godot
- **Auto-login no funciona**: Revisa los logs de la consola para ver mensajes de error
- **Token siempre inválido**: Asegúrate de que el servidor esté corriendo y el endpoint esté funcionando
- **El menú no aparece**: Verifica que GameMenu.gd esté correctamente cargado en Game.gd
- **El botón de menú no se ve**: Ajusta la posición en la función _add_menu_button() según tu resolución

## Documentación Adicional

Para más detalles sobre el sistema, consulta:
- `calima-online-steam/scripts/core/SessionManager.gd` - Código fuente con comentarios
- `calima-online-steam/SISTEMA_SESION_PERSISTENTE.md` - Documentación completa del sistema (si existe)