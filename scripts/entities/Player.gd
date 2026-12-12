extends CharacterBody2D
class_name Player

## Entidad del jugador principal
## Portado desde calima-online-client/js/entities/Player.js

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
var is_ghost: bool = false
var is_moving: bool = false
var _move_tween: Tween = null  # tween del paso en curso (se cancela al teletransportar)
var can_move: bool = true
var last_move_time: float = 0.0

# Dirección actual (0=sur, 1=norte, 2=este, 3=oeste)
var heading: int = 0

# Apariencia del personaje
var character_name: String = ""
var character_class: String = ""
var race: String = ""
var appearance: Dictionary = {}

# Combate
var last_attack_time: float = 0.0
var target_enemy = null
var target_player = null
var criminal_points: int = 0

# Inventario
var inventory: Array = []  # [{slot, itemId, quantity}] (ver ItemSystem)
var equipment: Dictionary = {}  # {weapon, shield, helmet, armor} -> itemId
var spells: Array = []  # [{spellId, slot}]
## Barca y Carpintería (scripts/systems/Boat.gd)
var has_boat: bool = false
## Embarcación en la que va montado ("" = a pie). Se monta equipándola al borde del agua.
var boat_equipped: String = ""
var carpentry: int = 1
## Resto de skills guardadas en el servidor (profesiones del web): se conservan y se reenvían
var skills: Dictionary = {}
var carpentry_exp: int = 0
var _boat_back: Node2D = null
var _boat_front: Node2D = null

# Meditación
var is_meditating: bool = false

# Señales
signal hp_changed(new_hp: int, max_hp: int)
signal mana_changed(new_mana: int, max_mana: int)
signal experience_changed(new_exp: int, level: int)
signal gold_changed(new_gold: int)
signal level_up(new_level: int)
signal died()
signal resurrected()
signal moved(x: int, y: int)
## Se intentó salir por el borde del mapa (para transiciones a mapas adyacentes)
signal map_edge_reached(dx: int, dy: int)
## Se ha abierto una puerta al empujarla (para redibujar el mapa)
signal door_opened(x: int, y: int)

func _ready() -> void:
	# Configurar el nodo
	z_index = 10  # Jugador siempre encima de otros elementos
	
	# Crear sprite visual para el jugador
	_create_player_sprite()
	
	# Sincronizar posición en pantalla con posición en grilla
	position = Vector2(grid_x * GameConfig.TILE_SIZE, grid_y * GameConfig.TILE_SIZE)
	
	print("✅ Player inicializado en grid (%d, %d)" % [grid_x, grid_y])

func _create_player_sprite() -> void:
	# Obtener colores del personaje - primero intentar desde pending_character_data
	var game_state = get_node_or_null("/root/GameState")
	var tunic_color = Color(0.2, 0.5, 1.0)  # Azul por defecto
	var skin_color = Color(1.0, 0.87, 0.73)  # Piel clara por defecto
	
	# Obtener raza del personaje
	var character_race = race
	if game_state and not game_state.pending_character_data.is_empty():
		character_race = game_state.pending_character_data.get("race", race)
	
	# Prioridad 1: Colores desde pending_character_data (del servidor)
	if game_state and not game_state.pending_character_data.is_empty():
		var pending = game_state.pending_character_data
		if pending.has("tunic_color"):
			tunic_color = pending.tunic_color
			print("🎨 DEBUG: Túnica desde pending_character_data: %s" % tunic_color.to_html())
		if pending.has("skin_color"):
			skin_color = pending.skin_color
			print("🎨 DEBUG: Piel desde pending_character_data: %s" % skin_color.to_html())
	# Prioridad 2: Colores desde appearance local
	elif appearance.has("tunic_color"):
		var tunic_color_data = CharacterCustomization.get_tunic_color(appearance.tunic_color)
		tunic_color = Color(tunic_color_data.hex)
		var skin_color_data = CharacterCustomization.get_skin_color(appearance.skin_color if appearance.has("skin_color") else "light")
		skin_color = Color(skin_color_data.hex)
	
	# Calcular dimensiones del sprite según la raza
	var sprite_size = _get_race_sprite_size(character_race)
	var sprite_offset = _get_race_sprite_offset(character_race, sprite_size)
	
	print("🧬 DEBUG: Raza: %s, Tamaño: %v, Offset: %v" % [character_race, sprite_size, sprite_offset])
	
	# Sprite cuadrado simple (como antes pero con colores y tamaño según raza)
	var sprite = ColorRect.new()
	sprite.name = "PlayerSprite"
	sprite.size = sprite_size
	sprite.position = sprite_offset
	sprite.color = tunic_color  # Color de túnica
	add_child(sprite)
	
	# Sombra debajo
	var shadow = ColorRect.new()
	shadow.name = "Shadow"
	shadow.size = Vector2(GameConfig.TILE_SIZE - 8, 4)
	shadow.position = Vector2(4, GameConfig.TILE_SIZE - 6)
	shadow.color = Color(0, 0, 0, 0.3)
	shadow.z_index = -1
	add_child(shadow)
	
	# Sombra lateral derecha de la túnica (efecto 3D)
	var tunic_shadow = ColorRect.new()
	tunic_shadow.name = "TunicShadow"
	tunic_shadow.size = Vector2(4, sprite.size.y * 0.6)
	tunic_shadow.position = Vector2(sprite.size.x - 4, sprite.size.y * 0.4)
	tunic_shadow.color = tunic_color.darkened(0.4)
	sprite.add_child(tunic_shadow)
	
	# Sombra inferior de la túnica
	var bottom_shadow = ColorRect.new()
	bottom_shadow.name = "BottomShadow"
	bottom_shadow.size = Vector2(sprite.size.x, 4)
	bottom_shadow.position = Vector2(0, sprite.size.y - 4)
	bottom_shadow.color = tunic_color.darkened(0.5)
	sprite.add_child(bottom_shadow)
	
	# Reflejo/highlight en la túnica (parte superior izquierda)
	var tunic_highlight = ColorRect.new()
	tunic_highlight.name = "TunicHighlight"
	tunic_highlight.size = Vector2(6, sprite.size.y * 0.3)
	tunic_highlight.position = Vector2(2, sprite.size.y * 0.4)
	tunic_highlight.color = tunic_color.lightened(0.3)
	tunic_highlight.modulate.a = 0.4
	sprite.add_child(tunic_highlight)
	
	# Cabeza/cara con color de piel (AUMENTADA al 45%)
	var head = ColorRect.new()
	head.name = "Head"
	head.size = Vector2(sprite.size.x * 0.85, sprite.size.y * 0.45)  # Más grande
	head.position = Vector2(sprite.size.x * 0.075, sprite.size.y * 0.05)
	head.color = skin_color
	sprite.add_child(head)
	
	# Ojos que miran en la dirección
	var eyes_container = Node2D.new()
	eyes_container.name = "Eyes"
	head.add_child(eyes_container)
	
	# Ojo izquierdo
	var left_eye = ColorRect.new()
	left_eye.name = "LeftEye"
	left_eye.size = Vector2(2, 2)
	left_eye.position = Vector2(4, 4)
	left_eye.color = Color.BLACK
	eyes_container.add_child(left_eye)
	
	# Ojo derecho
	var right_eye = ColorRect.new()
	right_eye.name = "RightEye"
	right_eye.size = Vector2(2, 2)
	right_eye.position = Vector2(10, 4)
	right_eye.color = Color.BLACK
	eyes_container.add_child(right_eye)
	
	# Actualizar ojos según dirección
	_update_eyes_direction()
	
	# Sistema de partículas (estela al caminar)
	var particles = CPUParticles2D.new()
	particles.name = "WalkParticles"
	particles.emitting = false
	particles.amount = 8
	particles.lifetime = 0.5
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector2(0, 1)
	particles.spread = 45
	particles.gravity = Vector2(0, 200)
	particles.initial_velocity_min = 20
	particles.initial_velocity_max = 40
	particles.scale_amount_min = 2
	particles.scale_amount_max = 4
	particles.color = Color(0.8, 0.7, 0.5, 0.6)
	add_child(particles)
	
	print("🎨 Character: tunic=%s, skin=%s" % [appearance.get("tunic_color", "blue"), appearance.get("skin_color", "light")])

# Calcula el tamaño del sprite según la raza
func _get_race_sprite_size(character_race) -> Vector2:
	var base_size = GameConfig.TILE_SIZE - 4
	
	# Convertir a String si es necesario
	var race_str = str(character_race) if character_race != null else "human"
	
	match race_str:
		"dwarf", "2":  # dwarf o ID 2
			# Enano: MÁS ancho y MÁS bajo (60% altura, 140% ancho) - MUY NOTORIO
			return Vector2(base_size * 1.4, base_size * 0.6)
		"elf", "creature", "3":  # elf o ID 3
			# Elfo: MÁS alto y delgado (125% altura, 75% ancho) - MUY NOTORIO
			return Vector2(base_size * 0.75, base_size * 1.25)
		_:  # human, ID 1 o cualquier otra
			# Humano: Tamaño normal
			return Vector2(base_size, base_size)

# Calcula el offset del sprite para centrarlo según el tamaño
func _get_race_sprite_offset(character_race, sprite_size: Vector2) -> Vector2:
	var base_offset = Vector2(2, 2)
	
	# Convertir a String si es necesario
	var race_str = str(character_race) if character_race != null else "human"
	
	match race_str:
		"dwarf", "2":  # dwarf o ID 2
			# Enano: Centrar horizontalmente, bajar un poco verticalmente
			return Vector2(
				(GameConfig.TILE_SIZE - sprite_size.x) / 2,
				GameConfig.TILE_SIZE - sprite_size.y - 2
			)
		"elf", "creature", "3":  # elf o ID 3
			# Elfo: Centrar horizontalmente, un poco más arriba
			return Vector2(
				(GameConfig.TILE_SIZE - sprite_size.x) / 2,
				1
			)
		_:  # human o ID 1
			return base_offset

# Configura los colores de apariencia del personaje después de creado
func set_appearance_colors(tunic_color: Color, skin_color: Color) -> void:
	var sprite = get_node_or_null("PlayerSprite")
	if not sprite:
		print("⚠️ PlayerSprite no encontrado")
		return
	
	# Actualizar color de la túnica (sprite principal)
	sprite.color = tunic_color
	
	# Actualizar sombras de la túnica
	var tunic_shadow = sprite.get_node_or_null("TunicShadow")
	if tunic_shadow:
		tunic_shadow.color = tunic_color.darkened(0.4)
	
	var bottom_shadow = sprite.get_node_or_null("BottomShadow")
	if bottom_shadow:
		bottom_shadow.color = tunic_color.darkened(0.5)
	
	var tunic_highlight = sprite.get_node_or_null("TunicHighlight")
	if tunic_highlight:
		tunic_highlight.color = tunic_color.lightened(0.3)
	
	# Actualizar color de la piel (cabeza)
	var head = sprite.get_node_or_null("Head")
	if head:
		head.color = skin_color
	
	print("🎨 Colores aplicados - Túnica: %s, Piel: %s" % [tunic_color.to_html(), skin_color.to_html()])

func _update_direction_indicator() -> void:
	var sprite = get_node_or_null("PlayerSprite")
	if not sprite:
		return
	
	var indicator = sprite.get_node_or_null("DirectionIndicator")
	if not indicator:
		return
	
	# Actualizar posición del indicador según la dirección
	match heading:
		0:  # Sur
			indicator.position = Vector2(sprite.size.x / 2 - 2, sprite.size.y - 10)
			indicator.size = Vector2(4, 8)
		1:  # Norte
			indicator.position = Vector2(sprite.size.x / 2 - 2, 2)
			indicator.size = Vector2(4, 8)
		2:  # Este
			indicator.position = Vector2(sprite.size.x - 10, sprite.size.y / 2 - 2)
			indicator.size = Vector2(8, 4)
		3:  # Oeste
			indicator.position = Vector2(2, sprite.size.y / 2 - 2)
			indicator.size = Vector2(8, 4)

func _physics_process(delta: float) -> void:
	# Los fantasmas también caminan (tienen que llegar hasta un sacerdote)
	if not is_alive and not is_ghost:
		return
	
	# Control de movimiento
	if can_move and not is_moving:
		handle_movement_input()

func handle_movement_input() -> void:
	# Verificar cooldown de movimiento
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - last_move_time < GameConfig.PlayerConfig.MOVE_DELAY:
		return
	
	var move_x = 0
	var move_y = 0
	var new_heading = heading
	
	# Detectar input de movimiento
	if Input.is_action_pressed("move_up"):
		move_y = -1
		new_heading = 1  # Norte
	elif Input.is_action_pressed("move_down"):
		move_y = 1
		new_heading = 0  # Sur
	elif Input.is_action_pressed("move_left"):
		move_x = -1
		new_heading = 3  # Oeste
	elif Input.is_action_pressed("move_right"):
		move_x = 1
		new_heading = 2  # Este
	
	# Si hay movimiento
	if move_x != 0 or move_y != 0:
		var turned: bool = heading != new_heading
		heading = new_heading
		if not try_move(move_x, move_y) and turned:
			# Bloqueado (NPC, pared...): girar igualmente para poder hablar/atacar a quien está delante
			_update_eyes_direction()
			_update_lighting_direction()
		last_move_time = current_time

func try_move(dx: int, dy: int) -> bool:
	var new_x = grid_x + dx
	var new_y = grid_y + dy
	
	# Obtener GameState
	var game_state = get_node("/root/GameState")
	if not game_state:
		return false
	
	# Fuera de los límites: posible transición a un mapa adyacente
	var base: Array = game_state.map
	if not base.is_empty() and (new_y < 0 or new_y >= base.size() or new_x < 0 or new_x >= base[0].size()):
		map_edge_reached.emit(dx, dy)
		return false
	
	# Verificar si la posición es válida (el jugador puede cruzar puertas)
	# Montado en la barca solo se navega por el agua; a pie, solo tierra (Boat.can_enter)
	if not Boat.can_enter(self, game_state, new_x, new_y, game_state.is_walkable(new_x, new_y, true)):
		return false
	# Las puertas cerradas se abren al empujarlas
	if WorldMaps.open_door(game_state.map_layers, new_x, new_y):
		door_opened.emit(new_x, new_y)
	
	# Verificar colisión con enemigos
	if game_state.check_enemy_collision(new_x, new_y):
		return false
	
	# Verificar colisión con NPCs
	if game_state.check_npc_collision(new_x, new_y):
		return false
	
	# Verificar colisión con jugadores online
	if game_state.check_online_player_collision(new_x, new_y):
		return false
	
	# Movimiento válido - actualizar posición
	grid_x = new_x
	grid_y = new_y
	
	# Actualizar dirección de los ojos
	_update_eyes_direction()
	
	# Actualizar sombras y brillos según dirección
	_update_lighting_direction()
	
	# Emitir partículas de movimiento
	_emit_walk_particles()
	
	# Determinar si estamos en agua para splash
	var current_tile_type = _get_current_tile_type()
	if current_tile_type == GameConfig.TileType.WATER:
		_emit_splash_particles()
	update_boat()
	
	# Animar movimiento con pequeño rebote
	var target_pos = Vector2(grid_x * GameConfig.TILE_SIZE, grid_y * GameConfig.TILE_SIZE)
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	var tween = create_tween()
	_move_tween = tween
	tween.tween_property(self, "position", target_pos, GameConfig.PlayerConfig.MOVE_DELAY)
	
	# Añadir ligero rebote al sprite durante el movimiento
	_animate_walk_bounce()
	
	is_moving = true
	tween.finished.connect(func(): is_moving = false)
	
	moved.emit(grid_x, grid_y)
	return true

## Coloca al jugador en una casilla sin animación (posición autoritativa del servidor)
func set_grid_position(x: int, y: int) -> void:
	# Cancelar el paso animado en curso: si no, el tween seguiría moviendo al
	# jugador hacia la casilla anterior y aparecería deslizándose en diagonal
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = null
	grid_x = x
	grid_y = y
	position = Vector2(x * GameConfig.TILE_SIZE, y * GameConfig.TILE_SIZE)
	is_moving = false
	update_boat()

## En el agua se dibuja dentro de la barca (como RendererCore.js del web)
func update_boat() -> void:
	if not is_inside_tree():
		return
	var gs = get_node_or_null("/root/GameState")
	var sailing: bool = gs != null and not is_ghost and Boat.is_water(gs, grid_x, grid_y)
	if sailing and not is_instance_valid(_boat_back):
		_boat_back = BoatSprite.new()
		_boat_back.name = "BoatBack"
		add_child(_boat_back)
		_boat_front = BoatSprite.new()
		_boat_front.name = "BoatFront"
		_boat_front.front = true
		add_child(_boat_front)
	if is_instance_valid(_boat_back):
		_boat_back.visible = sailing
		_boat_front.visible = sailing

func _emit_walk_particles() -> void:
	var particles = get_node_or_null("WalkParticles")
	if particles:
		# Configurar dirección de partículas según heading
		match heading:
			0:  # Sur
				particles.direction = Vector2(0, -1)
			1:  # Norte
				particles.direction = Vector2(0, 1)
			2:  # Este
				particles.direction = Vector2(-1, 0)
			3:  # Oeste
				particles.direction = Vector2(1, 0)
		
		particles.restart()

func _emit_splash_particles() -> void:
	# Crear partículas de splash en agua
	var splash = CPUParticles2D.new()
	splash.emitting = true
	splash.amount = 12
	splash.lifetime = 0.6
	splash.one_shot = true
	splash.explosiveness = 0.8
	splash.spread = 180
	splash.gravity = Vector2(0, 300)
	splash.initial_velocity_min = 40
	splash.initial_velocity_max = 80
	splash.scale_amount_min = 2
	splash.scale_amount_max = 5
	splash.color = Color(0.3, 0.5, 0.9, 0.7)  # Azul agua
	add_child(splash)
	
	# Eliminar las partículas después de terminar
	await get_tree().create_timer(splash.lifetime).timeout
	splash.queue_free()

func _animate_walk_bounce() -> void:
	var sprite = get_node_or_null("PlayerSprite")
	if not sprite:
		return
	
	var original_pos = sprite.position
	var bounce_height = -3  # Píxeles hacia arriba
	
	var tween = create_tween()
	tween.tween_property(sprite, "position:y", original_pos.y + bounce_height, GameConfig.PlayerConfig.MOVE_DELAY * 0.5)
	tween.tween_property(sprite, "position:y", original_pos.y, GameConfig.PlayerConfig.MOVE_DELAY * 0.5)

# Funciones de combate
func attack_enemy(enemy) -> void:
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - last_attack_time < GameConfig.Combat.ATTACK_COOLDOWN:
		return
	
	# Calcular daño
	var damage = randi_range(
		GameConfig.PlayerConfig.BASE_DAMAGE_MIN + (level * GameConfig.PlayerConfig.DAMAGE_PER_LEVEL),
		GameConfig.PlayerConfig.BASE_DAMAGE_MAX + (level * GameConfig.PlayerConfig.DAMAGE_PER_LEVEL)
	)
	
	# Aplicar daño al enemigo
	if enemy.has_method("take_damage"):
		enemy.take_damage(damage)
	
	last_attack_time = current_time
	print("⚔️ Player ataca al enemigo causando %d de daño" % damage)

func take_damage(damage: int, attacker_name: String = "") -> void:
	if not is_alive or is_ghost:
		return
	
	# La armadura equipada absorbe parte del daño (siempre al menos 1)
	damage = max(1, damage - int(ItemSystem.armor_defense(self) / 3.0))
	hp -= damage
	hp = max(0, hp)
	
	hp_changed.emit(hp, max_hp)
	
	print("💔 Player recibe %d de daño (%d/%d HP)" % [damage, hp, max_hp])
	
	# Verificar muerte
	if hp <= 0:
		die(attacker_name)

func die(killer_name: String = "") -> void:
	is_alive = false
	is_ghost = true
	hp = 0
	modulate.a = 0.5  # aspecto de fantasma
	
	died.emit()
	
	if killer_name:
		print("💀 Player ha muerto a manos de %s" % killer_name)
	else:
		print("💀 Player ha muerto")

func resurrect() -> void:
	is_alive = true
	is_ghost = false
	modulate.a = 1.0
	hp = max_hp
	mana = max_mana
	
	resurrected.emit()
	hp_changed.emit(hp, max_hp)
	mana_changed.emit(mana, max_mana)
	
	print("⛪ Player ha resucitado")

# Funciones de stats
func add_experience(exp: int) -> void:
	experience += exp
	experience_changed.emit(experience, level)
	
	# Verificar level up
	check_level_up()

func check_level_up() -> void:
	var exp_needed = calculate_exp_needed(level)
	
	if experience >= exp_needed:
		level += 1
		experience -= exp_needed
		
		# Incrementar stats
		max_hp += GameConfig.LevelConfig.HP_GAIN_PER_LEVEL
		max_mana += GameConfig.LevelConfig.MANA_GAIN_PER_LEVEL
		hp = max_hp
		mana = max_mana
		
		level_up.emit(level)
		hp_changed.emit(hp, max_hp)
		mana_changed.emit(mana, max_mana)
		
		print("🎉 ¡LEVEL UP! Nivel %d" % level)

func calculate_exp_needed(current_level: int) -> int:
	return int(GameConfig.LevelConfig.BASE_EXP_TO_LEVEL * pow(GameConfig.LevelConfig.EXP_MULTIPLIER, current_level - 1))

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)
	print("💰 +%d oro (Total: %d)" % [amount, gold])

func consume_mana(amount: int) -> bool:
	if mana < amount:
		return false
	
	mana -= amount
	mana_changed.emit(mana, max_mana)
	return true

func restore_mana(amount: int) -> void:
	mana = min(mana + amount, max_mana)
	mana_changed.emit(mana, max_mana)

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)
	print("💚 +%d HP (%d/%d)" % [amount, hp, max_hp])

# Dirección del heading a vector
func heading_to_vector() -> Vector2:
	match heading:
		0:  # Sur
			return Vector2(0, 1)
		1:  # Norte
			return Vector2(0, -1)
		2:  # Este
			return Vector2(1, 0)
		3:  # Oeste
			return Vector2(-1, 0)
		_:
			return Vector2.ZERO

# Obtener estado criminal
func get_criminal_status() -> Dictionary:
	return {"name": Criminality.status_text(criminal_points), "color": Criminality.color(criminal_points)}

# Mostrar mensaje sobre el jugador (burbuja de texto)
func show_chat_bubble(text: String, duration: float = 3.0) -> void:
	# Eliminar burbuja anterior si existe
	var old_bubble = get_node_or_null("ChatBubble")
	if old_bubble:
		old_bubble.queue_free()
	
	# Crear nueva burbuja
	var bubble = PanelContainer.new()
	bubble.name = "ChatBubble"
	bubble.position = Vector2(-50, -40)  # Sobre la cabeza
	bubble.z_index = 20  # Encima de todo
	add_child(bubble)
	
	# Estilo de la burbuja
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.95)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color.BLACK
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	bubble.add_theme_stylebox_override("panel", style)
	
	# Texto del mensaje
	var label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color.BLACK)
	label.add_theme_font_size_override("font_size", 12)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(100, 0)
	bubble.add_child(label)
	
	# Animar aparición
	bubble.modulate.a = 0
	var tween = create_tween()
	tween.tween_property(bubble, "modulate:a", 1.0, 0.2)
	
	# Eliminar después de duración
	await get_tree().create_timer(duration).timeout
	if bubble and is_instance_valid(bubble):
		var fade_tween = create_tween()
		fade_tween.tween_property(bubble, "modulate:a", 0.0, 0.3)
		await fade_tween.finished
		bubble.queue_free()

# Obtener el tipo de tile actual
func _get_current_tile_type() -> int:
	var game_state = get_node("/root/GameState")
	if not game_state or game_state.map.is_empty():
		return -1
	
	if grid_y >= game_state.map.size() or grid_x >= game_state.map[grid_y].size():
		return -1
	
	return game_state.map[grid_y][grid_x]

# Actualizar dirección de los ojos según heading
func _update_eyes_direction() -> void:
	var sprite = get_node_or_null("PlayerSprite")
	if not sprite:
		return
	
	var head = sprite.get_node_or_null("Head")
	if not head:
		return
	
	var eyes = head.get_node_or_null("Eyes")
	if not eyes:
		return
	
	var left_eye = eyes.get_node_or_null("LeftEye")
	var right_eye = eyes.get_node_or_null("RightEye")
	
	if not left_eye or not right_eye:
		return
	
	# Mover ojos según dirección (CORREGIDO - siempre vuelven a visible)
	match heading:
		0:  # Sur (abajo) - Mirando al frente
			left_eye.visible = true
			right_eye.visible = true
			left_eye.position = Vector2(4, 6)
			right_eye.position = Vector2(10, 6)
		1:  # Norte (arriba) - Ojos arriba (parte trasera de la cabeza)
			left_eye.visible = true
			right_eye.visible = true
			left_eye.position = Vector2(4, 0)  # Lo más arriba posible
			right_eye.position = Vector2(10, 0)  # Lo más arriba posible
		2:  # Este (derecha) - Ojos MÁS a la derecha
			left_eye.visible = true
			right_eye.visible = true
			left_eye.position = Vector2(8, 4)
			right_eye.position = Vector2(14, 4)
		3:  # Oeste (izquierda) - Ojos a la izquierda
			left_eye.visible = true
			right_eye.visible = true
			left_eye.position = Vector2(0, 4)
			right_eye.position = Vector2(6, 4)

# Actualizar iluminación (sombras y brillos) según dirección
func _update_lighting_direction() -> void:
	var sprite = get_node_or_null("PlayerSprite")
	if not sprite:
		return
	
	var tunic_shadow = sprite.get_node_or_null("TunicShadow")
	var tunic_highlight = sprite.get_node_or_null("TunicHighlight")
	var head = sprite.get_node_or_null("Head")
	
	if not tunic_shadow or not tunic_highlight or not head:
		return
	
	# Ajustar sombras y brillos según dirección (CORREGIDO)
	match heading:
		0:  # Sur (abajo) - Frente
			# Sombra a la derecha
			tunic_shadow.size = Vector2(4, sprite.size.y * 0.6)
			tunic_shadow.position = Vector2(sprite.size.x - 4, sprite.size.y * 0.4)
			# Brillo a la izquierda
			tunic_highlight.size = Vector2(6, sprite.size.y * 0.3)
			tunic_highlight.position = Vector2(0, sprite.size.y * 0.4)
			# Cara visible normal
			head.visible = true
			head.size = Vector2(sprite.size.x * 0.85, sprite.size.y * 0.45)  # Tamaño normal
			head.position = Vector2(sprite.size.x * 0.075, sprite.size.y * 0.05)
		1:  # Norte (arriba) - Espalda (más oscuro, cabeza arriba)
			# Más sombra en la espalda
			tunic_shadow.size = Vector2(sprite.size.x, sprite.size.y * 0.7)
			tunic_shadow.position = Vector2(0, sprite.size.y * 0.3)
			# Sin brillo (espalda oscura)
			tunic_highlight.size = Vector2(0, 0)
			# Mostrar cabeza arriba (mismo ancho que otras direcciones)
			head.visible = true
			head.size = Vector2(sprite.size.x * 0.85, sprite.size.y * 0.3)  # Mismo ancho, altura 30%
			head.position = Vector2(sprite.size.x * 0.075, 0)  # Pegada arriba
		2:  # Este (derecha) - Luz desde derecha (INTERCAMBIADO)
			# Sombra a la izquierda
			tunic_shadow.size = Vector2(sprite.size.x * 0.4, sprite.size.y * 0.5)
			tunic_shadow.position = Vector2(0, sprite.size.y * 0.45)
			# Brillo a la derecha
			tunic_highlight.size = Vector2(sprite.size.x * 0.3, sprite.size.y * 0.5)
			tunic_highlight.position = Vector2(sprite.size.x * 0.7, sprite.size.y * 0.45)
			# Cara visible normal
			head.visible = true
			head.size = Vector2(sprite.size.x * 0.85, sprite.size.y * 0.45)
			head.position = Vector2(sprite.size.x * 0.075, sprite.size.y * 0.05)
		3:  # Oeste (izquierda) - Luz desde izquierda (INTERCAMBIADO)
			# Sombra a la derecha
			tunic_shadow.size = Vector2(sprite.size.x * 0.4, sprite.size.y * 0.5)
			tunic_shadow.position = Vector2(sprite.size.x * 0.6, sprite.size.y * 0.45)
			# Brillo a la izquierda
			tunic_highlight.size = Vector2(sprite.size.x * 0.3, sprite.size.y * 0.5)
			tunic_highlight.position = Vector2(0, sprite.size.y * 0.45)
			# Cara visible normal
			head.visible = true
			head.size = Vector2(sprite.size.x * 0.85, sprite.size.y * 0.45)
			head.position = Vector2(sprite.size.x * 0.075, sprite.size.y * 0.05)
