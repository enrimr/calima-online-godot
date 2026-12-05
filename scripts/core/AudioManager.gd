extends Node

## Sonidos y música del juego, sintetizados por código (el proyecto no tiene archivos
## de audio). Los efectos van al bus "SFX" y la música al bus "Music"; su volumen y
## silencio se controlan desde Opciones (Settings.gd).
## Uso: AudioManager.play_sfx("attack")

const SFX_RATE := 22050
const MUSIC_RATE := 11025
const BPM := 96.0
const SFX_NAMES := ["click", "attack", "hit", "hurt", "spell", "pickup"]
const VOICES := 6

# Progresión (La menor, aire medieval): Am F C G Am F G Am. Raíces en Hz.
const CHORDS := [
	[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66],
	[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66], [220.0, 261.63, 329.63],
]
# Melodía: 8 corcheas por compás (0 = silencio), notas en Hz
const MELODY := [
	[659.25, 0, 587.33, 523.25, 493.88, 0, 523.25, 0],
	[440.0, 0, 523.25, 0, 587.33, 523.25, 440.0, 0],
	[523.25, 0, 587.33, 659.25, 783.99, 0, 659.25, 0],
	[587.33, 0, 493.88, 0, 392.0, 0, 493.88, 0],
	[659.25, 0, 783.99, 659.25, 587.33, 0, 523.25, 0],
	[440.0, 523.25, 587.33, 0, 523.25, 0, 440.0, 0],
	[392.0, 0, 493.88, 587.33, 493.88, 0, 392.0, 0],
	[440.0, 0, 0, 0, 0, 0, 0, 0],
]

var sfx: Dictionary = {}           # nombre -> AudioStreamWAV
var music_stream: AudioStreamWAV
var music_player: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music_bars: Array[PackedByteArray] = []
var _last_click_ms := -1000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # suena también con el menú abierto (juego en pausa)
	var settings = get_node_or_null("/root/Settings")
	if settings:
		settings.ensure_buses()
	for n in SFX_NAMES:
		sfx[n] = _make_sfx(n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.volume_db = -6.0
	add_child(music_player)
	# Sonido de clic en todos los botones de la interfaz
	get_tree().node_added.connect(_on_node_added)

## La música se sintetiza compás a compás (uno por frame) para no congelar el arranque
func _process(_delta: float) -> void:
	if music_stream:
		set_process(false)
		return
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_music_bars.append(_make_bar(_music_bars.size()))
	if _music_bars.size() == CHORDS.size():
		music_stream = _build_music()
		_music_bars.clear()
		music_player.stream = music_stream
		music_player.play()

func play_sfx(sfx_name: String, pitch: float = 1.0) -> void:
	var stream = sfx.get(sfx_name)
	if stream == null or _voices.is_empty():
		return
	var p: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = stream
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()

func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed):
		node.pressed.connect(_on_button_pressed)

func _on_button_pressed() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_click_ms > 60:
		_last_click_ms = now
		play_sfx("click")

# ==================== SÍNTESIS ====================

static func _to_wav(samples: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = _encode(samples)
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

static func _encode(samples: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	return bytes

static func _make_sfx(sfx_name: String) -> AudioStreamWAV:
	var dur: float = {"click": 0.05, "attack": 0.18, "hit": 0.16, "hurt": 0.25, "spell": 0.45, "pickup": 0.18}[sfx_name]
	var n := int(dur * SFX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur  # 0..1
		var v := 0.0
		match sfx_name:
			"click":
				phase += 1400.0 / SFX_RATE
				v = sin(TAU * phase) * (1.0 - k) * 0.35
			"attack":  # silbido de arma: ruido filtrado con barrido
				noise = lerpf(noise, randf_range(-1, 1), 0.15 + 0.5 * k)
				v = noise * sin(PI * k) * 0.8
			"hit":  # golpe seco: tono grave descendente + ruido
				phase += lerpf(180.0, 60.0, k) / SFX_RATE
				v = (sin(TAU * phase) * 0.7 + randf_range(-0.3, 0.3) * (1.0 - k)) * pow(1.0 - k, 2.0)
			"hurt":
				phase += lerpf(320.0, 140.0, k) / SFX_RATE
				v = (1.0 if fmod(phase, 1.0) < 0.5 else -1.0) * 0.25 * (1.0 - k)
			"spell":  # barrido ascendente con brillo
				phase += lerpf(400.0, 1400.0, k) / SFX_RATE
				v = (sin(TAU * phase) + 0.4 * sin(TAU * phase * 2.01)) * 0.35 * sin(PI * k) * (0.7 + 0.3 * sin(t * 90.0))
			"pickup":  # dos notas
				phase += (880.0 if k < 0.45 else 1318.5) / SFX_RATE
				v = sin(TAU * phase) * 0.35 * (1.0 - fmod(k, 0.45) / 0.55)
		out[i] = v
	return _to_wav(out, SFX_RATE)

static func bar_samples() -> int:
	return int(MUSIC_RATE * 60.0 / BPM * 4.0)

## Un compás: acorde suave + bajo + melodía
static func _make_bar(index: int) -> PackedByteArray:
	var n := bar_samples()
	var eighth := n / 8
	var chord: Array = CHORDS[index]
	var mel: Array = MELODY[index]
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / MUSIC_RATE
		var pad := 0.0
		for f in chord:
			pad += sin(TAU * f * 0.5 * t)
		pad *= 0.06 * (0.8 + 0.2 * sin(TAU * 0.5 * t))
		var bass_t := float(i % (n / 2)) / MUSIC_RATE
		var bass := sin(TAU * float(chord[0]) * 0.25 * t) * 0.18 * exp(-bass_t * 2.0)
		var note: float = float(mel[mini(i / eighth, 7)])
		var lead := 0.0
		if note > 0.0:
			var nt := float(i % eighth) / MUSIC_RATE
			var env := minf(nt * 80.0, 1.0) * exp(-nt * 4.0)
			lead = (sin(TAU * note * t) + 0.3 * sin(TAU * note * 2.0 * t)) * 0.16 * env
		out[i] = pad + bass + lead
	return _encode(out)

func _build_music() -> AudioStreamWAV:
	var data := PackedByteArray()
	for b in _music_bars:
		data.append_array(b)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MUSIC_RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = data.size() / 2
	return w
