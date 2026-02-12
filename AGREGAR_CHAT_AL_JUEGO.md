# Cómo Agregar el Chat a tu Juego

## 🎯 Problema Actual

Has probado las escenas individualmente (Cmd+R) y funcionan, pero NO aparecen en el juego porque no están agregadas a las escenas del juego.

## 📋 Tu Estructura Actual

```
LoginScreen.tscn (escena principal)
    └─> Después del login, probablemente carga Main.tscn o similar
```

## ✅ Solución: Agregar ChatBox a la Escena de Juego

### Opción 1: Agregar a Main.tscn (RECOMENDADO)

Si tienes una escena `Main.tscn` que se carga después del login:

1. **Abre Godot**
2. **Abre** `scenes/Main.tscn` en el editor
3. **Click derecho en el nodo raíz** (probablemente se llama "Main" o "Game")
4. **Selecciona** "Instantiate Child Scene"
5. **Navega a** `scenes/ChatBox.tscn`
6. **Click** "Open"
7. **IMPORTANTE**: Asegúrate de que el nodo ChatBox esté visible:
   - Selecciona el nodo ChatBox en el Scene tree
   - En el Inspector, verifica que "Visible" esté marcado (✓)
8. **Guarda** la escena (Ctrl+S)
9. **Ejecuta** el juego (F5)

### Opción 2: Agregar como Autoload (ALTERNATIVA)

Si quieres que el chat esté disponible en TODAS las escenas:

1. **Abre Godot**
2. **Ve a** `Project > Project Settings`
3. **Click en** la pestaña "Autoload"
4. **Click en** el ícono de carpeta
5. **Selecciona** `scenes/ChatBox.tscn`
6. **Node Name**: `ChatBox`
7. **Click** "Add"
8. **Cierra** Project Settings
9. **El chat estará disponible globalmente**

### Opción 3: Agregar Programáticamente

Si prefieres instanciarlo por código, en tu script principal (ej: `Game.gd`):

```gdscript
func _ready():
    # ... tu código existente ...
    
    # Cargar y agregar el ChatBox
    var chat_box_scene = preload("res://scenes/ChatBox.tscn")
    var chat_box = chat_box_scene.instantiate()
    add_child(chat_box)
    
    print("ChatBox agregado al juego")
```

## 🔍 ¿Dónde Está Mi Escena de Juego?

Para encontrar tu escena de juego:

1. Abre `scenes/LoginScreen.tscn`
2. Busca el script `LoginScreen.gd`
3. Busca algo como:
   ```gdscript
   get_tree().change_scene_to_file("res://scenes/Main.tscn")
   ```
   o
   ```gdscript
   get_tree().change_scene_to_packed(main_scene)
   ```
4. Esa es la escena donde debes agregar el ChatBox

## ⚠️ Importante: ¿ChatBox.gd o ChatBoxLocal.gd?

### Usa ChatBox.gd si:
- ✓ Quieres conectarte al servidor
- ✓ Necesitas chat multiplayer
- ✓ Quieres whispers y comandos completos
- ✓ **REQUIERE**: SocketClient configurado como autoload

### Usa ChatBoxLocal.gd si:
- ✓ Solo quieres probar el chat localmente
- ✓ No tienes servidor configurado
- ✓ Testing rápido

## 🐛 Troubleshooting

### "El chat no aparece después de agregarlo"

1. **Verifica que esté visible**:
   - Selecciona el nodo ChatBox en el Scene tree
   - Inspector → Visibility → Visible debe estar marcado

2. **Verifica la posición**:
   - El ChatBox debe estar en la esquina inferior izquierda
   - Offsets: Left=10, Top=-210, Right=410, Bottom=-10

3. **Verifica el tamaño de ventana**:
   - Si tu ventana es muy pequeña, el chat podría estar fuera de vista

### "Veo errores de SocketClient"

Si usas `ChatBox.gd` (el completo) y ves errores:

1. Abre Godot
2. Ve a `Project > Project Settings > Autoload`
3. Verifica que `SocketClient` esté en la lista
4. Si NO está, agrégalo:
   - Path: `res://scripts/network/SocketClient.gd`
   - Node Name: `SocketClient`
   - Click "Add"
5. Reinicia Godot

### "Quiero probar SIN servidor"

Usa `ChatBoxTest.tscn` o cambia la escena ChatBox.tscn para usar `ChatBoxLocal.gd`:

1. Abre `scenes/ChatBox.tscn`
2. Selecciona el nodo raíz "ChatBox"
3. En Inspector, cambia el Script a `res://scripts/ui/ChatBoxLocal.gd`
4. Guarda

## 📝 Resumen de Archivos

| Archivo | Propósito | Cuándo Usar |
|---------|-----------|-------------|
| `ChatBox.tscn` | Escena principal del chat | Agregar al juego |
| `ChatBox.gd` | Script completo con servidor | Juego real |
| `ChatBoxLocal.gd` | Script sin servidor | Testing local |
| `ChatBoxTest.tscn` | Escena de prueba standalone | Solo para probar |
| `ChatBox_Simple.tscn` | Copia (puede eliminar) | Ignorar |

## 🎉 Verificación Final

Después de agregar el chat a tu escena de juego:

1. **Ejecuta el juego** (F5)
2. **Espera a que cargue** la escena donde agregaste el chat
3. **Busca la esquina inferior izquierda**
4. **Presiona Enter** para abrir el chat
5. **Escribe** `/help` y Enter

Si ves el chat y funciona, ¡éxito! 🎊

## ❓ ¿Necesitas Ayuda?

Si sigues sin ver el chat, dime:
1. ¿Cuál es el nombre de tu escena principal después del login?
2. ¿Ves algún error en la consola de Godot?
3. ¿El ChatBoxTest.tscn funciona cuando lo ejecutas solo?