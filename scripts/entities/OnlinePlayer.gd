extends Node2D
class_name OnlinePlayer

## Otro jugador conectado (representación remota)
## Portado desde calima-online-client/js/entities/OnlinePlayer.js

var socket_id: String = ""
var username: String = ""
var character_class: String = ""
var race: String = "human"
var level: int = 1
var hp: int = 100
var max_hp: int = 100
var is_alive: bool = true
var is_ghost: bool = false
var faction: String = "ciudadano"
var grid_x: int = 0
var grid_y: int = 0
var heading: int = 0

var _body: ColorRect
var _hp_fill: ColorRect
var _name_label: Label
var _move_tween: Tween
var _boat_back: Node2D = null
var _boat_front: Node2D = null

const FACTION_COLORS = {
	"ciudadano": Color(0.4, 0.7, 1.0),
	"criminal": Color(1.0, 0.3, 0.3),
	"neutral": Color(0.8, 0.8, 0.8),
}

func setup(data: Dictionary) -> void:
	socket_id = str(data.get("socketId", ""))
	username = str(data.get("username", "Jugador"))
	character_class = str(data.get("class", ""))
	race = str(data.get("race", "human"))
	level = int(data.get("level", 1))
	faction = str(data.get("faction", "ciudadano"))
	update_state(data)
	var pos: Dictionary = data.get("position", {}) if data.get("position") is Dictionary else {}
	set_grid_position(int(pos.get("x", 0)), int(pos.get("y", 0)), false)

func _ready() -> void:
	var size = GameConfig.TILE_SIZE
	z_index = 5

	_body = ColorRect.new()
	_body.size = Vector2(size * 0.6, size * 0.8)
	_body.position = Vector2(size * 0.2, size * 0.1)
	add_child(_body)

	var hp_bg = ColorRect.new()
	hp_bg.color = Color(0.2, 0, 0, 0.8)
	hp_bg.size = Vector2(size, 3)
	hp_bg.position = Vector2(0, -4)
	add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.1, 0.9, 0.2)
	_hp_fill.size = Vector2(size, 3)
	hp_bg.add_child(_hp_fill)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_name_label.add_theme_constant_override("outline_size", 2)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.size = Vector2(size * 4, 10)
	_name_label.position = Vector2(-size * 1.5, size)
	add_child(_name_label)

	_refresh_visuals()
	_update_boat()

func update_state(data: Dictionary) -> void:
	if data.has("hp"):
		hp = int(data.hp)
	if data.has("maxHp"):
		max_hp = max(1, int(data.maxHp))
	if data.has("isAlive"):
		is_alive = bool(data.isAlive)
	if data.has("isGhost"):
		is_ghost = bool(data.isGhost)
	if data.has("level"):
		level = int(data.level)
	if data.has("faction"):
		faction = str(data.faction)
		_refresh_visuals()
	_refresh_visuals()

func set_grid_position(x: int, y: int, animate: bool = true) -> void:
	if x > grid_x:
		heading = 2
	elif x < grid_x:
		heading = 3
	elif y < grid_y:
		heading = 1
	elif y > grid_y:
		heading = 0
	grid_x = x
	grid_y = y
	_update_boat()
	var target = Vector2(x * GameConfig.TILE_SIZE, y * GameConfig.TILE_SIZE)
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	if animate and is_inside_tree():
		_move_tween = create_tween()
		_move_tween.tween_property(self, "position", target, GameConfig.PlayerConfig.MOVE_DELAY)
	else:
		position = target

func show_chat_bubble(text: String, duration: float = 3.0) -> void:
	var bubble = Label.new()
	bubble.text = text.substr(0, 60)
	bubble.add_theme_font_size_override("font_size", 8)
	bubble.add_theme_color_override("font_outline_color", Color.BLACK)
	bubble.add_theme_constant_override("outline_size", 2)
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.size = Vector2(GameConfig.TILE_SIZE * 6, 10)
	bubble.position = Vector2(-GameConfig.TILE_SIZE * 2.5, -16)
	add_child(bubble)
	get_tree().create_timer(duration).timeout.connect(bubble.queue_free)

func _refresh_visuals() -> void:
	if not is_inside_tree() or not _body:
		return
	var color: Color = FACTION_COLORS.get(faction, GameConfig.FACTIONS.get(faction, GameConfig.FACTIONS["neutral"]).color)
	if is_ghost or not is_alive:
		color = Color(0.9, 0.9, 1.0, 0.4)
	_body.color = color
	_hp_fill.size.x = GameConfig.TILE_SIZE * clampf(float(hp) / float(max_hp), 0.0, 1.0)
	_name_label.text = "%s [%d]" % [username, level]

## Los demás jugadores también se ven dentro de la barca cuando están en el agua
func _update_boat() -> void:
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

func is_sailing() -> bool:
	return is_instance_valid(_boat_back) and _boat_back.visible
