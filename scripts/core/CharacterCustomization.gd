extends Node
class_name CharacterCustomization

## Sistema de personalización de personajes
## Define razas, clases, colores y opciones de apariencia

# Razas disponibles
const RACES = {
	"HUMAN": {
		"id": "human",
		"name": "Humano",
		"icon": "👤",
		"description": "Raza versátil y equilibrada"
	},
	"DWARF": {
		"id": "dwarf",
		"name": "Enano",
		"icon": "🧔",
		"description": "Resistentes y expertos en minería"
	},
	"CREATURE": {
		"id": "creature",
		"name": "Criatura",
		"icon": "👹",
		"description": "Seres extraños, ágiles y sabios en la magia"
	}
}

# Clases/Profesiones disponibles
const CLASSES = {
	"WARRIOR": {
		"id": "warrior",
		"name": "Guerrero",
		"icon": "⚔️",
		"description": "Experto en combate cuerpo a cuerpo"
	},
	"MAGE": {
		"id": "mage",
		"name": "Mago",
		"icon": "🔮",
		"description": "Maestro de las artes arcanas"
	},
	"ARCHER": {
		"id": "archer",
		"name": "Arquero",
		"icon": "🏹",
		"description": "Experto en combate a distancia"
	},
	"CLERIC": {
		"id": "cleric",
		"name": "Clérigo",
		"icon": "✨",
		"description": "Sanador y protector del equipo"
	},
	"THIEF": {
		"id": "thief",
		"name": "Ladrón",
		"icon": "🗡️",
		"description": "Ágil y furtivo, experto en sigilo"
	}
}

# Colores de túnica
const TUNIC_COLORS = {
	"RED": {"id": "red", "name": "Rojo", "hex": "#DC2626"},
	"BLUE": {"id": "blue", "name": "Azul", "hex": "#2563EB"},
	"GREEN": {"id": "green", "name": "Verde", "hex": "#16A34A"},
	"YELLOW": {"id": "yellow", "name": "Amarillo", "hex": "#CA8A04"},
	"PURPLE": {"id": "purple", "name": "Púrpura", "hex": "#9333EA"},
	"ORANGE": {"id": "orange", "name": "Naranja", "hex": "#EA580C"},
	"PINK": {"id": "pink", "name": "Rosa", "hex": "#EC4899"},
	"BROWN": {"id": "brown", "name": "Café", "hex": "#92400E"},
	"BLACK": {"id": "black", "name": "Negro", "hex": "#1F2937"},
	"WHITE": {"id": "white", "name": "Blanco", "hex": "#F3F4F6"}
}

# Colores de piel
const SKIN_COLORS = {
	"LIGHT": {"id": "light", "name": "Clara", "hex": "#FFDAB9"},
	"MEDIUM": {"id": "medium", "name": "Media", "hex": "#DEB887"},
	"TAN": {"id": "tan", "name": "Bronceada", "hex": "#D2B48C"},
	"DARK": {"id": "dark", "name": "Oscura", "hex": "#8B4513"},
	"GRAY": {"id": "gray", "name": "Gris", "hex": "#808080"},
	"GREEN": {"id": "green", "name": "Verde", "hex": "#90EE90"}
}

# Colores de cabello
const HAIR_COLORS = {
	"BLACK": {"id": "black", "name": "Negro", "hex": "#1A1A1A"},
	"BROWN": {"id": "brown", "name": "Castaño", "hex": "#654321"},
	"BLONDE": {"id": "blonde", "name": "Rubio", "hex": "#F0E68C"},
	"RED": {"id": "red", "name": "Pelirrojo", "hex": "#CD5C5C"},
	"WHITE": {"id": "white", "name": "Blanco", "hex": "#FFFFFF"},
	"GRAY": {"id": "gray", "name": "Gris", "hex": "#808080"},
	"BLUE": {"id": "blue", "name": "Azul", "hex": "#4169E1"},
	"GREEN": {"id": "green", "name": "Verde", "hex": "#32CD32"},
	"PURPLE": {"id": "purple", "name": "Púrpura", "hex": "#9370DB"}
}

# Estilos de cabello
const HAIR_STYLES = {
	"SHORT": {"id": "short", "name": "Corto", "icon": "💇"},
	"LONG": {"id": "long", "name": "Largo", "icon": "👱"},
	"BALD": {"id": "bald", "name": "Calvo", "icon": "👨‍🦲"},
	"PONYTAIL": {"id": "ponytail", "name": "Cola", "icon": "👸"},
	"BRAIDS": {"id": "braids", "name": "Trenzas", "icon": "👧"},
	"BUZZ": {"id": "buzz", "name": "Rapado", "icon": "🪒"},
	"CREST": {"id": "crest", "name": "Cresta", "icon": "🦔"}
}

# Función auxiliar para obtener color por ID
static func get_tunic_color(id: String) -> Dictionary:
	for color in TUNIC_COLORS.values():
		if color.id == id:
			return color
	return TUNIC_COLORS.BLUE  # Default

static func get_skin_color(id: String) -> Dictionary:
	for color in SKIN_COLORS.values():
		if color.id == id:
			return color
	return SKIN_COLORS.LIGHT  # Default

static func get_hair_color(id: String) -> Dictionary:
	for color in HAIR_COLORS.values():
		if color.id == id:
			return color
	return HAIR_COLORS.BROWN  # Default

static func get_race(id: String) -> Dictionary:
	for race in RACES.values():
		if race.id == id:
			return race
	return RACES.HUMAN  # Default

static func get_character_class(id: String) -> Dictionary:
	for char_class in CLASSES.values():
		if char_class.id == id:
			return char_class
	return CLASSES.WARRIOR  # Default


# ==================== MAGIA POR CLASE ====================
## Clases que pueden aprender y lanzar hechizos (
## guerrero, arquero, cazador, trabajador, ladrón, bandido y pirata no usan magia)
const SPELLCASTER_CLASSES := ["mage", "cleric", "paladin", "bard", "druid", "assassin"]

## Acepta el id interno ("mage") o el del servidor ("mago"). Sin clase (partida
## local sin personaje) se permite para no bloquear el juego offline.
static func can_cast_spells(class_id: String) -> bool:
	var id := class_id.strip_edges().to_lower()
	if id == "":
		return true
	for k in CLASS_SERVER_IDS:
		if CLASS_SERVER_IDS[k] == id:
			id = k
			break
	return SPELLCASTER_CLASSES.has(id)

# ==================== MAPEO CON EL SERVIDOR ====================
# El servidor guarda la raza como número (1=humano, 2=enano, 3=criatura) y
# el front web envía las clases en español: usamos el mismo contrato.

const RACE_SERVER_IDS = {"human": 1, "dwarf": 2, "creature": 3, "elf": 3}
const CLASS_SERVER_IDS = {
	"warrior": "guerrero", "mage": "mago", "archer": "arquero", "cleric": "clerigo",
	"assassin": "asesino", "paladin": "paladin", "bard": "bardo", "thief": "ladron",
	"bandit": "bandido", "hunter": "cazador", "druid": "druida", "worker": "trabajador",
	"pirate": "pirata"
}

static func race_to_server(race_id: String) -> int:
	return RACE_SERVER_IDS.get(race_id, 1)

static func race_from_server(value) -> String:
	match str(value):
		"2", "dwarf": return "dwarf"
		"3", "creature", "elf": return "creature"
		_: return "human"

static func class_to_server(class_id: String) -> String:
	return CLASS_SERVER_IDS.get(class_id, class_id)

static func class_from_server(value: String) -> String:
	for k in CLASS_SERVER_IDS:
		if CLASS_SERVER_IDS[k] == value:
			return k
	return value
