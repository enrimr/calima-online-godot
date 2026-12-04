class_name Criminality
extends RefCounted

## Criminalidad del jugador (js/systems/CriminalitySystem.js + Factions.js del web).
## Online el servidor suma los puntos al atacar/matar ciudadanos (player_attack_result.criminalityGained);
## aquí se muestran, se avisa antes del primer ataque y se reducen con el tiempo.

const CITIZEN_THRESHOLD := 20
const CRIMINAL_THRESHOLD := 50
const ASSASSIN_THRESHOLD := 80
const MAX_POINTS := 100
const DECAY_INTERVAL_MS := 300000  # 5 min
const DECAY_AMOUNT := 1

static func status_text(points: int) -> String:
	if points >= ASSASSIN_THRESHOLD:
		return "Asesino"
	if points >= CRIMINAL_THRESHOLD:
		return "Criminal"
	if points >= CITIZEN_THRESHOLD:
		return "Criminal Menor"
	return "Ciudadano"

static func color(points: int) -> Color:
	if points >= CRIMINAL_THRESHOLD:
		return Color("ef4444")
	if points >= CITIZEN_THRESHOLD:
		return Color("f59e0b")
	return Color("3b82f6")

static func is_criminal(points: int) -> bool:
	return points >= CRIMINAL_THRESHOLD

## Cambia los puntos y devuelve los mensajes para el chat
static func change(player, delta: int) -> Array:
	var old: int = player.criminal_points
	player.criminal_points = clampi(old + delta, 0, MAX_POINTS)
	var msgs := []
	var a := status_text(old)
	var b := status_text(player.criminal_points)
	if a != b:
		msgs.append("⚖️ Tu status ha cambiado: %s → %s" % [a, b])
		if is_criminal(player.criminal_points) and not is_criminal(old):
			msgs.append("🚨 ¡Ahora eres un CRIMINAL! Los guardias te atacarán.")
	elif delta > 0:
		msgs.append("⚖️ +%d puntos criminales (%d/%d)" % [delta, player.criminal_points, MAX_POINTS])
	return msgs

## ¿Hay que avisar antes de atacar a este objetivo? (ciudadano atacando a no-criminal, solo la 1ª vez)
static func needs_warning(player, target_is_criminal: bool) -> bool:
	if target_is_criminal or player.criminal_points >= CITIZEN_THRESHOLD or player.get_meta("crime_warned", false):
		return false
	player.set_meta("crime_warned", true)
	return true

## Reduce 1 punto cada 5 minutos. Devuelve los mensajes si cambia el status.
static func decay(player, now_ms: int) -> Array:
	var last: int = player.get_meta("crime_decay_at", now_ms)
	if not player.has_meta("crime_decay_at"):
		player.set_meta("crime_decay_at", now_ms)
	if now_ms - last < DECAY_INTERVAL_MS:
		return []
	player.set_meta("crime_decay_at", now_ms)
	if player.criminal_points <= 0:
		return []
	var msgs := change(player, -DECAY_AMOUNT)
	return msgs
