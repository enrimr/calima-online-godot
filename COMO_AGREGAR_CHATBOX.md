# Cómo Agregar el ChatBox a tu Escena

## Problema
El ChatBox ha sido creado pero no está visible en el juego porque no está instanciado en la escena principal.

## Solución Rápida

### Opción 1: Agregar Manualmente en el Editor de Godot

1. **Abre tu escena principal** (probablemente `scenes/Main.tscn`)

2. **Instancia el ChatBox**:
   - En el panel "Scene" (Escena), haz click derecho en el nodo raíz
   - Selecciona "Instantiate Child Scene" (Instanciar Escena Hija)
   - Navega a `scenes/ChatBox.tscn` y selecciónalo
   - Click en "Open" (Abrir)

3. **Verifica la posición**:
   - El ChatBox debería aparecer automáticamente en la esquina inferior izquierda
   - Si no está visible, selecciona el nodo ChatBox y verifica:
     - En el Inspector, "Visible" debe estar marcado (✓)
     - "Layout" debe ser "Bottom Left"

4. **Guarda la escena** (Ctrl+S)

5. **Ejecuta el juego** (F5)

### Opción 2: Crear un Nodo Autoload

Si quieres que el ChatBox esté disponible en todas las escenas:

1. **Ve a Project > Project Settings > Autoload**

2. **Agrega el ChatBox**:
   - Click en el ícono de carpeta
   - Selecciona `scenes/ChatBox.tscn`
   - Node Name: `ChatBox`
   - Click en "Add"

3. **Cierra las configuraciones**

4. **Ejecuta el juego** (F5)

### Opción 3: Instanciar por Código

Si prefieres agregar el ChatBox programáticamente:

```gdscript
# En tu script principal (ej: Game.gd o Main.gd)

func _ready():
    # Cargar la escena del ChatBox
    var chat_box_scene = preload("res://scenes/ChatBox.tscn")
    var chat_box = chat_box_scene.instantiate()
    
    # Agregarlo como hijo
    add_child(chat_box)
    
    # Asegurarse de que esté al frente
    move_child(chat_box, get_child_count() - 1)
```

## Verificación

Después de agregar el ChatBox, deberías ver:

1. **En la consola de Godot**:
```
✅ SocketClient inicializado
[ChatBox] Sistema de chat inicializado
[ChatBox] Eventos de socket conectados
```

2. **En la pantalla del juego**:
   - Una caja semi-transparente en la esquina inferior izquierda
   - Mensaje de bienvenida visible en el chat
   - Campo de input con texto "Press Enter to chat..."

## Troubleshooting

### El ChatBox no aparece después de instanciarlo

**Verifica el Inspector cuando tengas el ChatBox seleccionado**:
- ✓ Visible debe estar marcado
- Layout debe ser correcto
- Z Index debe ser alto (ej: 100) para estar encima de otros elementos

**Prueba cambiar los offsets**:
```gdscript
# En el Inspector del ChatBox:
Anchor Left: 0
Anchor Top: 1
Anchor Right: 0
Anchor Bottom: 1
Offset Left: 10
Offset Top: -210
Offset Right: 410
Offset Bottom: -10
```

### El ChatBox aparece pero está en el lugar equivocado

1. Selecciona el nodo ChatBox en el Scene panel
2. En el Inspector, busca "Layout"
3. Click en el botón "Layout" y selecciona "Bottom Left"

### El ChatBox está muy pequeño o grande

Ajusta los offsets en el Inspector:
- Para hacerlo más grande: aumenta `Offset Right` o disminuye `Offset Top`
- Para hacerlo más pequeño: disminuye `Offset Right` o aumenta `Offset Top`

## Tamaño Recomendado

- **Ancho**: 400 píxeles (Offset Right: 410 con Left: 10)
- **Alto**: 200 píxeles (Offset Bottom: -10 con Top: -210)

## Posicionamiento Alternativo

Si quieres el chat en otra posición:

### Esquina Superior Izquierda
```
Anchor Left: 0, Anchor Top: 0, Anchor Right: 0, Anchor Bottom: 0
Offset Left: 10, Offset Top: 10, Offset Right: 410, Offset Bottom: 210
```

### Esquina Inferior Derecha
```
Anchor Left: 1, Anchor Top: 1, Anchor Right: 1, Anchor Bottom: 1
Offset Left: -410, Offset Top: -210, Offset Right: -10, Offset Bottom: -10
```

### Centro Inferior
```
Anchor Left: 0.5, Anchor Top: 1, Anchor Right: 0.5, Anchor Bottom: 1
Offset Left: -200, Offset Top: -210, Offset Right: 200, Offset Bottom: -10
```

## Siguiente Paso

Una vez que el ChatBox esté visible:
1. Presiona Enter para abrirlo
2. Escribe `/help` para ver los comandos
3. ¡Empieza a chatear!

Si sigues teniendo problemas, verifica la consola de Godot para errores.