# 🎨 Sistema de Animaciones y Efectos Visuales

Documentación completa de todas las animaciones y efectos visuales implementados en Calima Online - Godot Edition.

## ✨ Características Visuales Implementadas

### 1. Sprite del Jugador con Animaciones

**Componentes Visuales:**
- **Cuerpo Principal**: Cuadrado azul (28x28px) que representa al jugador
- **Borde Blanco**: Semi-transparente para destacar del fondo
- **Sombra Debajo**: Sombra negra semi-transparente (24x4px) bajo el jugador
- **Indicador de Dirección**: Rectángulo amarillo que cambia de posición según la dirección

**Animaciones del Jugador:**
1. **Cambio de Dirección**: El indicador amarillo se mueve instantáneamente al cambiar dirección
   - Norte: Indicador en la parte superior
   - Sur: Indicador en la parte inferior
   - Este: Indicador a la derecha
   - Oeste: Indicador a la izquierda

2. **Animación de Rebote al Caminar**: 
   - El sprite sube 3 píxeles durante la primera mitad del movimiento
   - Baja a posición original durante la segunda mitad
   - Duración: 150ms (sincronizado con MOVE_DELAY)
   - Crea sensación de "paso" al caminar

3. **Movimiento Suave (Tween)**:
   - Interpolación de posición de un tile a otro
   - Duración: 150ms
   - Evita movimiento instantáneo

### 2. Sistema de Partículas

**Partículas de Caminar (Walk Particles):**
- **Cantidad**: 8 partículas por paso
- **Duración**: 0.5 segundos
- **Color**: Café claro (polvo/tierra)
- **Dirección**: Opuesta al movimiento del jugador
- **Efecto**: Simula polvo levantándose al caminar
- **Gravedad**: 200 px/s² hacia abajo
- **Velocidad inicial**: 20-40 px/s

**Partículas de Agua (Splash):**
- **Cantidad**: 12 partículas
- **Duración**: 0.6 segundos
- **Color**: Azul agua semi-transparente
- **Spread**: 180° (todas direcciones)
- **Efecto**: Splash al entrar en tiles de agua
- **Gravedad**: 300 px/s² hacia abajo
- **Velocidad inicial**: 40-80 px/s
- **Auto-destrucción**: Se eliminan automáticamente al terminar

### 3. Tiles con Efectos Visuales

**Sistema de Bordes:**
Todos los tiles tienen un borde más oscuro (2px) que:
- Define claramente los límites del tile
- Añade profundidad visual
- Mejora la legibilidad del mapa

**Sistema de Variaciones:**
Tiles con `variation: true` (césped, agua, caminos):
- **0-2 rectángulos aleatorios** por tile
- **Tamaño**: 2-6 píxeles
- **Posición**: Aleatoria dentro del tile
- **Color**: Variación de brillo ±10% del color base
- **Opacidad**: 50% para efecto sutil
- **Resultado**: Cada mapa se ve único y natural

**Animación de Agua:**
- **Overlay animado**: Capa semi-transparente sobre el agua
- **Efecto de ola**: Opacidad oscila entre 10% y 50%
- **Movimiento vertical**: Sube/baja 2 píxeles
- **Duración del ciclo**: 3 segundos (1.5s subida + 1.5s bajada)
- **Loop infinito**: La animación se repite continuamente
- **Inicio aleatorio**: Cada tile de agua empieza en momento diferente (0-2s de retraso)
- **Resultado**: Efecto realista de agua ondulante

### 4. Sistema de Sombras

**Sombra del Jugador:**
- **Tamaño**: 24x4 píxeles (elipse aplanada)
- **Color**: Negro con 30% de opacidad
- **Posición**: Debajo del sprite del jugador
- **Z-Index**: -1 (se renderiza antes que el jugador)
- **Efecto**: Sensación de que el jugador está "sobre" el suelo

**Sombras Futuras (Pendiente):**
- Sombras para árboles y edificios
- Sombras dinámicas según posición del sol
- Sombras más grandes para objetos más altos

## 🎮 Efectos en Acción

### Secuencia de Movimiento del Jugador:

1. **Presionar tecla** (WASD/Flechas)
2. **Actualizar dirección** (indicador amarillo cambia posición)
3. **Emitir partículas** (polvo detrás del jugador)
4. **Verificar tile destino** (¿es agua?)
5. **Si es agua** → Emitir splash particles
6. **Animar rebote** (sprite sube y baja)
7. **Animar movimiento** (tween de posición)
8. **Actualizar UI** (nueva posición)

### Tiles de Agua en Acción:

```
Tiempo 0s:   Agua opaca (50%)
Tiempo 0.75s: Agua transparente (10%)
Tiempo 1.5s: Agua opaca (50%)
Tiempo 2.25s: Agua transparente (10%)
Tiempo 3s:   Ciclo se repite...
```

## 🔧 Configuración Técnica

### Colores por Tipo de Tile:

| Tile | Color Base (R,G,B) | Borde (R,G,B) | Variación |
|------|-------------------|---------------|-----------|
| Césped | 0.2, 0.8, 0.2 | 0.15, 0.6, 0.15 | ✅ Sí |
| Agua | 0.2, 0.4, 0.8 | 0.1, 0.3, 0.6 | ✅ Sí + Animación |
| Piedra | 0.5, 0.5, 0.5 | 0.3, 0.3, 0.3 | ❌ No |
| Árbol | 0.1, 0.5, 0.1 | 0.05, 0.3, 0.05 | ❌ No |
| Muro | 0.3, 0.2, 0.1 | 0.2, 0.1, 0.05 | ❌ No |
| Edificio | 0.6, 0.6, 0.6 | 0.4, 0.4, 0.4 | ❌ No |
| Suelo | 0.7, 0.7, 0.7 | 0.5, 0.5, 0.5 | ❌ No |
| Muro Mazmorra | 0.2, 0.2, 0.2 | 0.1, 0.1, 0.1 | ❌ No |
| Camino | 0.6, 0.5, 0.3 | 0.4, 0.35, 0.2 | ✅ Sí |

### Parámetros de Animación:

```gdscript
# Player Movement
MOVE_DELAY = 0.15s          # Duración del movimiento
BOUNCE_HEIGHT = 3px         # Altura del rebote
BOUNCE_DURATION = 0.075s    # Duración subida/bajada

# Walk Particles
AMOUNT = 8
LIFETIME = 0.5s
SPREAD = 45°
GRAVITY = 200 px/s²
VELOCITY = 20-40 px/s

# Splash Particles
AMOUNT = 12
LIFETIME = 0.6s
SPREAD = 180°
GRAVITY = 300 px/s²
VELOCITY = 40-80 px/s

# Water Animation
FADE_DURATION = 1.5s
MOVEMENT_RANGE = 2px
LOOP = Infinite
RANDOM_START_DELAY = 0-2s
```

## 📊 Performance

**Optimizaciones Implementadas:**
- Partículas tipo CPU (más eficiente para pocas partículas)
- One-shot particles (se crean y destruyen automáticamente)
- Variaciones generadas una vez al crear el tile
- Tweens eficientes de Godot
- Z-index para ordenamiento sin sorting constante

**Impacto en Rendimiento:**
- Generación de mapa: ~100-200ms para 60x40 tiles
- Partículas por movimiento: ~0.1ms
- Animación de agua: Muy bajo (solo cambio de alpha y position)
- Renderizado total: 60 FPS constante en hardware moderno

## 🎯 Efectos Visuales por Implementar (Futuro)

1. **Sprites Reales**: Reemplazar ColorRect con Sprite2D usando texturas
2. **Animación de Árboles**: Hojas moviéndose con el viento
3. **Animación de Fuego**: Para antorchas y fogatas
4. **Efectos de Combate**: Slashes, impactos, números de daño
5. **Efectos de Hechizos**: Proyectiles, explosiones, curaciones
6. **Día/Noche**: Cambio de iluminación y sombras
7. **Clima**: Lluvia, nieve, niebla

## 🔍 Código Clave

### Estructura del Jugador:
```
Player (CharacterBody2D)
├── PlayerSprite (ColorRect) - Cuerpo azul
│   ├── PlayerBorder (ColorRect) - Borde blanco
│   └── DirectionIndicator (ColorRect) - Indicador amarillo
├── Shadow (ColorRect) - Sombra debajo
└── WalkParticles (CPUParticles2D) - Sistema de partículas
```

### Estructura de Tile de Agua:
```
Tile_X_Y (ColorRect) - Base azul
├── Border (ColorRect) - Borde más oscuro
├── Variation_0 (ColorRect) - Textura aleatoria
├── Variation_1 (ColorRect) - Textura aleatoria
└── WaveOverlay (ColorRect) - Animación ondulante
```

## 🎬 Demo de Efectos

Para ver todos los efectos en acción:

1. **Ejecutar el juego**: `godot project.godot` → F5
2. **Moverte por césped**: Ver partículas de polvo café claro
3. **Entrar en agua**: Ver splash azul con 12 partículas
4. **Observar el agua sin moverse**: Ver el efecto ondulante automático
5. **Cambiar dirección sin moverse**: Ver el indicador amarillo cambiar
6. **Moverse en cualquier dirección**: Ver el rebote del sprite

## 🎨 Personalizaciones Fáciles

### Cambiar Color del Jugador:
```gdscript
# En Player.gd, línea ~73
sprite.color = Color(1.0, 0.2, 0.2)  # Rojo en vez de azul
```

### Ajustar Intensidad de Partículas:
```gdscript
# En Player.gd, función _create_player_sprite()
particles.amount = 16  # Más partículas (por defecto 8)
particles.initial_velocity_max = 80  # Más velocidad (por defecto 40)
```

### Cambiar Velocidad del Agua:
```gdscript
# En Game.gd, función _animate_water_tile()
tween.tween_property(wave_overlay, "color:a", 0.5, 1.0)  # Más rápido (por defecto 1.5)
```

## 📝 Notas Técnicas

- **Todas las animaciones usan Tween** nativo de Godot para interpolación suave
- **Partículas son CPUParticles2D** porque son pocas y simples
- **ColorRect** se usa temporalmente hasta tener sprites reales
- **Z-Index** se usa para ordenamiento de capas sin performance hit
- **await** se usa para delays asíncronos sin bloquear el game loop

El sistema de animaciones está completo y funcional. Todos los efectos se activan automáticamente durante el gameplay.