# Calima Online - Godot Edition

Proyecto de portado del cliente de Calima Online desde JavaScript/HTML5 a Godot Engine 4.2+

## 🎮 Sobre el Proyecto

Este es un port del cliente de Calima Online, un MMORPG inspirado en Argentum Online, utilizando el motor de juegos Godot. El objetivo es crear una versión nativa del juego que pueda distribuirse en Steam y otras plataformas.

## 📁 Estructura del Proyecto

```
calima-online-steam/
├── project.godot          # Configuración del proyecto Godot
├── scenes/                # Escenas de Godot (.tscn)
├── scripts/               # Scripts GDScript
│   ├── core/             # Núcleo del juego
│   │   ├── GameConfig.gd # Configuración global
│   │   └── GameState.gd  # Estado global del juego
│   ├── entities/         # Entidades del juego
│   │   └── Player.gd     # Jugador
│   ├── network/          # Sistema de red
│   │   └── SocketClient.gd # Cliente WebSocket
│   ├── systems/          # Sistemas del juego
│   ├── ui/               # Interfaz de usuario
│   └── world/            # Generación y gestión del mundo
└── resources/            # Recursos (gráficos, audio, mapas)
    ├── graphics/
    ├── audio/
    └── maps/
```

## ✅ Sistemas Portados

### Core (Núcleo)
- [x] **GameConfig.gd** - Configuración global del juego
  - Constantes de balance
  - Configuración de tiles, combate, audio
  - Sistema de niveles y experiencia

- [x] **GameState.gd** - Estado global del juego
  - Gestión del estado del mapa actual
  - Arrays de entidades (enemigos, NPCs, objetos)
  - Sistema de modo online/offline
  - Funciones auxiliares de colisión

### Entidades
- [x] **Player.gd** - Jugador principal
  - Sistema de stats (HP, Mana, XP, Oro)
  - Movimiento en grilla con animaciones
  - Sistema de combate
  - Sistema de inventario
  - Señales para UI

### Red
- [x] **SocketClient.gd** - Socket.IO v4 client (Engine.IO over `WebSocketPeer`)
  - Same protocol and server endpoint as the web client (`/socket.io/`, JWT in `auth.token`)
  - Ping/pong heartbeat, automatic reconnection, event callbacks
  - Game helpers: `join_game`, `player_move`, `chat_message`, `player_attack`, `attack_npc`, `player_resurrect`
- [x] **MultiplayerManager.gd** - Online session (port of `MultiplayerManager.js`)
  - `join_game` → server start position/stats, remote players
  - Movement sync, `movement_rejected` correction, `player_joined/moved/left`, `map_changed`
  - `player_state_changed`, `stats_update`, `level_up`, `force_disconnect`
- [x] **OnlinePlayer.gd** - Remote players (name, level, HP bar, faction colour, chat bubbles)
- [x] **ChatBox.gd** - Global (`text`), map (`/m`), private (`/w name msg`, `/r`), `/online`

## 🚧 Pendiente de Portar

### Entidades
- [ ] **Enemy.gd** - Enemigos del juego
- [ ] **NPC.gd** - NPCs interactivos

### Sistemas
- [ ] **Combat.gd** - Sistema de combate PvE/PvP
- [ ] **Inventory.gd** - Sistema de inventario
- [ ] **MagicSystem.gd** - Sistema de magia y hechizos
- [ ] **AudioManager.gd** - Gestión de audio

### World (Mundo)
- [ ] **MapGenerator.gd** - Generación procedural de mapas
- [ ] **StaticWorldMaps.gd** - Mapas estáticos predefinidos
- [ ] **ObjectGenerator.gd** - Generación de objetos en el mundo

### UI (Interfaz)
- [ ] **UI.gd** - Sistema principal de UI
- [ ] **Chat.gd** - Sistema de chat
- [ ] **LoginScreen.gd** - Pantalla de login
- [ ] **Inventory UI** - Interfaz de inventario
- [ ] **SpellsUI.gd** - Interfaz de hechizos

### Renderizado
- [ ] **TileMapRenderer** - Renderizado del mapa de tiles
- [ ] **EntityRenderers** - Renderizado de entidades
- [ ] **Camera** - Sistema de cámara

## 🎯 Características Clave

### Compatibilidad con el Servidor Actual
El cliente Godot mantiene compatibilidad total con el servidor Node.js existente:
- Socket.IO protocol (same events as the web client, no extra port/bridge needed)
- Compatible JSON payloads
- Misma lógica de juego

### Arquitectura del Cliente Original

El cliente original (JavaScript) está organizado en:
- **config.js**: Configuración (✅ Portado)
- **state.js**: Estado global (✅ Portado)
- **api/**: Comunicación con servidor (✅ Parcialmente)
- **core/**: Lógica central (🚧 En progreso)
- **entities/**: Entidades del juego (🚧 En progreso)
- **graphics/**: Renderizado (⏳ Pendiente)
- **systems/**: Sistemas de juego (⏳ Pendiente)
- **ui/**: Interfaz de usuario (⏳ Pendiente)
- **world/**: Generación de mapas (⏳ Pendiente)

## 🛠️ Requisitos

- **Godot Engine**: 4.2 o superior
- **Sistema Operativo**: Windows, macOS, Linux
- **Servidor**: Requiere el servidor de Calima Online ejecutándose

## 📥 Instalación de Godot

### macOS
```bash
# Opción 1: Descargar desde el sitio oficial
# Ir a https://godotengine.org/download/macos/
# Descargar Godot 4.2+ y mover a /Applications

# Opción 2: Homebrew
brew install --cask godot

# Opción 3: Crear alias para el ejecutable
# Después de descargar, añadir a ~/.zshrc o ~/.bash_profile:
alias godot="/Applications/Godot.app/Contents/MacOS/Godot"
```

### Linux
```bash
# Ubuntu/Debian
sudo snap install godot-4

# O descargar desde https://godotengine.org/download/linux/
```

### Windows
```bash
# Descargar desde https://godotengine.org/download/windows/
# O usar Scoop:
scoop install godot
```

## 🚀 Cómo Usar

### Primera vez (sin Godot instalado)
Si aún no tienes Godot instalado:

1. **Descargar Godot**
   - Ve a https://godotengine.org/download/
   - Descarga Godot 4.2 o superior
   - Descomprime y ejecuta el editor

2. **Abrir el Proyecto**
   - En Godot Editor, haz clic en "Import"
   - Navega a la carpeta `calima-online-steam`
   - Selecciona el archivo `project.godot`
   - Haz clic en "Import & Edit"

### Con Godot instalado
Si ya tienes Godot en el PATH:

1. **Abrir el Proyecto**
   ```bash
   # Método 1: Desde terminal
   godot project.godot
   
   # Método 2: Si creaste un alias en macOS
   godot calima-online-steam/project.godot
   
   # Método 3: Abrir directamente el ejecutable
   /Applications/Godot.app/Contents/MacOS/Godot project.godot
   ```

2. **Configurar Servidor**
   - The server must be running at `localhost:3000` (REST API + Socket.IO on the same port)
   - Or change `base_url` in `scripts/network/ApiClient.gd`; the socket URL is derived from it

3. **Tests (headless)**
   ```bash
   godot --headless --path . --script res://tests/test_socket_protocol.gd
   ```

3. **Ejecutar el Juego**
   - Presionar F5 en Godot Editor
   - O usar el botón "Play" (▶️)

### Desarrollo sin Godot Editor
También puedes editar los scripts `.gd` con cualquier editor de texto:
- Visual Studio Code (con extensión "godot-tools")
- Sublime Text
- Vim/Neovim
- Cualquier editor que soporte syntax highlighting de GDScript

Pero necesitarás Godot Editor para:
- Crear/editar escenas (.tscn)
- Configurar nodos y propiedades visuales
- Probar y ejecutar el juego
- Usar el debugger integrado

## 📝 Convenciones de Código

### Nomenclatura
- **Clases**: PascalCase (ej: `GameConfig`, `Player`)
- **Variables**: snake_case (ej: `is_alive`, `max_hp`)
- **Constantes**: UPPER_CASE (ej: `TILE_SIZE`, `MAX_HP`)
- **Funciones**: snake_case (ej: `take_damage()`, `add_experience()`)

### Comentarios
```gdscript
## Documentación de clase (doble ##)
## Se muestra en el editor de Godot

# Comentario de línea (simple #)
```

## 🔄 Comparación con Cliente Original

### JavaScript → GDScript

| JavaScript | GDScript | Notas |
|------------|----------|-------|
| `const CONFIG = {}` | `class_name GameConfig` | Clase estática |
| `export` | `class_name` | Sistema de módulos |
| `let/var` | `var` | Variables |
| `function()` | `func` | Funciones |
| `class` | `class_name` | Clases |
| `setTimeout()` | `await get_tree().create_timer()` | Timers |
| `requestAnimationFrame()` | `_process()` | Game loop |

### Arquitectura

**JavaScript (Original)**
- Canvas 2D + JavaScript
- Event-driven
- Módulos ES6

**GDScript (Godot)**
- Nodos y escenas
- Signal-driven
- Sistema de nodos

## 📚 Recursos

- [Documentación de Godot](https://docs.godotengine.org/)
- [GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/index.html)
- [Cliente Original](../calima-online-client/)
- [Servidor](../calima-online-server/)

## 🎮 Controles

- **WASD / Flechas**: Movimiento
- **Espacio**: Atacar
- **E**: Interactuar
- **I**: Inventario (pendiente)
- **C**: Chat (pendiente)

## 🐛 Estado Actual

### Funcional
✅ Configuración del proyecto
✅ Sistema de configuración global
✅ Estado del juego
✅ Entidad del jugador con animaciones completas
✅ Cliente WebSocket
✅ Generación procedural de mapas (3 tipos)
✅ Sistema de renderizado con efectos visuales
✅ Animaciones del jugador (rebote, dirección, partículas)
✅ Animación de agua (efecto ondulante)
✅ Sistema de sombras
✅ Sistema de partículas (polvo, splash)
✅ UI en tiempo real
✅ Cámara que sigue al jugador

### En Desarrollo
🚧 Entidades adicionales (Enemy, NPC)
🚧 Sistema de combate completo
🚧 Sistema de inventario visual

### Pendiente
⏳ Sistema de audio
⏳ Chat multijugador
⏳ Sprites con texturas reales
⏳ Sistema de hechizos

## 📄 Licencia

Este proyecto es un port del cliente de Calima Online y mantiene la misma licencia que el proyecto original.

## 👥 Contribuir

Para contribuir al port de Godot:

1. Revisar el código JavaScript original en `../calima-online-client/`
2. Portar la lógica a GDScript siguiendo las convenciones
3. Mantener compatibilidad con el servidor
4. Documentar los cambios

## 🔗 Enlaces

- **Proyecto Principal**: [Calima Online](../)
- **Cliente Web**: [calima-online-client](../calima-online-client/)
- **Servidor**: [calima-online-server](../calima-online-server/)
- **Argentum Online**: Juego original de inspiración
## Server maps

`data/maps/*.json` is a copy of `calima-online-server/src/data/maps/`. The client renders these maps,
uses the same walkability rules as the server's `MapManager.isWalkable`, and handles portals and
edge transitions (`adjacentMaps`) like the web client. Keep both folders in sync when maps change.

## Mobile controls

On touch devices (mobile export, mobile browsers, or `-- --touch` on desktop) a virtual joystick
(movement) plus attack ⚔ and chat 💬 buttons are shown. They drive the regular InputMap actions.

## Tests

```
godot --headless --path . --script res://tests/test_socket_protocol.gd
godot --headless --path . --script res://tests/test_world_maps.gd
godot --headless --path . --script res://tests/test_server_status.gd
```

## Web deployment: server connection

The web build talks to the game server through its own domain: nginx proxies
`/api`, `/health` and `/socket.io` to the server, so it does not depend on CORS
or on the Godot domain being listed in the server's `CORS_ORIGIN`.

- `API_URL` — server API URL used as the proxy target (default:
  `https://calima-online-server-production.up.railway.app/api`).
- `WEB_URL` — optional web client URL; enables the "Manual del Juego" menu entry (`$WEB_URL/manual/`).
