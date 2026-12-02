extends Node2D
class_name OnlineEntity

## Entidad sincronizada con el servidor: otro jugador online o NPC.
## Portado (simplificado) desde calima-online-client/js/entities/OnlinePlayer.js y NPC.js

enum Kind { PLAYER, NPC }

var kind: int = Kind.PLAYER
var entity_id: String = ""  # socketId (jugadores) o instanceId (NPCs)
var display_name: String = ""
var grid_x: int = 0
var grid_y: int = 0
var heading: int = 0
var hp: int = 1
var max_hp: int = 1
var level: int = 1
var is_alive: bool = true
var is_ghost: bool = false
var hostile: bool = false

var _body: ColorRect
var _hp_fill: ColorRect
var _name_label: Label

const HP_BAR_WIDTH := 28.0

func setup(p_kind: int, id: String, data: Dictionary) -> void:
	kind = p_kind
	entity_id = id
	if kind == Kind.PLAYER:
		display_name = str(data.get("username", "Jugador"))
		level = int(data.get("level", 1))
		hp = int(data.get("hp", 1))
		max_hp = max(1, int(data.get("maxHp", hp)))
		is_alive = bool(data.get("isAlive", true))
		is_ghost = bool(data.get("isGhost", false))
	else:
		display_name = str(data.get("name", "NPC"))
		var stats: Dictionary = data.get("stats", {})
		hp = int(stats.get("hp", 1))
		max_hp = max(1, int(stats.get("maxHp", hp)))
		level = int(stats.get("level", 1))
		is_alive = bool(data.get("isAlive", true)) and hp > 0
		var behavior = data.get("behavior", {})
		hostile = behavior is Dictionary and str(behavior.get("type", "")) in ["aggressive", "hostile"]
	var pos: Dictionary = data.get("position", {})
	set_grid_position(int(pos.get("x", 0)), int(pos.get("y", 0)), false)
	_build_visual()
	_refresh()

func _build_visual() -> void:
	var size = GameConfig.TILE_SIZE
	_body = ColorRect.new()
	_body.size = Vector2(size - 8, size - 8)
	_body.position = Vector2(4, 4)
	_body.color = _base_color()
	add_child(_body)

	var hp_bg = ColorRect.new()
	hp_bg.color = Color(0.15, 0.0, 0.0, 0.8)
	hp_bg.size = Vector2(HP_BAR_WIDTH, 3)
	hp_bg.position = Vector2((size - HP_BAR_WIDTH) / 2.0, -4)
	add_child(hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.1, 0.85, 0.1)
	_hp_fill.size = hp_bg.size
	hp_bg.add_child(_hp_fill)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.size = Vector2(size * 3, 10)
	_name_label.position = Vector2(-size, size)
	add_child(_name_label)

func _base_color() -> Color:
	if kind == Kind.PLAYER:
		return Color(0.25, 0.45, 0.95)
	return Color(0.85, 0.2, 0.2) if hostile else Color(0.95, 0.8, 0.2)

func _refresh() -> void:
	if not _body:
		return
	_name_label.text = "%s [%d]" % [display_name, level]
	_hp_fill.size.x = HP_BAR_WIDTH * clamp(float(hp) / float(max_hp), 0.0, 1.0)
	visible = is_alive or kind == Kind.PLAYER
	modulate.a = 0.45 if (is_ghost or not is_alive) else 1.0

func set_grid_position(x: int, y: int, animate: bool = true) -> void:
	grid_x = x
	grid_y = y
	var target = Vector2(x * GameConfig.TILE_SIZE, y * GameConfig.TILE_SIZE)
	if animate and is_inside_tree():
		create_tween().tween_property(self, "position", target, GameConfig.PlayerConfig.MOVE_DELAY)
	else:
		position = target

func set_hp(new_hp: int, new_max: int = -1) -> void:
	if new_max > 0:
		max_hp = new_max
	hp = new_hp
	_refresh()

func set_alive(alive: bool, ghost: bool = false) -> void:
	is_alive = alive
	is_ghost = ghost
	_refresh()

func flash_damage(amount: int) -> void:
	if not _body:
		return
	_body.color = Color.WHITE
	create_tween().tween_property(_body, "color", _base_color(), 0.25)
	var lbl = Label.new()
	lbl.text = "-%d" % amount
	lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.position = Vector2(8, -16)
	add_child(lbl)
	var t = create_tween()
	t.tween_property(lbl, "position:y", -32.0, 0.8)
	t.parallel().tween_property(lbl, "modulate:a", 0.0, 0.8)
	t.finished.connect(lbl.queue_free)

func show_chat_bubble(text: String, duration: float = 3.0) -> void:
	var bubble = Label.new()
	bubble.text = text.substr(0, 60)
	bubble.add_theme_font_size_override("font_size", 8)
	bubble.position = Vector2(-GameConfig.TILE_SIZE / 2.0, -22)
	add_child(bubble)
	get_tree().create_timer(duration).timeout.connect(bubble.queue_free)
