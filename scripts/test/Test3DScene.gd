extends Node3D

## Escena de prueba para visualizar el modelo 3D del personaje

func _ready() -> void:
	print("🧪 Iniciando escena de prueba 3D...")
	
	# Crear cubo de referencia grande en el origen
	var reference_cube = MeshInstance3D.new()
	reference_cube.name = "ReferenceCube"
	reference_cube.mesh = BoxMesh.new()
	reference_cube.mesh.size = Vector3(0.5, 0.5, 0.5)
	
	var ref_material = StandardMaterial3D.new()
	ref_material.albedo_color = Color(1, 0, 0)  # Rojo brillante
	reference_cube.material_override = ref_material
	add_child(reference_cube)
	print("🟥 Cubo de referencia creado en (0, 0, 0)")
	
	# Crear piso visible
	var floor_mesh = MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(10, 10)
	floor_mesh.position = Vector3(0, -0.1, 0)
	
	var floor_material = StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.3, 0.6, 0.3)  # Verde
	floor_mesh.material_override = floor_material
	add_child(floor_mesh)
	print("🟩 Piso creado")
	
	# Crear personaje 3D manualmente (sin dependencias)
	var character = Node3D.new()
	character.name = "Character"
	character.position = Vector3(2, 0, 0)
	add_child(character)
	
	# Materiales
	var tunic_mat = StandardMaterial3D.new()
	tunic_mat.albedo_color = Color(0.2, 0.5, 1.0)  # Azul
	
	var skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(1.0, 0.87, 0.73)  # Beige
	
	# CUERPO (caja azul)
	var body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = BoxMesh.new()
	body.mesh.size = Vector3(1.2, 1.8, 0.9)
	body.position = Vector3(0, 0.9, 0)
	body.material_override = tunic_mat
	character.add_child(body)
	
	# CABEZA (esfera beige)
	var head = MeshInstance3D.new()
	head.name = "Head"
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.45
	head.mesh.height = 0.9
	head.position = Vector3(0, 2.25, 0)
	head.material_override = skin_mat
	character.add_child(head)
	
	# OJOS (puntos negros)
	for side in [-1, 1]:
		var eye = MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.mesh.radius = 0.09
		eye.position = Vector3(side * 0.18, 0.06, 0.36)
		var eye_mat = StandardMaterial3D.new()
		eye_mat.albedo_color = Color.BLACK
		eye.material_override = eye_mat
		head.add_child(eye)
	
	print("👤 Personaje HUMANO creado en (2, 0, 0)")
	
	# Crear ENANO (más bajo y ancho)
	_create_character(Vector3(-2, 0, 0), Color(0.8, 0.2, 0.2), "dwarf")
	
	# Crear ELFO (más alto y delgado)
	_create_character(Vector3(0, 0, -2), Color(0.2, 0.8, 0.2), "elf")
	
	print("✅ Escena de prueba lista - Deberías ver:")
	print("   🟥 Cubo ROJO en el centro (0,0,0)")
	print("   👤 HUMANO AZUL a la derecha (2,0,0)")
	print("   🧔 ENANO ROJO a la izquierda (-2,0,0) - más bajo y ancho")
	print("   🧝 ELFO VERDE atrás (0,0,-2) - más alto y delgado")

func _create_character(pos: Vector3, tunic_color: Color, race: String) -> void:
	# Proporciones por raza
	var props = {
		"dwarf": {"height": 0.6, "width": 1.5, "head": 1.2},
		"elf": {"height": 1.3, "width": 0.7, "head": 0.9},
		"human": {"height": 1.0, "width": 1.0, "head": 1.0}
	}
	var p = props.get(race, props.human)
	
	var character = Node3D.new()
	character.name = "Character_%s" % race
	character.position = pos
	add_child(character)
	
	var tunic_mat = StandardMaterial3D.new()
	tunic_mat.albedo_color = tunic_color
	
	var skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(1.0, 0.87, 0.73)
	
	# Cuerpo
	var body = MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	body.mesh.size = Vector3(1.2 * p.width, 1.8 * p.height, 0.9)
	body.position = Vector3(0, 0.9 * p.height, 0)
	body.material_override = tunic_mat
	character.add_child(body)
	
	# Cabeza
	var head = MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.45 * p.head
	head.mesh.height = 0.9 * p.head
	head.position = Vector3(0, 2.25 * p.height, 0)
	head.material_override = skin_mat
	character.add_child(head)
	
	# Ojos
	for side in [-1, 1]:
		var eye = MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.mesh.radius = 0.09 * p.head
		eye.position = Vector3(side * 0.18 * p.head, 0.06, 0.36 * p.head)
		var eye_mat = StandardMaterial3D.new()
		eye_mat.albedo_color = Color.BLACK
		eye.material_override = eye_mat
		head.add_child(eye)
	
	print("✨ Personaje %s creado en %v" % [race.to_upper(), pos])
