extends CharacterBody3D
class_name Player3D

## Entidad del jugador en 3D usando primitivas procedurales
## Version 3D del sistema de personajes

# Stats del jugador
var hp: int = GameConfig.PlayerConfig.STARTING_HP
var max_hp: int = GameConfig.PlayerConfig.STARTING_HP
var mana: int = GameConfig.PlayerConfig.STARTING_MANA
var max_mana: int = GameConfig.PlayerConfig.STARTING_MANA
var level: int = GameConfig.LevelConfig.STARTING_LEVEL
var experience: int = GameConfig.LevelConfig.STARTING_EXP
var gold: int = 0

# Posición en la grilla
var grid_x: int = GameConfig.PlayerConfig.STARTING_X
var grid_y: int = GameConfig.PlayerConfig.STARTING_Y

# Estado del jugador
var is_alive: bool = true
var is_moving: bool = false
var can_move: bool = true
var last_move_time: float = 0.0

# Dirección actual (0=sur, 1=norte, 2=este, 3=oeste)
var heading: int = 0

# Apariencia del personaje
var character_name: String = ""
var character_class: String = ""
var race: String = ""
var appearance: Dictionary = {}

# Materiales para personalización
var tunic_material: StandardMaterial3D
var skin_material: StandardMaterial3D

# Señales (mismas que Player 2D)
signal hp_changed(new_hp: int, max_hp: int)
signal mana_changed(new_mana: int, max_mana: int)
signal level_up(new_level: int)

func _ready() -> void:
	# Crear modelo 3D del personaje
	_create_3d_model()
	
	# Posicionar en el mundo
	# Si no hay GameState, posicionar en origen (para escenas de prueba)
	var game_state = get_node_or_null("/root/GameState")
	if game_state:
		position = Vector3(
			grid_x * GameConfig.TILE_SIZE,
			0,
			grid_y * GameConfig.TILE_SIZE
		)
		print("✅ Player 3D inicializado en grid (%d, %d)" % [grid_x, grid_y])
	else:
		position = Vector3.ZERO
		print("✅ Player 3D inicializado en posición de prueba (0, 0, 0)")

func _create_3d_model() -> void:
	# Obtener datos del personaje
	var game_state = get_node_or_null("/root/GameState")
	var tunic_color = Color(0.2, 0.5, 1.0)
	var skin_color = Color(1.0, 0.87, 0.73)
	var character_race = race
	
	# Leer desde pending_character_data si existe
	if game_state and not game_state.pending_character_data.is_empty():
		var pending = game_state.pending_character_data
		tunic_color = pending.get("tunic_color", tunic_color)
		skin_color = pending.get("skin_color", skin_color)
		character_race = str(pending.get("race", race))
	
	# Crear materiales
	tunic_material = StandardMaterial3D.new()
	tunic_material.albedo_color = tunic_color
	tunic_material.metallic = 0.2
	tunic_material.roughness = 0.8
	
	skin_material = StandardMaterial3D.new()
	skin_material.albedo_color = skin_color
	skin_material.roughness = 0.9
	
	# Calcular proporciones según raza
	var proportions = _get_race_proportions(character_race)
	
	# Escala global para hacer el modelo más visible
	var scale_factor = 3.0
	
	# CUERPO (túnica) - Box (MÁS GRANDE)
	var body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = BoxMesh.new()
	body.mesh.size = Vector3(
		0.4 * proportions.width * scale_factor,
		0.6 * proportions.height * scale_factor,
		0.3 * scale_factor
	)
	body.position = Vector3(0, 0.3 * proportions.height * scale_factor, 0)
	body.material_override = tunic_material
	add_child(body)
	
	print("🔍 DEBUG: Body creado - Tamaño: %v, Posición: %v" % [body.mesh.size, body.position])
	
	# CABEZA - Sphere (MÁS GRANDE)
	var head = MeshInstance3D.new()
	head.name = "Head"
	head.mesh = SphereMesh.new()
	head.mesh.radial_segments = 8
	head.mesh.rings = 6
	head.mesh.radius = 0.15 * proportions.head_size * scale_factor
	head.mesh.height = 0.3 * proportions.head_size * scale_factor
	head.position = Vector3(0, (0.6 * proportions.height + 0.15) * scale_factor, 0)
	head.material_override = skin_material
	add_child(head)
	
	print("🔍 DEBUG: Head creado - Radio: %.2f, Posición: %v" % [head.mesh.radius, head.position])
	
	# BRAZOS (2 cilindros)
	for side in [-1, 1]:  # Izquierdo y derecho
		var arm = MeshInstance3D.new()
		arm.name = "Arm_%s" % ("L" if side == -1 else "R")
		arm.mesh = CylinderMesh.new()
		arm.mesh.top_radius = 0.06 * scale_factor
		arm.mesh.bottom_radius = 0.08 * scale_factor
		arm.mesh.height = 0.4 * proportions.height * scale_factor
		arm.mesh.radial_segments = 6
		arm.position = Vector3(
			side * (0.25 * proportions.width * scale_factor),
			0.25 * proportions.height * scale_factor,
			0
		)
		arm.material_override = tunic_material
		body.add_child(arm)
	
	# PIERNAS (2 cilindros)
	for side in [-1, 1]:
		var leg = MeshInstance3D.new()
		leg.name = "Leg_%s" % ("L" if side == -1 else "R")
		leg.mesh = CylinderMesh.new()
		leg.mesh.top_radius = 0.08 * scale_factor
		leg.mesh.bottom_radius = 0.09 * scale_factor
		leg.mesh.height = 0.4 * proportions.height * scale_factor
		leg.mesh.radial_segments = 6
		leg.position = Vector3(
			side * 0.1 * scale_factor,
			-0.5 * proportions.height * scale_factor,
			0
		)
		leg.material_override = tunic_material.duplicate()
		leg.material_override.albedo_color = tunic_color.darkened(0.2)
		body.add_child(leg)
	
	# OJOS (2 esferas pequeñas)
	for side in [-1, 1]:
		var eye = MeshInstance3D.new()
		eye.name = "Eye_%s" % ("L" if side == -1 else "R")
		eye.mesh = SphereMesh.new()
		eye.mesh.radius = 0.03 * scale_factor
		eye.mesh.height = 0.06 * scale_factor
		eye.mesh.radial_segments = 4
		eye.mesh.rings = 3
		eye.position = Vector3(side * 0.06 * scale_factor, 0.02 * scale_factor, 0.12 * scale_factor)
		
		var eye_material = StandardMaterial3D.new()
		eye_material.albedo_color = Color.BLACK
		eye.material_override = eye_material
		head.add_child(eye)
	
	# LUZ DIRECCIONAL en el personaje
	var light = OmniLight3D.new()
	light.name = "CharacterLight"
	light.light_energy = 0.5
	light.omni_range = 10.0 * scale_factor
	light.position = Vector3(0, 1.0 * scale_factor, 0)
	add_child(light)
	
	print("✅ Componentes 3D creados: Body, Head, 2 Arms, 2 Legs, 2 Eyes, Light")
	
	print("🎨 Modelo 3D creado - Raza: %s, Proporciones: height=%.1f, width=%.1f" % [character_race, proportions.height, proportions.width])

# Calcula proporciones según la raza
func _get_race_proportions(character_race: String) -> Dictionary:
	var race_str = str(character_race) if character_race != null else "human"
	
	match race_str:
		"dwarf", "2":
			return {
				"height": 0.7,   # Más bajo
				"width": 1.3,    # Más ancho
				"head_size": 1.1 # Cabeza proporcionalmente más grande
			}
		"elf", "creature", "3":
			return {
				"height": 1.2,   # Más alto
				"width": 0.8,    # Más delgado
				"head_size": 0.95 # Cabeza proporcionalmente más pequeña
			}
		_:  # human, "1"
			return {
				"height": 1.0,
				"width": 1.0,
				"head_size": 1.0
			}

# Actualizar colores del modelo
func set_appearance_colors(tunic_color: Color, skin_color: Color) -> void:
	if tunic_material:
		tunic_material.albedo_color = tunic_color
		print("🎨 Color de túnica 3D aplicado: %s" % tunic_color.to_html())
	
	if skin_material:
		skin_material.albedo_color = skin_color
		print("🎨 Color de piel 3D aplicado: %s" % skin_color.to_html())

func _physics_process(delta: float) -> void:
	if not is_alive:
		return
	
	if can_move and not is_moving:
		_handle_movement_input()

func _handle_movement_input() -> void:
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - last_move_time < GameConfig.PlayerConfig.MOVE_DELAY:
		return
	
	var move_x = 0
	var move_z = 0
	var new_heading = heading
	
	if Input.is_action_pressed("move_up"):
		move_z = -1
		new_heading = 1
	elif Input.is_action_pressed("move_down"):
		move_z = 1
		new_heading = 0
	elif Input.is_action_pressed("move_left"):
		move_x = -1
		new_heading = 3
	elif Input.is_action_pressed("move_right"):
		move_x = 1
		new_heading = 2
	
	if move_x != 0 or move_z != 0:
		heading = new_heading
		_try_move(move_x, move_z)
		last_move_time = current_time

func _try_move(dx: int, dz: int) -> bool:
	var new_x = grid_x + dx
	var new_y = grid_y + dz
	
	var game_state = get_node("/root/GameState")
	if not game_state or not game_state.is_walkable(new_x, new_y):
		return false
	
	grid_x = new_x
	grid_y = new_y
	
	# Rotar personaje según dirección
	_update_rotation()
	
	# Animar movimiento
	var target_pos = Vector3(
		grid_x * GameConfig.TILE_SIZE,
		0,
		grid_y * GameConfig.TILE_SIZE
	)
	
	var tween = create_tween()
	tween.tween_property(self, "position", target_pos, GameConfig.PlayerConfig.MOVE_DELAY)
	
	is_moving = true
	tween.finished.connect(func(): is_moving = false)
	
	return true

func _update_rotation() -> void:
	var target_rotation = Vector3.ZERO
	
	match heading:
		0:  # Sur
			target_rotation.y = 0
		1:  # Norte
			target_rotation.y = PI
		2:  # Este
			target_rotation.y = -PI / 2
		3:  # Oeste
			target_rotation.y = PI / 2
	
	var tween = create_tween()
	tween.tween_property(self, "rotation", target_rotation, 0.1)

# Funciones de stats (mantener compatibilidad)
func take_damage(damage: int, attacker_name: String = "") -> void:
	hp -= damage
	hp = max(0, hp)
	hp_changed.emit(hp, max_hp)
	
	if hp <= 0:
		is_alive = false

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)

func add_experience(exp: int) -> void:
	experience += exp
	
	var exp_needed = int(GameConfig.LevelConfig.BASE_EXP_TO_LEVEL * pow(GameConfig.LevelConfig.EXP_MULTIPLIER, level - 1))
	if experience >= exp_needed:
		level += 1
		level_up.emit(level)