# 🎮 Cómo Probar Calima Online - Godot Edition

Guía rápida para probar el juego en Godot.

## ✅ Prerrequisitos

1. **Godot Engine 4.2+** instalado
2. Haber seguido la guía en `INSTALACION_GODOT_MACOS.md` si usas macOS

## 🚀 Pasos para Ejecutar

### 1. Abrir el Proyecto

```bash
cd calima-online-steam
godot project.godot
```

O desde Godot Editor:
- Abre Godot
- Click en "Import"
- Selecciona `calima-online-steam/project.godot`
- Click en "Import & Edit"

### 2. Ejecutar el Juego

En Godot Editor:
- Presiona **F5** (o el botón Play ▶️ en la esquina superior derecha)

## 🎯 Qué Deberías Ver

Al ejecutar el proyecto verás:

1. **Un mapa generado proceduralmente** con diferentes colores:
   - 🟢 **Verde**: Césped (caminable)
   - 🟤 **Café oscuro**: Muros (no caminable)
   - 🌲 **Verde oscuro**: Árboles (no caminable)
   - ⚪ **Gris**: Piedras (no caminable)

2. **UI en la esquina superior izquierda** mostrando:
   - HP, Mana, Nivel, Oro del jugador
   - Posición actual (x, y)
   - Mapa actual
   - Controles

3. **Un cuadrado que representa al jugador** (si se renderiza)

## 🎮 Controles

- **WASD** o **Flechas**: Mover al jugador
- **ESC**: Salir del juego (en juego ejecutado)

## 🐛 Qué Esperar (Versión Actual)

### ✅ Funciona:
- Generación procedural de mapas
- Sistema de tiles básico
- UI mostrando stats del jugador
- Sistema de configuración completo

### 🚧 En Desarrollo:
- Renderizado visual del jugador (actualmente invisible pero funcional)
- Animaciones de movimiento
- Sprites para tiles (ahora son ColorRect)
- Enemigos y NPCs
- Sistema de combate
- Sonido y música

## 📊 Debugging

### Ver la Consola

En Godot Editor, abre la pestaña "Output" (abajo) para ver los logs:

```
🎮 Inicializando Calima Online...
✅ GameState inicializado
🗺️ Generando mapa: field
✅ Mapa generado: 40x60
✅ Mapa cargado: 40x60
✅ Juego inicializado correctamente
✅ Player inicializado en grid (18, 15)
```

### Si No Ves al Jugador

Es normal en esta versión. El jugador existe pero no tiene sprite visual todavía. Puedes verificar que funciona viendo:
- Los logs en la consola
- La UI que se actualiza
- El player node en el árbol de escenas

### Si el Juego No Inicia

1. **Verifica que GameState está configurado como autoload**:
   - Project → Project Settings → Autoload
   - Debe aparecer `GameState` apuntando a `res://scripts/core/GameState.gd`

2. **Revisa los errores en Output**:
   - Busca líneas rojas con "ERROR:"
   - Los errores más comunes son de nombres de clases

3. **Reinicia Godot Editor**:
   - A veces Godot necesita reiniciarse para cargar cambios

## 🔍 Explorando el Código

### Archivos Clave para Entender:

1. **`scripts/core/Game.gd`**: Orquestador principal
2. **`scripts/core/GameState.gd`**: Estado global (autoload)
3. **`scripts/core/GameConfig.gd`**: Configuración y constantes
4. **`scripts/entities/Player.gd`**: Lógica del jugador
5. **`scripts/world/MapGenerator.gd`**: Generación de mapas

### Modificar Parámetros

Para experimentar, puedes modificar en `GameConfig.gd`:

```gdscript
# Cambiar tamaño del mapa
const MAP_WIDTH: int = 100  # Por defecto: 60
const MAP_HEIGHT: int = 80  # Por defecto: 40

# Cambiar stats iniciales del jugador
class PlayerConfig:
    const STARTING_HP: int = 200  # Por defecto: 100
    const STARTING_MANA: int = 100  # Por defecto: 50
```

Guarda y vuelve a ejecutar (F5).

## 📝 Próximos Pasos

Para continuar el desarrollo:

1. **Añadir sprites visuales** para tiles y jugador
2. **Implementar cámara** que siga al jugador
3. **Añadir enemigos** con IA básica
4. **Sistema de combate** funcional
5. **NPCs** interactivos
6. **Sistema de inventario** visual

Ver `README.md` para la lista completa de sistemas pendientes.

## 🆘 Soporte

Si encuentras problemas:

1. Revisa la consola de Godot (Output)
2. Verifica que todos los archivos `.gd` no tengan errores de sintaxis
3. Consulta `.clinerules` para convenciones del código
4. Revisa `README.md` para arquitectura del proyecto