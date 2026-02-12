# Sistema de Modelos 3D Procedurales

## Descripción

Este sistema crea personajes 3D usando primitivas de Godot (cubos, cilindros, esferas) con materiales personalizables. Es un estilo low-poly/voxel simple pero efectivo.

## Componentes del Modelo 3D

### Estructura del Personaje:

1. **Cuerpo (Body)**: BoxMesh - Túnica/torso principal
2. **Cabeza (Head)**: SphereMesh - Con material de piel
3. **Brazos (Arms)**: 2x CylinderMesh - A los lados del cuerpo
4. **Piernas (Legs)**: 2x CylinderMesh - Debajo del cuerpo
5. **Ojos (Eyes)**: 2x SphereMesh pequeñas - En la cabeza

### Proporciones por Raza:

**Enano (Dwarf)**:
- Altura: 70%
- Ancho: 130%
- Cabeza: 110% (proporcionalmente más grande)
- Aspecto: Robusto y compacto

**Elfo (Elf)**:
- Altura: 120%
- Ancho: 80%
- Cabeza: 95% (proporcionalmente más pequeña)
- Aspecto: Esbelto y elegante

**Humano (Human)**:
- Altura: 100%
- Ancho: 100%
- Cabeza: 100%
- Aspecto: Equilibrado

## Cómo Migrar de 2D a 3D

### Paso 1: Cambiar Tipo de Escena

Modifica `scenes/Main.tscn` para usar Node3D en lugar de Node2D:

```gdscript
# En Game.gd cambiar:
extends Node2D  →  extends Node3D
```

### Paso 2: Configurar Cámara 3D

Reemplazar Camera2D con Camera3D:

```gdscript
func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	
	# Vista isométrica
	camera.position = Vector3(20, 30, 20)
	camera.rotation_degrees = Vector3(-45, 45, 0)
	
	# O vista top-down
	# camera.position = Vector3(grid_x * TILE_SIZE, 15, grid_y * TILE_SIZE + 10)
	# camera.rotation_degrees = Vector3(-60, 0, 0)
	
	add_child(camera)
```

### Paso 3: Usar Player3D en lugar de Player

En `GameState.gd`:

```gdscript
func create_player() -> void:
	if player:
		player.queue_free()
	
	# Cargar Player3D en lugar de Player
	var Player3DScript = load("res://scripts/entities/Player3D.gd")
	player = Player3DScript.new()
	player.name = "Player"
	add_child(player)
	
	print("✅ Player 3D creado")
```

### Paso 4: Renderizar Mapa en 3D

Modificar `_render_map()` en Game.gd para crear MeshInstance3D en lugar de ColorRect:

```gdscript
func _render_map_3d() -> void:
	for y in range(game_state.map.size()):
		for x in range(game_state.map[y].size()):
			var tile_type = game_state.map[y][x]
			
			var tile = MeshInstance3D.new()
			tile.name = "Tile_%d_%d" % [x, y]
			tile.mesh = BoxMesh.new()
			tile.mesh.size = Vector3(TILE_SIZE, 0.1, TILE_SIZE)
			
			tile.position = Vector3(
				x * TILE_SIZE,
				0,
				y * TILE_SIZE
			)
			
			var material = StandardMaterial3D.new()
			material.albedo_color = _get_tile_color_for_type(tile_type)
			tile.material_override = material
			
			add_child(tile)
```

## Ventajas del Sistema 3D

✅ **Personalización de colores** con materiales
✅ **Diferentes proporciones por raza** claramente visibles
✅ **Iluminación dinámica** con luces 3D
✅ **Rotación suave** del personaje al cambiar dirección
✅ **Profundidad visual** automática
✅ **Escalable** - fácil añadir más detalles

## Desventajas

⚠️ **Mayor complejidad** que sprites 2D
⚠️ **Rendimiento** - más pesado que 2D
⚠️ **Requiere reescritura** de sistema de renderizado
⚠️ **Cámara 3D** necesita configuración cuidadosa

## Alternativa Híbrida: Billboards 3D

Puedes mantener sprites 2D pero en un mundo 3D usando Sprite3D:

```gdscript
var sprite_3d = Sprite3D.new()
sprite_3d.texture = load("res://resources/character.png")
sprite_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
sprite_3d.modulate = tunic_color  # Tinting del sprite
```

## Mejoras Futuras

1. **Animaciones**: Animar brazos y piernas al caminar
2. **Equipamiento**: Añadir meshes para armas, escudos, cascos
3. **Partículas 3D**: Efectos de habilidades en 3D
4. **Sombras dinámicas**: Configurar DirectionalLight3D
5. **LOD**: Diferentes niveles de detalle según distancia

## Implementación Completa

Para implementar completamente el sistema 3D necesitas:

1. Cambiar el proyecto a 3D en `project.godot`
2. Reemplazar Player con Player3D
3. Convertir el sistema de renderizado de mapa a 3D
4. Configurar iluminación global
5. Ajustar la cámara para vista isométrica o top-down

## Testing

Para probar el modelo 3D rápidamente, crea una escena de prueba:

```gdscript
# test_3d_character.gd
extends Node3D

func _ready():
	# Crear player 3D
	var player = Player3D.new()
	player.race = "dwarf"
	add_child(player)
	
	# Configurar cámara de prueba
	var camera = Camera3D.new()
	camera.position = Vector3(2, 3, 5)
	camera.look_at(Vector3.ZERO)
	add_child(camera)
	
	# Luz
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 45, 0)
	add_child(light)
```

## Notas Importantes

- El sistema 3D actual (`Player3D.gd`) ya está creado y listo
- Los colores se aplican mediante materiales StandardMaterial3D
- Las proporciones raciales son muy visibles en 3D
- Necesitas decidir si hacer migración completa o híbrida

## Próximos Pasos Recomendados

1. Probar Player3D en una escena de prueba aislada
2. Si te gusta, migrar Main.tscn a 3D
3. Actualizar sistema de renderizado del mapa
4. Ajustar cámara y luces
5. Mantener la lógica de juego existente (ya es compatible)