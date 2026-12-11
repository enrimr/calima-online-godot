extends Control

## Paneles de Inventario, Equipo, Hechizos y Comercio (js/ui/UI.js, SpellsUI.js y Trading.js del web).
## Pensado para táctil: botones grandes, una sola ventana a la vez dentro de la zona libre de la UI.

signal message(text: String, type: String)
## El inventario/equipo/hechizos/oro han cambiado (Game lo guarda en el servidor)
signal changed
signal cast_requested(spell_key: String, free: bool)
## Tirar un objeto al suelo (lo gestiona GroundItems en Game.gd)
signal drop_requested(item_id: String, quantity: int)
## Construir la barca (Game comprueba agua/requisitos y la pide al servidor)
signal build_boat_requested

const UIScale = preload("res://scripts/ui/UIScale.gd")
const WebStyle = preload("res://scripts/ui/WebStyle.gd")
## Alto máximo de la ventana como fracción de la pantalla (en vertical no tapa medio juego)
const MAX_HEIGHT_FRACTION := 0.5
## Casilla del inventario (cuadrada, como .item-slot del web)
const INV_SLOT := 52.0
const WIDTH := 520.0
## Hueco mínimo (diseño) que debe quedar al lado de la ventana para pegarla a la derecha
const SIDE_DOCK_MIN_FREE := 200.0
const TABS := ["inventory", "equipment", "spells"]
const TAB_NAMES := {"inventory": "Inventario", "equipment": "Equipo", "spells": "Hechizos"}
const SLOT_NAMES := {"weapon": "Arma", "shield": "Escudo", "helmet": "Casco", "armor": "Armadura"}

var player = null
var tab := ""  # "" = cerrado | inventory | equipment | spells | trade
var area := Rect2()
var selected_slot := -1
## Hueco para el que se está preguntando «¿cuántas unidades tiras?» (-1 = ninguno)
var drop_prompt_slot := -1
var trade_npc = null
var trade_mode := "buy"
var trade_qty := 1
var _panel: PanelContainer = null
var _f := 1.0
## Game lo actualiza al moverse: el jugador está junto al agua (muestra «Construir barca»)
var near_water := false:
	set(v):
		if near_water != v:
			near_water = v
			if tab == "inventory":
				refresh()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func is_open() -> bool:
	return tab != ""

func toggle(p_tab: String) -> void:
	if tab == p_tab:
		close()
	else:
		open(p_tab)

func open(p_tab: String) -> void:
	tab = p_tab
	selected_slot = -1
	drop_prompt_slot = -1
	refresh()

func open_trade(npc) -> void:
	trade_npc = npc
	trade_mode = "buy"
	trade_qty = 1
	open("trade")

func close() -> void:
	tab = ""
	trade_npc = null
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null

func set_area(r: Rect2) -> void:
	area = r
	_place()

func _place() -> void:
	if not is_instance_valid(_panel):
		return
	var vp := get_viewport_rect().size
	var a := area if area.size != Vector2.ZERO else Rect2(10, 90, vp.x - 20, vp.y - 100)
	var w := minf(WIDTH * _f, a.size.x)
	_panel.custom_minimum_size = Vector2(w, 0)
	_panel.size = Vector2(w, 0)
	# El jugador está en el centro de la pantalla: si sobra sitio, la ventana va pegada
	# al borde derecho (como el panel lateral del web) en vez de taparlo en mitad de la pantalla.
	# Si no (móvil), ocupa todo el ancho de la zona libre.
	var x := a.position.x + (a.size.x - w) * 0.5
	if a.size.x - w >= SIDE_DOCK_MIN_FREE * _f:
		x = a.end.x - w
	_panel.position = Vector2(x, a.position.y)

## Punto de la pantalla donde debe verse al jugador con la ventana abierta: el centro del
## mayor hueco que deja la ventana dentro de la zona libre (Game desplaza la cámara para que
## el inventario/hechizos no salgan encima del personaje en mitad de la pantalla).
func view_point() -> Vector2:
	var vp := get_viewport_rect().size
	if not is_instance_valid(_panel) or clears_center():
		return vp * 0.5
	var a := area if area.size != Vector2.ZERO else Rect2(Vector2.ZERO, vp)
	var r := Rect2(_panel.position, _panel.size)
	var holes := [
		Rect2(a.position.x, r.end.y, a.size.x, a.end.y - r.end.y),          # debajo
		Rect2(a.position.x, a.position.y, a.size.x, r.position.y - a.position.y),  # encima
		Rect2(a.position.x, a.position.y, r.position.x - a.position.x, a.size.y),  # izquierda
		Rect2(r.end.x, a.position.y, a.end.x - r.end.x, a.size.y),          # derecha
	]
	var best := Rect2()
	for h in holes:
		if h.size.x > 0 and h.size.y > 0 and minf(h.size.x, h.size.y) > minf(best.size.x, best.size.y):
			best = h
	if best.size == Vector2.ZERO:
		# Sin hueco en la zona libre: debajo de la ventana aunque quede tras los controles
		best = Rect2(0, r.end.y, vp.x, maxf(vp.y - r.end.y, 0.0))
	return best.get_center()

## La ventana no tapa al jugador (centro de la pantalla)
func clears_center() -> bool:
	if not is_instance_valid(_panel):
		return true
	var c := get_viewport_rect().size * 0.5
	var r := Rect2(_panel.position, _panel.size)
	return not r.grow(GameConfig.TILE_SIZE * 0.5).has_point(c)

## Cierra el comercio si el jugador se aleja del mercader
func on_player_moved(x: int, y: int) -> void:
	if tab == "trade" and is_instance_valid(trade_npc) and abs(trade_npc.grid_x - x) + abs(trade_npc.grid_y - y) > 2:
		close()

# ==================== CONSTRUCCIÓN ====================

func refresh() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	if tab == "" or not player:
		return
	_f = UIScale.factor(get_viewport_rect().size)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme = UIScale.make_theme(_f, 15.0)
	_panel.add_theme_stylebox_override("panel", WebStyle.panel(_f, 8.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(6 * _f))
	_panel.add_child(box)
	# Cabecera: pestañas (o título del comercio) + cerrar
	var head := HBoxContainer.new()
	box.add_child(head)
	if tab == "trade":
		head.add_child(_title("Comercio con %s" % trade_npc.display_name))
	else:
		for t in TABS:
			var b := _button(TAB_NAMES[t], func(): open(t))
			b.name = "Tab_" + t
			b.disabled = t == tab
			WebStyle.button(b, _f, t == tab)
			head.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_b := _button("✕", close)
	close_b.name = "Close"
	close_b.custom_minimum_size.x = UIScale.touch_height(_f)
	head.add_child(close_b)
	box.add_child(WebStyle.rule(_f))
	var gold := Label.new()
	gold.name = "Gold"
	gold.text = "Oro: %d" % player.gold
	gold.add_theme_color_override("font_color", WebStyle.GOLD)
	box.add_child(gold)
	match tab:
		"inventory": _build_inventory(box)
		"equipment": _build_equipment(box)
		"spells": _build_spells(box)
		"trade": _build_trade(box)
	add_child(_panel)
	_place()
	if not get_tree().process_frame.is_connected(_fit):
		get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT)

## Ajusta las listas con scroll a su contenido (ya medido) y encoge la ventana
func _fit() -> void:
	if not is_instance_valid(_panel):
		return
	for sc in _panel.find_children("Scroll", "ScrollContainer", true, false):
		var c: Control = sc.get_child(0)
		sc.custom_minimum_size.y = minf(c.get_combined_minimum_size().y, float(sc.get_meta("cap", 300.0)))
	_panel.size = Vector2(_panel.size.x, 0)

func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UIScale.font(18, _f))
	l.add_theme_color_override("font_color", WebStyle.GOLD)
	return l

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, UIScale.touch_height(_f))
	WebStyle.button(b, _f)
	b.pressed.connect(cb)
	return b

## Alto máximo de la ventana: la zona libre, sin pasar de MAX_HEIGHT_FRACTION de la pantalla
func max_height() -> float:
	var vp := get_viewport_rect().size
	var avail := area.size.y if area.size.y > 0 else vp.y
	return minf(avail, maxf(vp.y * MAX_HEIGHT_FRACTION, 260 * _f))

## Lista con scroll que mide lo que su contenido (sin huecos vacíos) hasta `max_h` (diseño)
## y nunca más de lo que deja libre la ventana contenida (max_height).
func _scroll(box: VBoxContainer, content: Control, max_h: float = 300.0, reserved: float = 150.0) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cap := maxf(minf(max_h * _f, max_height() - reserved * _f), 80 * _f)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	box.add_child(sc)
	sc.custom_minimum_size = Vector2(0, minf(content.get_combined_minimum_size().y, cap))
	sc.set_meta("cap", cap)

func _row(text: String, buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	for b in buttons:
		row.add_child(b)
	return row

static func item_label(id: String, qty: int = 1) -> String:
	return ItemSystem.label(id, qty)

func _notify(res: Dictionary) -> void:
	message.emit(str(res.message), "info" if res.ok else "warning")
	if res.ok:
		changed.emit()
	if res.get("cast_spell", "") != "":
		cast_requested.emit(res.cast_spell, true)
	refresh()

# ==================== INVENTARIO ====================

func _build_inventory(box: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.name = "Slots"
	var gap := 4.0 * _f
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	# Casillas cuadradas como el web: tantas columnas como quepan (de 5 a 10)
	var inner := minf(WIDTH * _f, area.size.x if area.size.x > 0 else get_viewport_rect().size.x) - 20 * _f
	grid.columns = clampi(int(floor((inner + gap) / (INV_SLOT * _f + gap))), 5, 10)
	for s in range(1, ItemSystem.MAX_SLOTS + 1):
		var e := ItemSystem.entry_at(player, s)
		var b := Button.new()
		b.name = "Slot%d" % s
		b.custom_minimum_size = Vector2.ONE * INV_SLOT * _f
		b.focus_mode = Control.FOCUS_NONE
		var equipped := not e.is_empty() and ItemSystem.is_equipped(player, e.itemId)
		WebStyle.item_slot(b, _f, equipped, s == selected_slot, e.is_empty())
		if not e.is_empty():
			var it := GameData.item(e.itemId)
			if int(e.quantity) > 1:
				b.add_child(WebStyle.badge(str(int(e.quantity)), _f, Color(0, 0, 0, 0.8), WebStyle.GOLD))
			var icon := ItemIcon.for_item(e.itemId)
			icon.name = "Icon"
			icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.offset_left = 4 * _f
			icon.offset_top = 4 * _f
			icon.offset_right = -4 * _f
			icon.offset_bottom = -4 * _f
			b.add_child(icon)
			b.move_child(icon, 0)
			b.tooltip_text = str(it.get("name", e.itemId))
			b.pressed.connect(func(): selected_slot = s; drop_prompt_slot = -1; refresh())
		else:
			b.disabled = true
		grid.add_child(b)
	var center := CenterContainer.new()
	center.add_child(grid)
	_scroll(box, center, 400.0, 190.0)
	if near_water and not player.has_boat:
		var boat_b := _button("⛵ Construir barca (%d madera)" % Boat.BOAT_WOOD_COST, func(): build_boat_requested.emit())
		boat_b.name = "BuildBoat"
		box.add_child(boat_b)
	var e := ItemSystem.entry_at(player, selected_slot)
	if e.is_empty():
		var hint := Label.new()
		hint.text = "Toca un objeto para usarlo o equiparlo." if not player.inventory.is_empty() else "Tu inventario está vacío. Compra a los mercaderes de la ciudad."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)
		return
	var id: String = e.itemId
	var it := GameData.item(id)
	var info := Label.new()
	info.name = "Info"
	info.text = "%s\n%s" % [item_label(id, int(e.quantity)), str(it.get("description", ""))]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info)
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	var use_text := "Usar"
	if str(it.get("slot", "")) == "boat":
		use_text = "Bajarse" if str(player.boat_equipped) == id else "Equipar"
	elif ItemSystem.is_equippable(id):
		use_text = "Quitar" if ItemSystem.is_equipped(player, id) else "Equipar"
	elif str(it.get("type", "")) == "spell":
		use_text = "Aprender"
	var use_b := _button(use_text, func(): _notify(ItemSystem.use_item(player, id)))
	use_b.name = "Use"
	actions.add_child(use_b)
	var qty_total := int(e.quantity)
	var drop_b := _button("Tirar", func():
		# Con más de una unidad, primero se pregunta cuántas
		if qty_total > 1:
			drop_prompt_slot = selected_slot
		else:
			selected_slot = -1
			drop_requested.emit(id, 1)
		refresh())
	drop_b.name = "Drop"
	actions.add_child(drop_b)
	box.add_child(actions)
	if drop_prompt_slot == selected_slot and qty_total > 1:
		var prompt := HBoxContainer.new()
		prompt.name = "DropPrompt"
		var q_label := Label.new()
		q_label.text = "¿Cuántas tiras? (de %d)" % qty_total
		prompt.add_child(q_label)
		var spin := SpinBox.new()
		spin.name = "DropQty"
		spin.min_value = 1
		spin.max_value = qty_total
		spin.value = 1
		spin.custom_minimum_size = Vector2(0, UIScale.touch_height(_f))
		prompt.add_child(spin)
		var ok_b := _button("Tirar", func():
			var n := clampi(int(spin.value), 1, qty_total)
			drop_prompt_slot = -1
			if n >= qty_total:
				selected_slot = -1
			drop_requested.emit(id, n)
			refresh())
		ok_b.name = "DropConfirm"
		prompt.add_child(ok_b)
		var all_b := _button("Todas", func(): spin.value = qty_total)
		all_b.name = "DropAll"
		prompt.add_child(all_b)
		var cancel_b := _button("Cancelar", func():
			drop_prompt_slot = -1
			refresh())
		cancel_b.name = "DropCancel"
		prompt.add_child(cancel_b)
		box.add_child(prompt)

# ==================== EQUIPO ====================

func _build_equipment(box: VBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.name = "EquipList"
	for key in SLOT_NAMES:
		var id = player.equipment.get(key)
		var text := "%s: %s" % [SLOT_NAMES[key], item_label(id) if id else "—"]
		if id:
			var it := GameData.item(id)
			if it.has("damage"):
				text += " (+%d daño)" % int(it.damage)
			if it.has("defense"):
				text += " (+%d defensa)" % int(it.defense)
		var buttons := []
		if id:
			buttons.append(_button("Quitar", func():
				message.emit(ItemSystem.unequip_slot(player, key), "info")
				changed.emit()
				refresh()))
		var row := _row(text, buttons)
		row.name = "Equip_" + key
		list.add_child(row)
	_scroll(box, list, 400.0, 170.0)
	var totals := Label.new()
	totals.name = "Totals"
	totals.text = "Daño extra: +%d · Defensa: %d · Estado: %s" % [ItemSystem.weapon_damage(player),
		ItemSystem.armor_defense(player), player.get_criminal_status().name]
	totals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(totals)

# ==================== HECHIZOS ====================

func _build_spells(box: VBoxContainer) -> void:
	if player.spells.is_empty():
		var l := Label.new()
		l.text = "No conoces ningún hechizo. Compra libros al mago de la ciudad y úsalos desde el inventario."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
		return
	var list := VBoxContainer.new()
	list.name = "SpellList"
	for s in player.spells:
		var key: String = s.spellId
		var sp := GameData.spell(key)
		var b := _button("Lanzar", func():
			cast_requested.emit(key, false)
			refresh())
		b.name = "Cast_" + key
		var row := _row("%s · %d maná\n%s" % [str(sp.get("name", key)),
			int(sp.get("manaRequired", 0)), str(sp.get("description", ""))], [b])
		row.add_child(ItemIcon.for_spell(key, 36 * _f))
		row.move_child(row.get_child(row.get_child_count() - 1), 0)
		list.add_child(row)
	_scroll(box, list)
	var hint := Label.new()
	hint.text = "Atajo: Q lanza el último hechizo."
	box.add_child(hint)

# ==================== COMERCIO ====================

func _build_trade(box: VBoxContainer) -> void:
	var npc_type: String = trade_npc.npc_type
	var modes := HBoxContainer.new()
	for m in [["buy", "Comprar"], ["sell", "Vender"]]:
		var b := _button(m[1], func(): trade_mode = m[0]; refresh())
		b.name = "Mode_" + m[0]
		b.disabled = trade_mode == m[0]
		modes.add_child(b)
	var ql := Label.new()
	ql.text = "  Cantidad: %d" % trade_qty
	modes.add_child(ql)
	for d in [-1, 1, 10]:
		modes.add_child(_button("%+d" % d, func(): trade_qty = clampi(trade_qty + d, 1, 999); refresh()))
	box.add_child(modes)
	var list := VBoxContainer.new()
	list.name = "TradeList"
	if trade_mode == "buy":
		for e in ItemSystem.shop_items(npc_type):
			var id: String = e.itemId
			var b := _button("Comprar", func(): _notify(ItemSystem.buy(player, npc_type, id, trade_qty)))
			b.name = "Buy_" + id
			b.disabled = e.stock < 1
			list.add_child(_row("%s · %d oro (quedan %d)" % [item_label(id), e.price, e.stock], [b]))
	else:
		var seen := {}
		for e in player.inventory:
			var id: String = e.itemId
			if seen.has(id):
				continue
			seen[id] = true
			var price := ItemSystem.sell_price(npc_type, id)
			if price < 0:
				continue
			var b := _button("Vender", func(): _notify(ItemSystem.sell(player, npc_type, id, mini(trade_qty, ItemSystem.count(player, id)))))
			b.name = "Sell_" + id
			list.add_child(_row("%s · %d oro" % [item_label(id, ItemSystem.count(player, id)), price], [b]))
		if seen.is_empty() or list.get_child_count() == 0:
			var l := Label.new()
			l.text = "No tienes nada que le interese a este mercader."
			list.add_child(l)
	_scroll(box, list)
