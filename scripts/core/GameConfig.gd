extends Node
class_name GameConfig

## Configuración global del juego
## Todas las constantes y valores de balance en un solo lugar
## Portado desde calima-online-client/js/config.js

# Dimensiones del juego
const TILE_SIZE: int = 32

## Facciones comunes con el servidor y la web (id -> nombre y color)
const FACTIONS := {
	"ciudadano": {"name": "Ciudadano", "color": Color(0.23, 0.51, 0.96)},
	"armada": {"name": "Armada", "color": Color(0.02, 0.71, 0.83)},
	"neutral": {"name": "Neutral", "color": Color(0.64, 0.64, 0.64)},
	"criminal": {"name": "Criminal", "color": Color(1.0, 0.3, 0.3)},
	"caos": {"name": "Caos", "color": Color(0.94, 0.27, 0.27)},
}
const VIEWPORT_WIDTH: int = 20  # Celdas visibles horizontalmente
const VIEWPORT_HEIGHT: int = 13  # Celdas visibles verticalmente
const MAP_WIDTH: int = 60  # Mapa total ancho (3x más grande)
const MAP_HEIGHT: int = 40  # Mapa total alto (3x más grande)
const MAX_INVENTORY_SLOTS: int = 45  # Máximo de items (9 slots x 5 páginas)
const INVENTORY_SLOTS_PER_PAGE: int = 9  # Slots visibles por página

# Canvas
const CANVAS_WIDTH: int = 640
const CANVAS_HEIGHT: int = 416

# Configuración de edificios
const PERSISTENT_ROOF_VISIBILITY: bool = false

# Jugador
class PlayerConfig:
	const STARTING_X: int = 18
	const STARTING_Y: int = 15
	const STARTING_HP: int = 100
	const STARTING_MANA: int = 50
	const MOVE_DELAY: float = 0.15  # seconds
	const BASE_DAMAGE_MIN: int = 10
	const BASE_DAMAGE_MAX: int = 15
	const DAMAGE_PER_LEVEL: int = 2

# Sistema de niveles
class LevelConfig:
	const STARTING_LEVEL: int = 1
	const STARTING_EXP: int = 0
	const BASE_EXP_TO_LEVEL: int = 100
	const EXP_MULTIPLIER: float = 1.5  # Cada nivel requiere 1.5x más EXP
	const HP_GAIN_PER_LEVEL: int = 20
	const MANA_GAIN_PER_LEVEL: int = 10

# Enemigos
class EnemyConfig:
	const COUNT: int = 4
	const HP: int = 30
	const BASE_MOVE_DELAY: float = 0.8
	const MOVE_DELAY_VARIANCE: float = 0.4
	const ATTACK_DELAY: float = 2.0
	const ATTACK_RANGE: int = 1  # tiles
	const DETECTION_RANGE: int = 8  # tiles
	const DAMAGE_MIN: int = 5
	const DAMAGE_MAX: int = 10
	const EXP_REWARD: int = 40
	const GOLD_DROP_MIN: int = 10
	const GOLD_DROP_MAX: int = 20

# Objetos del mundo
class WorldConfig:
	const CHEST_COUNT: int = 3
	const CHEST_GOLD_MIN: int = 20
	const CHEST_GOLD_MAX: int = 50
	const COIN_COUNT: int = 5
	const COIN_VALUE_MIN: int = 5
	const COIN_VALUE_MAX: int = 20

# Generación del mapa
class MapConfig:
	const TREE_PROBABILITY: float = 0.1
	const STONE_PROBABILITY: float = 0.05

# Tiles
enum TileType {
	GRASS = 0,
	WATER = 1,
	STONE = 2,
	TREE = 3,
	WALL = 4,
	BUILDING = 5,
	FLOOR = 6,
	DUNGEON_WALL = 7,
	PATH = 8
}

# Audio
class Audio:
	const ENABLED: bool = true
	const MUSIC_ENABLED: bool = false
	const SFX_ENABLED: bool = false
	
	class Volumes:
		const MASTER: float = 1.0
		const MUSIC: float = 0.1
		const BATTLE: float = 0.8
		const ENEMIES: float = 0.7
		const GATHERING: float = 0.6
		const INVENTORY: float = 0.5
		const WORLD: float = 0.7
	
	const COOLDOWN_MS: int = 100
	const POOL_SIZE: int = 5
	const FALLBACK_ENEMY_SOUND: String = "general"
	
	class Music:
		const FADE_DURATION: int = 2000  # ms
		const LOOP: bool = true
		const PRELOAD: String = "auto"
	
	# Mapeo de tipos de mapa a música
	const MAP_MUSIC: Dictionary = {
		"village": "village",
		"forest": "forest",
		"mountain": "mountain",
		"default": "forest"
	}

# Preloader
class Preloader:
	const ENABLED: bool = false
	const MAX_RETRIES: int = 3
	const RETRY_DELAY: int = 1000  # ms
	const TIMEOUT: int = 10000  # ms
	const CONCURRENCY: int = 5

# Sistema de Combate (PvP y PvE)
class Combat:
	const ATTACK_COOLDOWN: float = 1.5  # seconds
	const MELEE_RANGE: float = 1.5  # tiles
	const RANGED_RANGE: int = 8  # tiles
	const CRIMINAL_POINTS_PER_ATTACK: int = 10
	const CRIMINAL_POINTS_PER_KILL: int = 20
	const CRIMINAL_THRESHOLD: int = 50
	const DEATH_PENALTY_CRIMINAL: int = -30
	
	# Rangos de criminalidad
	const CITIZEN: Dictionary = {
		"min": 0,
		"max": 49,
		"name": "Ciudadano",
		"color": Color.GREEN
	}
	const CRIMINAL: Dictionary = {
		"min": 50,
		"max": 99,
		"name": "Criminal",
		"color": Color.YELLOW
	}
	const ASSASSIN: Dictionary = {
		"min": 100,
		"max": INF,
		"name": "Asesino",
		"color": Color.RED
	}

# Función auxiliar para obtener el estado criminal
static func get_criminal_status(points: int) -> Dictionary:
	if points >= Combat.ASSASSIN["min"]:
		return Combat.ASSASSIN
	elif points >= Combat.CRIMINAL["min"]:
		return Combat.CRIMINAL
	else:
		return Combat.CITIZEN