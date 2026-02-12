# Integración del Sistema de Chat en Godot

## Descripción

Se ha implementado el sistema de chat completo del cliente HTML/JS en la versión de Godot (Steam). El sistema incluye todas las funcionalidades del chat original:

- Mensajes globales
- Mensajes privados (whispers/susurros)
- Comandos de chat
- Historial de mensajes
- Colores por tipo de mensaje
- Timestamps
- Protección anti-spam

## Archivos Creados/Modificados

### 1. Scripts

#### `scripts/ui/ChatBox.gd`
Script principal del sistema de chat con todas las funcionalidades:
- Envío y recepción de mensajes
- Comandos de chat (/w, /r, /help, /clear, etc.)
- Gestión de UI
- Integración con SocketClient
- Historial de comandos
- Formateo de mensajes con colores y emojis

#### `scripts/network/SocketClient.gd`
Actualizado para soportar eventos de chat:
- Nuevas señales para eventos de chat
- Métodos `emit_event()` y `connect_event()` para compatibilidad
- Método `send_chat_message()` actualizado
- Método `send_whisper()` para mensajes privados
- Método `is_connected_to_server()` para verificar conexión

### 2. Escenas

#### `scenes/ChatBox.tscn`
Escena de UI del chat con la siguiente estructura:
```
ChatBox (Control)
└── ChatContainer (PanelContainer)
    └── VBoxContainer
        ├── ScrollContainer
        │   └── MessagesList (VBoxContainer)
        └── InputContainer (HBoxContainer)
            ├── ChatInput (LineEdit)
            └── SendButton (Button)
```

### 3. Documentación

#### `REQUISITOS_CHAT.md`
Documento completo con:
- Análisis del sistema de chat HTML/JS
- Requisitos funcionales
- Eventos de socket
- Configuración
- Guía de implementación

## Integración con el Juego

### Paso 1: Agregar ChatBox a la Escena Principal

En tu escena principal (por ejemplo `Main.tscn`), agrega el ChatBox:

1. Abre la escena principal en el editor de Godot
2. Instancia la escena `ChatBox.tscn` como hijo del nodo raíz o del Canvas Layer de UI
3. El ChatBox se posicionará automáticamente en la esquina inferior izquierda

### Paso 2: Conectar con SocketClient

⚠️ **IMPORTANTE**: SocketClient DEBE estar configurado como autoload antes de usar el chat.

El ChatBox se conecta automáticamente con SocketClient en su método `_ready()`. Para configurar SocketClient como autoload:

1. Ve a `Project > Project Settings > Autoload`
2. Agrega un nuevo autoload:
   - **Nombre**: `SocketClient`
   - **Ruta**: `res://scripts/network/SocketClient.gd`
   - **Enable**: ✓ (marcar checkbox)
3. Haz click en "Add" o "Agregar"
4. Cierra las configuraciones del proyecto

**Verificación**: En la consola de Godot al iniciar, deberías ver:
```
✅ SocketClient inicializado
```

Si ves advertencias sobre SocketClient no encontrado, verifica que esté correctamente configurado como autoload.

### Paso 3: Inicializar Conexión

En tu script principal de juego, inicializa la conexión al servidor:

```gdscript
func _ready():
    # Conectar al servidor
    SocketClient.connect_to_server("ws://localhost:3001")
    
    # Esperar conexión
    await SocketClient.connected
    
    # Unirse al juego
    SocketClient.join_game(character_id)
```

## Configuración del Servidor

El servidor debe manejar los siguientes eventos de chat:

### Eventos que el Cliente Envía

1. **`chat:message`** - Mensaje global
```json
{
  "event": "chat:message",
  "data": {
    "message": "Hola a todos",
    "type": "global"
  }
}
```

2. **`chat:whisper`** - Mensaje privado
```json
{
  "event": "chat:whisper",
  "data": {
    "to": "nombre_usuario",
    "message": "Hola en privado"
  }
}
```

3. **`players:list`** - Solicitar lista de jugadores
```json
{
  "event": "players:list",
  "data": {}
}
```

### Eventos que el Servidor Envía

1. **`chat:message`** - Mensaje global recibido
```json
{
  "event": "chat:message",
  "data": {
    "from": "nombre_usuario",
    "message": "Hola a todos",
    "timestamp": 1234567890
  }
}
```

2. **`chat:whisper`** - Mensaje privado recibido
```json
{
  "event": "chat:whisper",
  "data": {
    "from": "nombre_usuario",
    "message": "Hola en privado",
    "timestamp": 1234567890
  }
}
```

3. **`chat:info`** - Mensaje de información
```json
{
  "event": "chat:info",
  "data": {
    "message": "Información del sistema",
    "type": "info|warning|error|success"
  }
}
```

4. **`chat:combat`** - Mensaje de combate
```json
{
  "event": "chat:combat",
  "data": {
    "message": "Has causado 50 de daño"
  }
}
```

5. **`console:message`** - Mensaje de consola
```json
{
  "event": "console:message",
  "data": {
    "message": "Mensaje del sistema",
    "color": "#AAAAAA"
  }
}
```

## Uso del Chat

### Controles

- **Enter**: Abrir/cerrar chat
- **Escape**: Cerrar chat sin enviar mensaje
- **↑/↓**: Navegar por historial de comandos

### Comandos Disponibles

- `/w <usuario> <mensaje>` - Enviar mensaje privado
- `/whisper <usuario> <mensaje>` - Alias de /w
- `/r <mensaje>` - Responder al último susurro
- `/reply <mensaje>` - Alias de /r
- `/help` - Mostrar ayuda de comandos
- `/ayuda` - Alias de /help
- `/clear` - Limpiar historial de chat
- `/online` - Ver jugadores conectados
- `/ping` - Verificar conexión

### Colores de Mensajes

- **Blanco** - Mensajes globales
- **Rosa** - Susurros enviados
- **Dorado** - Susurros recibidos
- **Azul claro** - Información
- **Rojo** - Combate/Errores
- **Gris** - Consola
- **Naranja** - Advertencias
- **Verde** - Éxito

## Ejemplo de Implementación en el Servidor

Si estás usando el servidor de Calima Online, los eventos de chat ya deberían estar implementados. Si necesitas implementarlos, aquí hay un ejemplo básico:

```javascript
// En server.js o archivo de socket handlers

socket.on('chat:message', (data) => {
  const { message, type } = data;
  const player = connectedPlayers.get(socket.id);
  
  if (!player) return;
  
  // Broadcast según el tipo
  if (type === 'global') {
    io.emit('chat:message', {
      from: player.username,
      message: message,
      timestamp: Date.now()
    });
  }
});

socket.on('chat:whisper', (data) => {
  const { to, message } = data;
  const player = connectedPlayers.get(socket.id);
  
  if (!player) return;
  
  // Encontrar destinatario
  const targetPlayer = Array.from(connectedPlayers.values())
    .find(p => p.username === to);
  
  if (!targetPlayer) {
    socket.emit('chat:info', {
      message: `Jugador ${to} no encontrado`,
      type: 'error'
    });
    return;
  }
  
  // Enviar al destinatario
  io.to(targetPlayer.socketId).emit('chat:whisper', {
    from: player.username,
    message: message,
    timestamp: Date.now()
  });
  
  // Confirmación al emisor
  socket.emit('chat:whisper', {
    from: to,
    message: message,
    timestamp: Date.now()
  });
});
```

## Pruebas

### Test Local

1. Inicia el servidor:
```bash
cd calima-online-server
npm start
```

2. Abre Godot y ejecuta el proyecto
3. Conecta al servidor
4. Prueba los siguientes casos:

#### Test 1: Mensaje Global
1. Presiona Enter para abrir el chat
2. Escribe "Hola a todos"
3. Presiona Enter
4. Verifica que el mensaje aparece en el chat con color blanco

#### Test 2: Comando de Ayuda
1. Presiona Enter
2. Escribe `/help`
3. Presiona Enter
4. Verifica que aparece la lista de comandos

#### Test 3: Limpiar Chat
1. Presiona Enter
2. Escribe `/clear`
3. Presiona Enter
4. Verifica que el historial se limpia

#### Test 4: Mensaje Privado (requiere 2 clientes)
1. En cliente A, presiona Enter
2. Escribe `/w usuarioB Hola en privado`
3. Verifica que en cliente B aparece el mensaje en dorado
4. En cliente B, escribe `/r Hola de vuelta`
5. Verifica que en cliente A aparece la respuesta

### Test con Múltiples Clientes

Para probar con múltiples clientes:

1. Ejecuta el juego en Godot (cliente 1)
2. Exporta el juego y ejecuta la versión exportada (cliente 2)
3. Ambos clientes deben conectarse al mismo servidor
4. Prueba el chat entre ambos clientes

## Troubleshooting

### El chat no aparece
- Verifica que la escena ChatBox.tscn esté instanciada en la escena principal
- Verifica que el nodo esté visible (check en el inspector)
- Verifica que no haya errores en la consola de Godot

### No se reciben mensajes
- Verifica que SocketClient esté conectado: `SocketClient.is_connected_to_server()`
- Verifica que el servidor esté ejecutándose
- Verifica los logs del servidor para ver si los eventos llegan
- Verifica que los callbacks estén registrados correctamente

### Los colores no se muestran
- Verifica que `bbcode_enabled` esté en `true` para RichTextLabel
- Verifica que los colores en `COLORS` sean válidos
- Verifica que el método `_create_message_label()` esté funcionando

### El input no responde
- Verifica que el LineEdit tenga foco cuando presiones Enter
- Verifica que no haya otros nodos capturando el input
- Verifica que `_input()` no esté siendo bloqueado

## Mejoras Futuras

1. **Canales de chat**: Implementar tabs para separar global, susurros, combate, etc.
2. **Notificaciones**: Agregar sonidos y notificaciones visuales
3. **Autocompletado**: Sugerencias de nombres de usuarios
4. **Menciones**: Detectar @usuario y resaltar
5. **Enlaces**: Detectar y hacer clickeables URLs
6. **Filtro de profanidad**: Implementar lista de palabras prohibidas
7. **Configuración**: Permitir personalizar colores y tamaño
8. **Historial persistente**: Guardar historial de chat en archivo

## Conclusión

El sistema de chat está completamente implementado y listo para usar. Solo necesitas:
1. Agregar la escena ChatBox a tu juego
2. Configurar SocketClient como autoload
3. Conectar al servidor
4. ¡Empezar a chatear!

Para cualquier duda o problema, consulta los archivos de documentación o revisa el código fuente del cliente HTML/JS como referencia.