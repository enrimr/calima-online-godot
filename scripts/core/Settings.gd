extends Node

## Opciones del jugador (tamaño de los botones táctiles, volumen de sonidos y música).
## Se guardan en user://settings.cfg (en el navegador, IndexedDB) y se aplican al momento.

signal changed

const PATH := "user://settings.cfg"
const BUTTON_SCALE_MIN := 0.6
const BUTTON_SCALE_MAX := 1.6

var button_scale := 1.0   # multiplicador del tamaño de cruceta y botones táctiles
var sfx_volume := 0.8     # 0..1
var music_volume := 0.5   # 0..1
var sfx_enabled := true
var music_enabled := true
var save_enabled := true  # los tests lo desactivan para no tocar el archivo real

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	load_settings()

## Crea los buses "Music" y "SFX" (hijos de Master) si no existen
static func ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		button_scale = clampf(float(cfg.get_value("ui", "button_scale", button_scale)), BUTTON_SCALE_MIN, BUTTON_SCALE_MAX)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
		sfx_enabled = bool(cfg.get_value("audio", "sfx_enabled", sfx_enabled))
		music_enabled = bool(cfg.get_value("audio", "music_enabled", music_enabled))
	apply_audio()

func save_settings() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "button_scale", button_scale)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_enabled", sfx_enabled)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.save(PATH)

## Aplica volúmenes/silencio a los buses de audio
func apply_audio() -> void:
	ensure_buses()
	_set_bus("SFX", sfx_volume, sfx_enabled)
	_set_bus("Music", music_volume, music_enabled)

static func _set_bus(bus_name: String, volume: float, enabled: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(idx, not enabled or volume <= 0.001)

func set_value(key: String, value) -> void:
	match key:
		"button_scale": button_scale = clampf(float(value), BUTTON_SCALE_MIN, BUTTON_SCALE_MAX)
		"sfx_volume": sfx_volume = clampf(float(value), 0.0, 1.0)
		"music_volume": music_volume = clampf(float(value), 0.0, 1.0)
		"sfx_enabled": sfx_enabled = bool(value)
		"music_enabled": music_enabled = bool(value)
		_: return
	apply_audio()
	save_settings()
	changed.emit()

