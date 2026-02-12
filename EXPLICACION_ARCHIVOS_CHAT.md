# Explicación de Archivos de Chat

## 🤔 ¿Por qué hay varios archivos?

Durante el desarrollo encontramos problemas con SocketClient, por eso creé varias versiones. Aquí está la explicación:

## 📁 Archivos y Sus Propósitos

### Scripts (.gd)

1. **`scripts/ui/ChatBox.gd`** ⭐ PRINCIPAL
   - Chat COMPLETO con todas las funcionalidades
   - Requiere SocketClient configurado como autoload
   - Se conecta al servidor
   - Soporta whispers, comandos, etc.
   - **Usa este para el juego real**

2. **`scripts/ui/ChatBoxLocal.gd`**
   - Versión SIMPLIFICADA sin SocketClient
   - NO se conecta al servidor
   - Solo para testing local
   - **Usa este solo para pruebas rápidas**

### Escenas (.tscn)

3. **`scenes/ChatBox.tscn`** ⭐ PRINCIPAL
   - Escena del chat que usa `ChatBox.gd`
   - Esta es la que debes agregar a tu juego

4. **`scenes/ChatBox_Simple.tscn`**
   - Copia de ChatBox.tscn con diferente UID
   - Creada durante troubleshooting
   - Puedes ignorar o eliminar

5. **`scenes/ChatBoxTest.tscn`** 
   - Escena STANDALONE para testing
   - Incluye fondo, instrucciones y el chat
   - Usa `ChatBoxLocal.gd`
   - **Solo para pruebas, NO para el juego**

## ❓ ¿Por qué funcionan individualmente pero no en el juego?

Cuando presionas Cmd+R en una escena, ejecutas ESA escena específicamente. Pero cuando ejecutas el juego (F5), solo se ejecuta la escena configurada como "Main Scene" en `project.godot`.

**El chat NO aparece en el juego porque no está agregado a tu escena principal.**

## ✅ ¿Cuál Debo Usar?

### Para el Juego Real:
```
Escena: scenes/ChatBox.tscn
Script: scripts/ui/ChatBox.gd
```

### Para Testing Rápido:
```
Escena: scenes/ChatBoxTest.tscn
Script: scripts/ui/ChatBoxLocal.gd
```

## 🎯 Próximo Paso

Necesito saber cuál es tu escena principal del juego para agregar el chat ahí.

Busca en `project.godot` la línea:
```
run/main_scene="uid://..."
```

O dime cuál de estas escenas es tu escena principal:
- `scenes/Main.tscn`
- `scenes/Game.tscn`
- `scenes/LoginScreen.tscn`
- Otra...

Una vez que lo sepamos, agregaré el chat a esa escena y funcionará en el juego.