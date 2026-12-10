extends Control

## Barras fijas de inventario y hechizos, copiadas del front web
## (barra inferior de inventario de js/ui/UI.js y barra de hechizos de js/ui/SpellsUI.js):
## - Inventario: casillas con icono y cantidad total, el equipado resaltado en verde,
##   paginado (6 / 8 / 9 casillas según el ancho, como el web). Tocar = usar/equipar.
## - Hechizos: 4 por página con icono y coste de maná, el seleccionado resaltado y
##   botones ◀ ▶. Tocar = seleccionar y lanzar. Oculta si no conoces hechizos.

## Tocar un objeto del inventario (Game lo usa/equipa con ItemSystem.use_item)
signal use_requested(item_id: String)
## Tocar un hechizo de la barra
signal cast_requested(spell_key: String)
## Ha cambiado el alto de las barras (aparece/desaparece la de hechizos)
signal layout_changed

const UIScale = preload("res://scripts/ui/UIScale.gd")
const WebStyle = preload("res://scripts/ui/WebStyle.gd")
const SPELLS_PER_PAGE := 4
const SLOT := 48.0
const GAP := 4.0
## Relleno de la barra (.inventory-bottom / .mobile-spells-bar del web)
const PAD := 4.0

var player = null
var selected_spell := ""
var inv_page := 0
var spell_page := 0
var area := Rect2()
var _f := 1.0
var _signature := ""
var _inv_row: HBoxContainer = null
var _spell_row: HBoxContainer = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Casillas de inventario por página: misma regla que getSlotsPerPage() del web
## (≤768 px → 6, ≤1024 → 8, si no 9), limitada a lo que cabe en el ancho disponible.
func slots_per_page() -> int:
	var w := area.size.x
	var n := 6 if w <= 768.0 else (8 if w <= 1024.0 else 9)
	var fit := int(floor((w - 2.0 * _nav_w() - 2.0 * PAD * _f + GAP * _f) / ((SLOT + GAP) * _f)))
	return clampi(mini(n, fit), 1, 9)

func inventory_pages() -> int:
	return maxi(1, int(ceil(float(ItemSystem.MAX_SLOTS) / slots_per_page())))

func spell_pages() -> int:
	var n: int = player.spells.size() if player else 0
	return maxi(1, int(ceil(float(n) / SPELLS_PER_PAGE)))

func has_spells() -> bool:
	return player != null and not player.spells.is_empty()

## Alto total de las barras visibles (para restarlo de la zona libre de la UI)
func height() -> float:
	if not player:
		return 0.0
	var rows := 2 if has_spells() else 1
	return rows * (SLOT + 2.0 * PAD) * _f + (rows - 1) * GAP * _f

## Ocultas mientras está abierta la ventana de Inventario/Hechizos (muestra lo mismo y
## en horizontal no hay sitio para ambas: se solapaban)
var suppressed := false

## Coloca las barras pegadas al borde inferior de `r`
func place(r: Rect2, f: float) -> void:
	area = r
	_f = f
	_signature = ""
	refresh()

## Reconstruye solo si cambió inventario, equipo, hechizos, selección o página
func refresh() -> void:
	if not player or suppressed:
		visible = false
		return
	visible = true
	inv_page = clampi(inv_page, 0, inventory_pages() - 1)
	spell_page = clampi(spell_page, 0, spell_pages() - 1)
	var sig := "%s|%s|%s|%s|%d|%d|%s" % [str(player.inventory), str(player.equipment),
		str(player.spells), selected_spell, inv_page, spell_page, str(area)]
	if sig == _signature:
		return
	var had_spells := is_instance_valid(_spell_row)
	_signature = sig
	_build()
	if had_spells != is_instance_valid(_spell_row):
		layout_changed.emit()

func _nav_w() -> float:
	return 24.0 * _f

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_inv_row = null
	_spell_row = null

func _build() -> void:
	_clear()
	var bottom := area.position.y + area.size.y
	var rows := []
	_inv_row = _build_inventory()
	rows.append(_inv_row)
	if has_spells():
		_spell_row = _build_spells()
		rows.append(_spell_row)
	var y := bottom - height()
	var p := PAD * _f
	for row in rows:
		# Fondo de la barra como en el web: negro, borde dorado (inventario) o morado (hechizos)
		var bg := Panel.new()
		bg.name = String(row.name) + "Bg"
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_theme_stylebox_override("panel", WebStyle.bar(_f, WebStyle.PURPLE if row == _spell_row else WebStyle.GOLD))
		add_child(bg)
		add_child(row)
		var w: float = row.get_combined_minimum_size().x
		row.size = Vector2(w, SLOT * _f)
		row.position = Vector2(area.position.x + (area.size.x - w) * 0.5, y + p)
		bg.position = row.position - Vector2(p, p)
		bg.size = row.size + Vector2(p, p) * 2.0
		y += (SLOT + 2.0 * PAD + GAP) * _f

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP * _f))
	return row

func _nav(text: String, enabled: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(_nav_w(), SLOT * _f)
	b.add_theme_font_size_override("font_size", UIScale.font(12, _f))
	b.disabled = not enabled
	WebStyle.page_button(b, _f)
	b.pressed.connect(cb)
	return b

func _slot(name_: String) -> Button:
	var b := Button.new()
	b.name = name_
	b.custom_minimum_size = Vector2.ONE * SLOT * _f
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_font_size_override("font_size", UIScale.font(11, _f))
	return b

func _add_icon(b: Button, icon: Control) -> void:
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := 6.0 * _f
	icon.offset_left = m
	icon.offset_top = m
	icon.offset_right = -m
	icon.offset_bottom = -m
	b.add_child(icon)
	b.move_child(icon, 0)

# ==================== INVENTARIO ====================

func _build_inventory() -> HBoxContainer:
	var row := _row()
	row.name = "InventoryBar"
	var per := slots_per_page()
	var pages := inventory_pages()
	row.add_child(_nav("◀", inv_page > 0, func(): inv_page -= 1; refresh()))
	for i in per:
		var s: int = inv_page * per + int(i) + 1
		var b := _slot("Inv%d" % (i + 1))
		var e: Dictionary = ItemSystem.entry_at(player, s) if s <= ItemSystem.MAX_SLOTS else {}
		if e.is_empty():
			b.text = "-"
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = "Espacio vacío (Slot %d)" % s
			b.disabled = true
			WebStyle.item_slot(b, _f, false, false, true)
		else:
			var id: String = e.itemId
			var total := ItemSystem.count(player, id)
			var equipped := ItemSystem.is_equipped(player, id)
			_add_icon(b, ItemIcon.for_item(id))
			# Cantidad en la esquina, como .item-quantity del web
			b.add_child(WebStyle.badge(str(total), _f, Color(0, 0, 0, 0.8), WebStyle.GOLD))
			b.tooltip_text = "%s (%d total)%s\nSlot: %d" % [GameData.item_name(id), total,
				" [EQUIPADO]" if equipped else "", s]
			WebStyle.item_slot(b, _f, equipped)
			b.pressed.connect(func(): use_requested.emit(id))
		row.add_child(b)
	row.add_child(_nav("▶", inv_page < pages - 1, func(): inv_page += 1; refresh()))
	return row

# ==================== HECHIZOS ====================

func _build_spells() -> HBoxContainer:
	var row := _row()
	row.name = "SpellsBar"
	row.add_child(_nav("◀", spell_page > 0, func(): spell_page -= 1; refresh()))
	for i in SPELLS_PER_PAGE:
		var idx: int = spell_page * SPELLS_PER_PAGE + int(i)
		var b := _slot("Spell%d" % (i + 1))
		if idx < player.spells.size():
			var key := str(player.spells[idx].spellId)
			var sp := GameData.spell(key)
			_add_icon(b, ItemIcon.for_spell(key))
			# Coste de maná en la esquina, como .spell-mana-cost del web
			b.add_child(WebStyle.badge(str(int(sp.get("manaRequired", 0))), _f,
				WebStyle.MANA_BADGE, Color.WHITE, Color("2563eb")))
			b.tooltip_text = "%s - maná %d" % [str(sp.get("name", key)), int(sp.get("manaRequired", 0))]
			WebStyle.spell_slot(b, _f, key == selected_spell)
			b.pressed.connect(func():
				selected_spell = key
				cast_requested.emit(key)
				refresh())
		else:
			b.text = "-"
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = "Slot vacío"
			b.disabled = true
			WebStyle.spell_slot(b, _f, false, true)
		row.add_child(b)
	row.add_child(_nav("▶", spell_page < spell_pages() - 1, func(): spell_page += 1; refresh()))
	return row
