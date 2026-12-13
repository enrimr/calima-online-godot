class_name ItemIcon
extends Control

## Icono de objeto/hechizo dibujado con primitivas (sin emojis: no todos los
## dispositivos tienen fuente de emojis). Se dibuja según el tipo del objeto.

var item_id: String = ""
var spell_key: String = ""

static func for_item(id: String, px: float = 32.0) -> ItemIcon:
	var i := ItemIcon.new()
	i.item_id = id
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

static func for_spell(key: String, px: float = 32.0) -> ItemIcon:
	var i := for_item("", px)
	i.spell_key = key
	return i

## Categoría de dibujo de un objeto de game_data.json
static func kind_of(id: String) -> String:
	var it := GameData.item(id)
	if it.is_empty():
		return "unknown"
	var t := str(it.get("type", ""))
	var eff = it.get("effect", "")
	if t == "spell":
		return "book"
	if t == "consumable":
		if eff == "cast_spell":
			return "scroll"
		if id.begins_with("FISH"):
			return "fish"
		return "potion"
	if t == "ammunition":
		return "arrow"
	if t == "resource":
		return "ore" if id.ends_with("_ORE") or id.ends_with("_INGOT") or id == "COAL" else ("wool" if id == "WOOL" or id == "LEATHER" else "wood")
	if t == "tool":
		if id == "CARPENTER_SAW":
			return "saw"
		return "rod" if id.begins_with("FISHING") else ("pickaxe" if id.begins_with("PICKAXE") else "axe")
	if t == "weapon":
		return "bow" if id.begins_with("BOW") else "sword"
	match str(it.get("slot", "")):
		"shield": return "shield"
		"head": return "helmet"
		"body": return "armor"
	return "unknown"

## Color principal según material/efecto
static func tint_of(id: String) -> Color:
	var it := GameData.item(id)
	match str(it.get("effect", "")):
		"heal_hp": return Color("dc2626")
		"heal_mana": return Color("2563eb")
		"cure_poison": return Color("16a34a")
	if "GOLD" in id: return Color("eab308")
	if "SILVER" in id: return Color("d1d5db")
	if "IRON" in id or "PLATE" in id or "FULL" in id: return Color("9ca3af")
	if "ELVEN" in id: return Color("86efac")
	if "MAGE" in id: return Color("7c3aed")
	if id == "COAL": return Color("27272a")
	if id == "WOOL": return Color("f5f5f4")
	if "OAK" in id: return Color("92400e")
	return Color("a16207")

const SPELL_COLORS := {"damage": "f97316", "heal": "22c55e", "debuff": "a855f7", "buff": "38bdf8"}

func _draw() -> void:
	var s: float = min(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var w: float = max(1.5, s * 0.07)
	if spell_key != "":
		_draw_spell(p, s, w)
		return
	var c := tint_of(item_id)
	var dark := Color("3f2a14")
	match kind_of(item_id):
		"saw":
			# Hoja de hierro dentada + mango de madera (CozyItems 'saw' del web)
			draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.42), p.call(0.66, 0.3), p.call(0.66, 0.56), p.call(0.12, 0.62)]), Color("cbd5e1"))
			for i in 5:
				var x0 := 0.14 + i * 0.1
				draw_colored_polygon(PackedVector2Array([p.call(x0, 0.62 - i * 0.012), p.call(x0 + 0.05, 0.7 - i * 0.012), p.call(x0 + 0.1, 0.61 - i * 0.012)]), Color("94a3b8"))
			draw_rect(Rect2(p.call(0.64, 0.26), Vector2(0.24, 0.36) * s), Color("92400e"))
			draw_rect(Rect2(p.call(0.7, 0.36), Vector2(0.12, 0.14) * s), dark)
		"potion":
			draw_circle(p.call(0.5, 0.62), s * 0.25, c)
			draw_rect(Rect2(p.call(0.42, 0.18), Vector2(0.16, 0.24) * s), Color("e5e7eb"))
			draw_rect(Rect2(p.call(0.4, 0.12), Vector2(0.2, 0.08) * s), Color("92400e"))
			draw_circle(p.call(0.42, 0.55), s * 0.06, Color(1, 1, 1, 0.6))
		"fish":
			draw_colored_polygon(PackedVector2Array([p.call(0.15, 0.5), p.call(0.45, 0.3), p.call(0.72, 0.5), p.call(0.45, 0.7)]), Color("60a5fa") if id_not_gold() else Color("eab308"))
			draw_colored_polygon(PackedVector2Array([p.call(0.7, 0.5), p.call(0.9, 0.32), p.call(0.9, 0.68)]), Color("3b82f6"))
			draw_circle(p.call(0.3, 0.46), s * 0.04, Color.BLACK)
		"scroll":
			draw_rect(Rect2(p.call(0.22, 0.25), Vector2(0.56, 0.5) * s), Color("fde68a"))
			draw_rect(Rect2(p.call(0.16, 0.2), Vector2(0.1, 0.6) * s), Color("d97706"))
			draw_rect(Rect2(p.call(0.74, 0.2), Vector2(0.1, 0.6) * s), Color("d97706"))
			for y in [0.38, 0.5, 0.62]:
				draw_line(p.call(0.32, y), p.call(0.68, y), Color("78350f"), w * 0.6)
		"book":
			draw_rect(Rect2(p.call(0.2, 0.15), Vector2(0.6, 0.7) * s), Color("7c3aed"))
			draw_rect(Rect2(p.call(0.26, 0.15), Vector2(0.06, 0.7) * s), Color("4c1d95"))
			draw_circle(p.call(0.56, 0.48), s * 0.1, Color("fde047"))
		"arrow":
			draw_line(p.call(0.2, 0.8), p.call(0.78, 0.22), dark, w)
			draw_colored_polygon(PackedVector2Array([p.call(0.85, 0.15), p.call(0.66, 0.24), p.call(0.76, 0.34)]), Color("9ca3af"))
			draw_line(p.call(0.2, 0.8), p.call(0.14, 0.68), Color("ef4444"), w)
			draw_line(p.call(0.2, 0.8), p.call(0.32, 0.86), Color("ef4444"), w)
		"ore":
			draw_colored_polygon(PackedVector2Array([p.call(0.2, 0.7), p.call(0.3, 0.35), p.call(0.55, 0.25), p.call(0.8, 0.45), p.call(0.75, 0.75)]), Color("57534e"))
			draw_circle(p.call(0.45, 0.5), s * 0.08, c)
			draw_circle(p.call(0.62, 0.6), s * 0.06, c)
		"wood":
			draw_rect(Rect2(p.call(0.15, 0.38), Vector2(0.7, 0.26) * s), c)
			draw_circle(p.call(0.82, 0.51), s * 0.13, Color("fcd34d"))
			draw_arc(p.call(0.82, 0.51), s * 0.07, 0, TAU, 12, c, w * 0.5)
		"wool":
			for q in [Vector2(0.38, 0.45), Vector2(0.6, 0.42), Vector2(0.5, 0.6), Vector2(0.34, 0.62), Vector2(0.66, 0.62)]:
				draw_circle(p.call(q.x, q.y), s * 0.16, c)
		"sword":
			draw_line(p.call(0.25, 0.75), p.call(0.8, 0.2), c if c != Color("a16207") else Color("d1d5db"), w * 1.6)
			draw_line(p.call(0.18, 0.6), p.call(0.4, 0.82), Color("ca8a04"), w * 1.3)
			draw_line(p.call(0.25, 0.75), p.call(0.14, 0.86), dark, w * 1.3)
		"bow":
			draw_arc(p.call(0.35, 0.5), s * 0.38, -PI * 0.42, PI * 0.42, 16, c, w * 1.3)
			draw_line(p.call(0.47, 0.14), p.call(0.47, 0.86), Color("e5e7eb"), w * 0.5)
		"axe", "pickaxe":
			draw_line(p.call(0.25, 0.85), p.call(0.65, 0.2), Color("92400e"), w * 1.3)
			var metal := c if c != Color("a16207") else Color("9ca3af")
			if kind_of(item_id) == "axe":
				draw_colored_polygon(PackedVector2Array([p.call(0.55, 0.2), p.call(0.85, 0.15), p.call(0.8, 0.45), p.call(0.6, 0.38)]), metal)
			else:
				draw_arc(p.call(0.62, 0.3), s * 0.3, PI * 0.95, PI * 1.95, 12, metal, w * 1.4)
		"rod":
			draw_line(p.call(0.15, 0.85), p.call(0.8, 0.15), Color("92400e"), w)
			draw_line(p.call(0.8, 0.15), p.call(0.8, 0.7), Color("e5e7eb"), w * 0.4)
			draw_circle(p.call(0.8, 0.72), s * 0.05, Color("ef4444"))
		"shield":
			draw_colored_polygon(PackedVector2Array([p.call(0.2, 0.18), p.call(0.8, 0.18), p.call(0.78, 0.55), p.call(0.5, 0.88), p.call(0.22, 0.55)]), c)
			draw_line(p.call(0.5, 0.2), p.call(0.5, 0.84), dark, w * 0.6)
		"helmet":
			draw_arc(p.call(0.5, 0.6), s * 0.3, PI, TAU, 16, c, s * 0.2)
			draw_rect(Rect2(p.call(0.18, 0.58), Vector2(0.64, 0.1) * s), c.darkened(0.25))
		"armor":
			draw_colored_polygon(PackedVector2Array([p.call(0.25, 0.2), p.call(0.4, 0.2), p.call(0.5, 0.3), p.call(0.6, 0.2), p.call(0.75, 0.2), p.call(0.88, 0.4), p.call(0.75, 0.48), p.call(0.72, 0.85), p.call(0.28, 0.85), p.call(0.25, 0.48), p.call(0.12, 0.4)]), c)
		_:
			draw_rect(Rect2(p.call(0.25, 0.25), Vector2(0.5, 0.5) * s), Color("6b7280"))

func id_not_gold() -> bool:
	return not ("GOLD" in item_id)

func _draw_spell(p: Callable, s: float, w: float) -> void:
	var sp := GameData.spell(spell_key)
	var c := Color(SPELL_COLORS.get(str(sp.get("type", "")), "e5e7eb"))
	draw_circle(p.call(0.5, 0.5), s * 0.42, c.darkened(0.6))
	draw_arc(p.call(0.5, 0.5), s * 0.42, 0, TAU, 24, c, w)
	match spell_key:
		"FIREBALL":
			draw_circle(p.call(0.5, 0.56), s * 0.2, Color("f97316"))
			draw_colored_polygon(PackedVector2Array([p.call(0.32, 0.5), p.call(0.5, 0.18), p.call(0.68, 0.5)]), Color("fbbf24"))
		"LIGHTNING":
			draw_polyline(PackedVector2Array([p.call(0.58, 0.18), p.call(0.4, 0.5), p.call(0.6, 0.5), p.call(0.42, 0.82)]), Color("fde047"), w * 1.4)
		"MAGIC_ARROW":
			draw_line(p.call(0.28, 0.72), p.call(0.72, 0.28), c, w * 1.2)
			draw_colored_polygon(PackedVector2Array([p.call(0.78, 0.22), p.call(0.6, 0.28), p.call(0.72, 0.4)]), c)
		"HEAL_WOUNDS", "ANTIDOTE":
			draw_rect(Rect2(p.call(0.42, 0.25), Vector2(0.16, 0.5) * s), c)
			draw_rect(Rect2(p.call(0.25, 0.42), Vector2(0.5, 0.16) * s), c)
		"PARALYZE":
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0) * s * 0.26
				draw_line(p.call(0.5, 0.5) - d, p.call(0.5, 0.5) + d, Color("bae6fd"), w)
		"POISON":
			draw_circle(p.call(0.5, 0.45), s * 0.17, Color("e5e7eb"))
			draw_circle(p.call(0.44, 0.43), s * 0.04, Color.BLACK)
			draw_circle(p.call(0.56, 0.43), s * 0.04, Color.BLACK)
			draw_rect(Rect2(p.call(0.42, 0.58), Vector2(0.16, 0.1) * s), Color("e5e7eb"))
		"STRENGTHEN":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.2), p.call(0.75, 0.55), p.call(0.58, 0.55), p.call(0.58, 0.8), p.call(0.42, 0.8), p.call(0.42, 0.55), p.call(0.25, 0.55)]), c)
		_:
			draw_circle(p.call(0.5, 0.5), s * 0.15, c)

## Quita emojis y selectores de variante de un texto (para el chat y etiquetas)
static var _emoji_re: RegEx = null
static func strip_emoji(text: String) -> String:
	if _emoji_re == null:
		_emoji_re = RegEx.new()
		_emoji_re.compile("[\\x{1F000}-\\x{1FAFF}\\x{2600}-\\x{27BF}\\x{2B00}-\\x{2BFF}\\x{FE0F}\\x{200D}\\x{2300}-\\x{23FF}]\\s?")
	return _emoji_re.sub(text, "", true).strip_edges()
