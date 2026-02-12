# Requisitos del Sistema de Chat - Godot

## Análisis del Sistema de Chat HTML/JS

### Funcionalidades Principales

#### 1. Tipos de Mensajes
- **Chat Global**: Mensajes que todos los jugadores pueden ver
- **Chat Privado**: Mensajes privados entre dos jugadores (susurros)
- **Chat de Consola**: Mensajes del sistema/servidor
- **Chat de Combate**: Mensajes de combate
- **Chat de Información**: Mensajes informativos

#### 2. Comandos de Chat
Los comandos comienzan con '/' y incluyen:
- `/w <usuario> <mensaje>` o `/whisper <usuario> <mensaje>`: Enviar mensaje privado
- `/r <mensaje>` o `/reply <mensaje>`: Responder al último susurro recibido
- `/help` o `/ayuda`: Mostrar ayuda de comandos
- `/clear`: Limpiar el chat

#### 3. Características de UI
- **Input de chat**: Campo de texto para escribir mensajes
- **Historial de mensajes**: Lista scrollable de mensajes recientes
- **Indicadores visuales**: 
  - Color por tipo de mensaje
  - Timestamps
  - Nombre del remitente destacado
- **Autocompletado**: Sugerencias de nombres de usuarios
- **Límite de mensajes**: Mantener solo los últimos N mensajes para rendimiento
- **Filtro de spam**: Prevenir envío excesivo de mensajes

#### 4. Eventos de Socket
El chat se comunica con el servidor mediante estos eventos:

**Eventos que Envía el Cliente:**
- `chat:message` - Enviar mensaje global
  ```json
  {
    "message": "texto del mensaje"
  }
  ```

- `chat:whisper` - Enviar mensaje privado
  ```json
  {
    "to": "nombre_usuario",
    "message": "texto del mensaje"
  }
  ```

**Eventos que Recibe el Cliente:**
- `chat:message` - Recibir mensaje global
  ```json
  {
    "from": "nombre_usuario",
    "message": "texto",
    "timestamp": 1234567890
  }
  ```

- `chat:whisper` - Recibir mensaje privado
  ```json
  {
    "from": "nombre_usuario",
    "message": "texto",
    "timestamp": 1234567890
  }
  ```

- `chat:info` - Mensaje de información del sistema
  ```json
  {
    "message": "texto informativo",
    "type": "info|warning|error"
  }
  ```

- `chat:combat` - Mensaje de combate
  ```json
  {
    "message": "descripción del combate"
  }
  ```

- `console:message` - Mensaje de consola/sistema
  ```json
  {
    "message": "mensaje del sistema",
    "color": "color_hex"
  }
  ```

#### 5. Configuración
- **MAX_MESSAGES**: 100 mensajes máximos en historial
- **SPAM_COOLDOWN**: 500ms entre mensajes
- **Color por tipo de mensaje**:
  - Global: #FFFFFF (blanco)
  - Whisper enviado: #FF69B4 (rosa)
  - Whisper recibido: #FFD700 (dorado)
  - Info: #00BFFF (azul claro)
  - Combat: #FF4444 (rojo)
  - Console: #AAAAAA (gris)
  - Error: #FF0000 (rojo)

### Implementación en Godot

#### Estructura Requerida
```
ChatBox.gd (mejorado)
├── Variables de configuración
├── Manejo de comandos
├── Gestión de mensajes
├── Interfaz de usuario
└── Integración con socket
```

#### Nodos de UI Requeridos
- **ChatContainer**: Panel principal
  - **MessagesList**: ScrollContainer con VBoxContainer para mensajes
  - **InputContainer**: HBoxContainer
    - **ChatInput**: LineEdit para escribir
    - **SendButton**: Button (opcional)
  - **TabsContainer**: Para diferentes canales (opcional)

#### Funciones Clave a Implementar
1. `send_message(text: String)` - Enviar mensaje
2. `add_message(from: String, message: String, type: String)` - Agregar mensaje al historial
3. `parse_command(text: String)` - Procesar comandos
4. `show_help()` - Mostrar ayuda de comandos
5. `clear_chat()` - Limpiar historial
6. `handle_whisper(to: String, message: String)` - Manejar susurros
7. `reply_last_whisper(message: String)` - Responder último susurro
8. `check_spam()` - Verificar cooldown de spam
9. `format_message(from: String, message: String, type: String)` - Formatear mensaje para mostrar
10. `scroll_to_bottom()` - Auto-scroll al último mensaje

#### Integración con SocketClient
Conectar eventos de socket en SocketClient.gd:
- Recibir: `chat:message`, `chat:whisper`, `chat:info`, `chat:combat`, `console:message`
- Enviar: `chat:message`, `chat:whisper`

### Mejoras Adicionales para Godot
1. **Notificaciones**: Mostrar notificación cuando llega un susurro
2. **Sonido**: Reproducir sonido al recibir mensaje
3. **Tabulación de canales**: Separar global, susurros, combate, sistema
4. **Historial de comandos**: Usar flechas arriba/abajo para comandos anteriores
5. **Menciones**: Detectar @usuario y resaltar
6. **Emojis**: Soporte básico de emojis :) :( etc.
7. **Copiar texto**: Click derecho para copiar mensaje
8. **Configuración**: Permitir personalizar colores y tamaño de fuente