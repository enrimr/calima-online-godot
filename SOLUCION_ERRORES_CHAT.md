# Solución a Errores del Chat

## Problema Actual

Los errores indican que Godot no puede encontrar el SocketClient como autoload y el script tiene errores de parse.

## Solución Paso a Paso

### 1. Configurar SocketClient como Autoload (CRÍTICO)

**Esto es OBLIGATORIO antes de continuar:**

1. Abre Godot
2. Ve a `Project > Project Settings`
3. Click en la pestaña "Autoload"
4. Verifica si `SocketClient` ya está en la lista:
   - Si NO está: 
     - Click en el ícono de carpeta junto a "Path"
     - Navega a `res://scripts/network/SocketClient.gd`
     - En "Node Name" escribe: `SocketClient`
     - Click en "Add"
   - Si SÍ está pero tiene un nombre diferente, elimínalo y agrégalo con el nombre exacto `SocketClient`
5. Cierra Project Settings
6. **REINICIA Godot** completamente (cierra y vuelve a abrir)

### 2. Limpiar Caché de Godot

Después de reiniciar Godot:

1. En el menú superior, ve a `Project > Reload Current Project`
2. Espera a que el proyecto se recargue completamente

### 3. Verificar el Script ChatBox.gd

Abre `scripts/ui/ChatBox.gd` y verifica que en la línea 47 diga:

```gdscript
func _ready():
    # Obtener referencia al SocketClient (autoload)
    socket_client = get_node_or_null("/root/SocketClient")
    if not socket_client:
        print("[ChatBox] ADVERTENCIA: SocketClient no encontrado como autoload")
```

Y que en la línea 60 diga:

```gdscript
func _connect_socket_events():
    """Conectar eventos del socket client"""
    if socket_client:  # <-- Debe decir socket_client (variable), NO SocketClient (clase)
        # Eventos de chat
        socket_client.connect_event("chat:message", _on_chat_message_received)
```

### 4. Volver a Importar la Escena

1. En el FileSystem de Godot, navega a `scenes/`
2. Click derecho en `ChatBox.tscn` → "Reimport"
3. Espera a que termine

### 5. Crear Nueva Escena de Test

Vamos a crear una escena de prueba simple:

1. En Godot, crea una nueva escena (`Scene > New Scene`)
2. Selecciona "2D Scene" o "User Interface"
3. Con el nodo raíz seleccionado, click derecho → "Instantiate Child Scene"
4. Selecciona `scenes/ChatBox.tscn` (o `ChatBox_Simple.tscn`)
5. Guarda la escena como `scenes/TestChat.tscn`
6. Ejecuta esta escena (F6)

### 6. Verificación

Si todo está correcto, deberías ver en la consola:

```
✅ SocketClient inicializado
[ChatBox] Sistema de chat inicializado
[ChatBox] Eventos de socket conectados
```

Si ves:
```
[ChatBox] ADVERTENCIA: SocketClient no encontrado como autoload
```

Significa que el autoload NO está configurado correctamente. Vuelve al paso 1.

## Solución Alternativa: ChatBox Sin Sockets

Si quieres probar el chat sin la conexión al servidor:

1. Abre `scripts/ui/ChatBox.gd`
2. Busca la función `_connect_socket_events()` (línea 57)
3. Comenta todo el contenido:

```gdscript
func _connect_socket_events():
    """Conectar eventos del socket client"""
    # Temporalmente deshabilitado para testing
    pass
    # if socket_client:
    #     socket_client.connect_event("chat:message", _on_chat_message_received)
    #     ...
```

4. Busca las funciones `_send_global_message` y `_send_whisper` y comenta la parte del socket:

```gdscript
func _send_global_message(message: String):
    """Enviar mensaje global"""
    # Temporalmente mostrar solo localmente
    add_message("Tú", message, "global")
    # if socket_client and socket_client.is_connected_to_server():
    #     socket_client.emit_event("chat:message", {"message": message})
```

Esto permitirá que el chat funcione localmente sin conexión al servidor.

## Debug: Verificar Estructura de Archivos

Ejecuta este comando en la terminal para verificar que los archivos existen:

```bash
cd calima-online-steam
ls -la scripts/ui/ChatBox.gd
ls -la scripts/network/SocketClient.gd
ls -la scenes/ChatBox.tscn
```

Todos deberían existir.

## Si Nada Funciona

Como último recurso, vuelve a la versión simple del chat que tenías antes:

1. Elimina o renombra `scripts/ui/ChatBox.gd` actual
2. Copia el contenido del chat simple que funcionaba anteriormente
3. Elimina las referencias a socket_client

O usa el chat original que estaba funcionando antes de estos cambios.

## Contacto

Si sigues teniendo problemas:
1. Copia TODOS los mensajes de error de la consola de Godot
2. Verifica que el autoload esté configurado exactamente como se indica
3. Reinicia Godot completamente

El problema principal es que **SocketClient DEBE estar como autoload** con ese nombre exacto.