extends RefCounted
class_name EnemyTypes

## Estadísticas de enemigos (portado de calima-online-client/js/entities/EnemyTypes.js)
## move/attack en ms. Se usan en modo offline; online manda el servidor.

const STATS := {
	"goblin": {"hp": 30, "move": 800, "attack": 2000, "dmg": [5, 10], "gold": [10, 20], "exp": 40, "color": "4f8a3a", "name": "Goblin"},
	"skeleton": {"hp": 25, "move": 900, "attack": 1800, "dmg": [4, 9], "gold": [8, 18], "exp": 35, "color": "d8d4c4", "name": "Esqueleto"},
	"bandit": {"hp": 20, "move": 1000, "attack": 2500, "dmg": [3, 8], "gold": [15, 25], "exp": 25, "color": "6b4a32", "name": "Bandido"},
	"orc": {"hp": 50, "move": 600, "attack": 1500, "dmg": [8, 15], "gold": [20, 40], "exp": 80, "color": "3f6b2a", "name": "Orco"},
	"troll": {"hp": 120, "move": 500, "attack": 1200, "dmg": [15, 25], "gold": [50, 100], "exp": 200, "color": "5d7052", "name": "Troll"},
	"dragon": {"hp": 200, "move": 400, "attack": 1000, "dmg": [20, 35], "gold": [100, 200], "exp": 500, "color": "b0302a", "name": "Dragón"},
	"monoloco": {"hp": 75, "move": 320, "attack": 900, "dmg": [10, 17], "gold": [35, 70], "exp": 140, "color": "7fb3a3", "name": "Monoloco"},
	"lion": {"hp": 260, "move": 350, "attack": 900, "dmg": [28, 42], "gold": [120, 220], "exp": 700, "color": "c8902e", "name": "León Fiero"},
	"great_dragon": {"hp": 1500, "move": 450, "attack": 1100, "dmg": [55, 85], "gold": [1500, 2500], "exp": 6000, "color": "7a1a18", "name": "Gran Dragón Ancestral"},
	"elemental": {"hp": 60, "move": 700, "attack": 1600, "dmg": [12, 20], "gold": [25, 45], "exp": 100, "color": "3fa7d6", "name": "Elemental"},
	"slime": {"hp": 20, "move": 1000, "attack": 2500, "dmg": [2, 6], "gold": [5, 12], "exp": 15, "color": "6fd16a", "name": "Slime"},
	"wolf": {"hp": 35, "move": 700, "attack": 1800, "dmg": [6, 12], "gold": [12, 25], "exp": 45, "color": "7a7a80", "name": "Lobo"},
	"spider": {"hp": 28, "move": 650, "attack": 1600, "dmg": [4, 9], "gold": [8, 16], "exp": 30, "color": "2b2233", "name": "Araña"},
	"bear": {"hp": 90, "move": 500, "attack": 1200, "dmg": [14, 22], "gold": [35, 70], "exp": 120, "color": "6a4326", "name": "Oso"},
	"mountain_goat": {"hp": 45, "move": 600, "attack": 1400, "dmg": [9, 16], "gold": [18, 32], "exp": 65, "color": "c9bfa8", "name": "Cabra montés"},
	"cave_golem": {"hp": 150, "move": 450, "attack": 1100, "dmg": [18, 28], "gold": [40, 80], "exp": 250, "color": "75716a", "name": "Gólem"},
	"ancient_guardian": {"hp": 180, "move": 400, "attack": 1000, "dmg": [22, 32], "gold": [60, 120], "exp": 350, "color": "c8a640", "name": "Guardián antiguo"},
	"mountain_troll": {"hp": 140, "move": 480, "attack": 1150, "dmg": [16, 26], "gold": [45, 90], "exp": 220, "color": "52625a", "name": "Troll de montaña"},
	"bat": {"hp": 15, "move": 800, "attack": 2000, "dmg": [1, 4], "gold": [3, 8], "exp": 8, "color": "3a2f3f", "name": "Murciélago"},
	"cave_troll": {"hp": 100, "move": 520, "attack": 1250, "dmg": [12, 20], "gold": [25, 50], "exp": 140, "color": "4c5a48", "name": "Troll de cueva"},
	"mountain_giant": {"hp": 220, "move": 380, "attack": 950, "dmg": [25, 38], "gold": [80, 150], "exp": 400, "color": "8a7a66", "name": "Gigante"},
	# Animales no hostiles (los manda el servidor con look; no aparecen offline)
	"horse": {"hp": 60, "move": 3500, "attack": 2000, "dmg": [1, 3], "gold": [0, 0], "exp": 6, "color": "8a5a32", "name": "Caballo"},
	"chicken": {"hp": 12, "move": 2200, "attack": 2000, "dmg": [1, 1], "gold": [0, 0], "exp": 1, "color": "f5f2ea", "name": "Gallina"},
	"bird": {"hp": 8, "move": 2600, "attack": 2000, "dmg": [1, 1], "gold": [0, 0], "exp": 1, "color": "8a6a4a", "name": "Pájaro"},
	"worm": {"hp": 6, "move": 5000, "attack": 2000, "dmg": [1, 1], "gold": [0, 0], "exp": 1, "color": "e08a8a", "name": "Gusano"},
	"cow": {"hp": 45, "move": 4500, "attack": 2000, "dmg": [1, 2], "gold": [0, 0], "exp": 4, "color": "f0ece4", "name": "Vaca"},
	"sheep": {"hp": 30, "move": 4000, "attack": 2000, "dmg": [1, 2], "gold": [0, 0], "exp": 3, "color": "f2efe6", "name": "Oveja"},
	"giant_lizard": {"hp": 140, "move": 800, "attack": 1400, "dmg": [8, 14], "gold": [20, 55], "exp": 120, "color": "4a4a3a", "name": "Lagarto Gigante"},
	"tibicena": {"hp": 600, "move": 420, "attack": 1000, "dmg": [28, 44], "gold": [300, 600], "exp": 1800, "color": "1c1a1e", "name": "Tibicena"},
	"guayota": {"hp": 1300, "move": 600, "attack": 1200, "dmg": [40, 62], "gold": [900, 1600], "exp": 4500, "color": "3a1a14", "name": "Guayota"},
	"demon": {"hp": 80, "move": 550, "attack": 1300, "dmg": [18, 28], "gold": [30, 60], "exp": 150, "color": "8a1c2b", "name": "Demonio"},
}

const AGGRO_RANGE := 6
const MAX_PER_MAP := 25

static func get_stats(type: String) -> Dictionary:
	return STATS.get(type, STATS.goblin)

## Stats escaladas por nivel (+10% por nivel por encima de 1)
static func scaled(type: String, level: int) -> Dictionary:
	var s: Dictionary = get_stats(type).duplicate(true)
	var mult: float = 1.0 + 0.1 * maxi(0, level - 1)
	s.hp = int(round(s.hp * mult))
	s.dmg = [int(round(s.dmg[0] * mult)), int(round(s.dmg[1] * mult))]
	s.exp = int(round(s.exp * mult))
	return s

## Lista de spawns para la configuración "enemies" de un mapa del servidor.
## Devuelve [{type, level}] limitado a MAX_PER_MAP repartido proporcionalmente.
static func spawn_plan(enemies_cfg: Variant, rng: RandomNumberGenerator) -> Array:
	var plan: Array = []
	if not (enemies_cfg is Dictionary) or not enemies_cfg.get("enabled", false):
		return plan
	var types: Array = enemies_cfg.get("types", [])
	var total := 0
	for t in types:
		total += int(t.get("count", 0))
	if total == 0:
		return plan
	var factor := minf(1.0, float(MAX_PER_MAP) / total)
	for t in types:
		var n: int = max(1, int(floor(int(t.get("count", 0)) * factor)))
		for i in n:
			plan.append({"type": str(t.get("type", "goblin")),
				"level": rng.randi_range(int(t.get("minLevel", 1)), int(t.get("maxLevel", 1)))})
	return plan
