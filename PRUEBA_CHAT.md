# Guía de Prueba del Sistema de Chat

## Objetivo

Verificar que el sistema de chat de Godot funciona correctamente y se comunica con el servidor de la misma manera que el cliente HTML/JS.

## Requisitos Previos

1. Servidor de Calima Online ejecutándose
2. Godot con el proyecto calima-online-steam abierto
3. ChatBox.tscn instanciado en la escena principal
4. SocketClient configurado como autoload

## Pruebas Básicas

### Test 1: Inicialización del Chat

**Objetivo**: Verificar que el chat se inicializa correctamente

**Pasos**:
1. Ejecuta el juego en Godot (F5)
2. Observa la consola de Godot

**Resultado Esperado**:
```
[ChatBox] Sistema de chat inicializado
[ChatBox] Eventos de socket conectados
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 2: Apertura del Chat

**Objetivo**: Verificar que el chat se abre con Enter

**Pasos**:
1. Ejecuta el juego
2. Presiona Enter

**Resultado Esperado**:
- El campo de input del chat obtiene el foco
- El placeholder cambia de "Press Enter to chat..." a "Type message and press Enter..."
- El movimiento del jugador se desactiva

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 3: Cierre del Chat con Escape

**Objetivo**: Verificar que el chat se cierra con Escape

**Pasos**:
1. Abre el chat con Enter
2. Presiona Escape

**Resultado Esperado**:
- El chat pierde el foco
- El placeholder vuelve a "Press Enter to chat..."
- El movimiento del jugador se reactiva

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 4: Envío de Mensaje Vacío

**Objetivo**: Verificar que no se envían mensajes vacíos

**Pasos**:
1. Abre el chat con Enter
2. Sin escribir nada, presiona Enter

**Resultado Esperado**:
- El chat se cierra automáticamente
- No se envía ningún mensaje
- No aparece ningún mensaje en el historial

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Comandos

### Test 5: Comando /help

**Objetivo**: Verificar que el comando de ayuda funciona

**Pasos**:
1. Abre el chat
2. Escribe `/help`
3. Presiona Enter

**Resultado Esperado**:
```
[Sistema] === COMANDOS DE CHAT ===
/w <usuario> <mensaje> - Enviar mensaje privado (susurro)
/r <mensaje> - Responder al último susurro
/clear - Limpiar el chat
/online - Ver jugadores conectados
/help - Mostrar esta ayuda
/ping - Verificar conexión

=== ATAJOS ===
↑/↓ - Navegar historial de comandos
ESC - Cerrar/Abrir chat
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 6: Comando /clear

**Objetivo**: Verificar que el chat se limpia

**Pasos**:
1. Envía algunos mensajes de prueba
2. Escribe `/clear`
3. Presiona Enter

**Resultado Esperado**:
- Todo el historial de mensajes se borra
- Aparece el mensaje "Chat limpiado."

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 7: Comando /ping

**Objetivo**: Verificar respuesta básica del sistema

**Pasos**:
1. Abre el chat
2. Escribe `/ping`
3. Presiona Enter

**Resultado Esperado**:
- Aparece el mensaje "Pong!" en azul claro

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 8: Comando Desconocido

**Objetivo**: Verificar manejo de comandos inválidos

**Pasos**:
1. Abre el chat
2. Escribe `/comandoinvalido`
3. Presiona Enter

**Resultado Esperado**:
```
[Sistema] Comando desconocido: /comandoinvalido. Escribe /help para ver comandos disponibles.
```

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Historial

### Test 9: Historial de Comandos (Flecha Arriba)

**Objetivo**: Verificar navegación por historial con flecha arriba

**Pasos**:
1. Envía el comando `/ping`
2. Abre el chat nuevamente
3. Presiona flecha arriba

**Resultado Esperado**:
- El input se llena con `/ping`

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 10: Historial de Comandos (Flecha Abajo)

**Objetivo**: Verificar navegación por historial con flecha abajo

**Pasos**:
1. Envía varios comandos: `/ping`, `/help`
2. Abre el chat
3. Presiona flecha arriba dos veces (debería mostrar `/help`)
4. Presiona flecha abajo (debería mostrar `/ping`)

**Resultado Esperado**:
- La navegación funciona correctamente
- Flecha abajo lleva al comando más reciente

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Mensajes

### Test 11: Mensaje Global

**Objetivo**: Verificar envío de mensajes globales

**Pasos**:
1. Abre el chat
2. Escribe "Hola mundo"
3. Presiona Enter
4. Observa la consola de Godot

**Resultado Esperado en Consola**:
```
📤 Mensaje enviado: chat:message
```

**Resultado Esperado en Chat**:
- El mensaje no aparece aún localmente
- Esperar que el servidor lo reenvíe
- Cuando llega del servidor, aparecerá en blanco

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Conexión con Servidor

### Test 12: Conexión al Servidor

**Objetivo**: Verificar conexión con el servidor

**Pasos**:
1. Asegúrate de que el servidor está ejecutándose
2. Ejecuta el juego
3. Observa la consola de Godot

**Resultado Esperado**:
```
✅ SocketClient inicializado
🔌 Conectando a servidor: ws://localhost:3001
✅ Conectado al servidor
🔑 Socket ID asignado: [id único]
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 13: Sin Conexión

**Objetivo**: Verificar comportamiento sin servidor

**Pasos**:
1. Asegúrate de que el servidor NO está ejecutándose
2. Abre el chat
3. Escribe "Hola"
4. Presiona Enter

**Resultado Esperado en Chat**:
```
[Sistema] No estás conectado al servidor.
```

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Mensajes Privados

### Test 14: Comando /w Incompleto

**Objetivo**: Verificar validación de comando whisper

**Pasos**:
1. Abre el chat
2. Escribe `/w`
3. Presiona Enter

**Resultado Esperado**:
```
[Sistema] Uso: /w <usuario> <mensaje>
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 15: Comando /w sin Mensaje

**Objetivo**: Verificar validación de comando whisper

**Pasos**:
1. Abre el chat
2. Escribe `/w Usuario`
3. Presiona Enter

**Resultado Esperado**:
```
[Sistema] Uso: /w <usuario> <mensaje>
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 16: Mensaje Privado (con 2 clientes)

**Objetivo**: Verificar envío de mensajes privados

**Requisitos**: 2 clientes conectados

**Pasos en Cliente A**:
1. Abre el chat
2. Escribe `/w NombreUsuarioB Hola en privado`
3. Presiona Enter

**Resultado Esperado en Cliente A**:
- Mensaje en rosa: `[Tú → NombreUsuarioB] Hola en privado`

**Resultado Esperado en Cliente B**:
- Mensaje en dorado: `[NombreUsuarioA →] Hola en privado`

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 17: Comando /r sin Susurro Previo

**Objetivo**: Verificar validación de reply

**Pasos**:
1. Abre el chat
2. Escribe `/r Hola`
3. Presiona Enter

**Resultado Esperado**:
```
[Sistema] No hay nadie a quien responder.
```

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 18: Comando /r Después de Recibir Susurro

**Objetivo**: Verificar reply a último susurro

**Requisitos**: Haber recibido un susurro de otro jugador

**Pasos**:
1. Recibe un susurro de Usuario A
2. Abre el chat
3. Escribe `/r Hola de vuelta`
4. Presiona Enter

**Resultado Esperado**:
- El mensaje se envía a Usuario A (mismo comportamiento que `/w Usuario A Hola de vuelta`)

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Formateo

### Test 19: Emojis Simples

**Objetivo**: Verificar conversión de emojis

**Pasos**:
1. Abre el chat
2. Escribe "Hola :) :D <3"
3. Presiona Enter

**Resultado Esperado**:
- El mensaje aparece como: "Hola 😊 😄 ❤️"

**Estado**: ✅ Pasa / ❌ Falla

---

### Test 20: Timestamps

**Objetivo**: Verificar que los timestamps aparecen

**Pasos**:
1. Envía cualquier mensaje
2. Observa el mensaje en el chat

**Resultado Esperado**:
- El mensaje tiene formato: `[HH:MM] [Usuario]: mensaje`
- Por ejemplo: `[19:30] [Sistema]: ¡Bienvenido a Calima Online!`

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Protección Anti-Spam

### Test 21: Spam de Mensajes

**Objetivo**: Verificar protección anti-spam

**Pasos**:
1. Abre el chat
2. Envía un mensaje
3. Inmediatamente abre el chat de nuevo
4. Intenta enviar otro mensaje rápidamente

**Resultado Esperado**:
- Si es muy rápido (< 500ms), aparece:
  ```
  [Sistema] Por favor, espera un momento antes de enviar otro mensaje.
  ```

**Estado**: ✅ Pasa / ❌ Falla

---

## Pruebas de Límite de Mensajes

### Test 22: Límite de 100 Mensajes

**Objetivo**: Verificar que se mantienen solo 100 mensajes

**Pasos**:
1. Usa el comando `/ping` repetidamente más de 100 veces
2. Observa el historial de chat

**Resultado Esperado**:
- Solo se mantienen los últimos 100 mensajes
- Los mensajes más antiguos se eliminan automáticamente

**Estado**: ✅ Pasa / ❌ Falla

---

## Checklist de Verificación Final

Antes de dar por completada la implementación, verifica:

- [ ] ChatBox.tscn está instanciado en la escena principal
- [ ] SocketClient está configurado como autoload
- [ ] El chat aparece en la esquina inferior izquierda
- [ ] Enter abre/cierra el chat
- [ ] Escape cierra el chat
- [ ] Los mensajes se envían al servidor
- [ ] Los mensajes se reciben del servidor
- [ ] Los comandos funcionan correctamente
- [ ] Los colores se muestran correctamente
- [ ] Los timestamps aparecen
- [ ] Los emojis se convierten
- [ ] El historial de comandos funciona
- [ ] La protección anti-spam funciona
- [ ] Los susurros funcionan (si hay 2+ clientes)
- [ ] El comando /r funciona después de recibir un susurro
- [ ] El límite de 100 mensajes funciona

## Notas de Implementación

### Diferencias con el Cliente HTML/JS

1. **Arquitectura**: 
   - HTML/JS usa eventos DOM
   - Godot usa señales y nodos

2. **Renderizado**:
   - HTML/JS usa CSS para colores
   - Godot usa BBCode en RichTextLabel

3. **Input**:
   - HTML/JS captura eventos de teclado en el input
   - Godot usa _input() y señales de LineEdit

4. **Conexión**:
   - HTML/JS usa socket.io client
   - Godot usa WebSocketPeer

### Eventos Equivalentes

| HTML/JS | Godot |
|---------|-------|
| `socket.on('event', callback)` | `SocketClient.on('event', callback)` |
| `socket.emit('event', data)` | `SocketClient.emit_event('event', data)` |
| `addEventListener('keydown', ...)` | `func _input(event)` |
| `innerHTML = ...` | `label.text = ...` |
| CSS classes | BBCode color tags |

## Resumen

Si todos los tests pasan, el sistema de chat está completamente funcional y equivalente al del cliente HTML/JS. Si algún test falla, revisa:

1. La consola de Godot para errores
2. Los logs del servidor
3. Que las señales estén correctamente conectadas
4. Que los nodos de UI existan y estén visibles

¡Buena suerte con las pruebas! 🎮💬
