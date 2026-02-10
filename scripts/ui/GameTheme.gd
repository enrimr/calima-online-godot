extends Node
class_name GameTheme

## Tema visual personalizado para Calima Online
## Estilo RPG/Fantasy para juego de escritorio

static func create_main_theme() -> Theme:
	var theme = Theme.new()
	
	# Colores del tema
	var primary_color = Color("2d5a88")  # Azul oscuro
	var secondary_color = Color("8b4513")  # Café/Madera
	var accent_color = Color("d4af37")  # Dorado
	var bg_dark = Color("1a1a2e")  # Fondo oscuro
	var bg_panel = Color("16213e")  # Panel oscuro
	var text_color = Color("f0e6d2")  # Texto pergamino
	
	_setup_button_theme(theme, primary_color, accent_color, text_color)
	_setup_panel_theme(theme, bg_panel, accent_color)
	_setup_label_theme(theme, text_color)
	_setup_line_edit_theme(theme, bg_dark, accent_color, text_color)
	
	return theme

static func _setup_button_theme(theme: Theme, primary: Color, accent: Color, text: Color) -> void:
	# StyleBox para botón normal
	var button_normal = StyleBoxFlat.new()
	button_normal.bg_color = primary
	button_normal.border_width_left = 2
	button_normal.border_width_top = 2
	button_normal.border_width_right = 2
	button_normal.border_width_bottom = 4
	button_normal.border_color = accent
	button_normal.corner_radius_top_left = 8
	button_normal.corner_radius_top_right = 8
	button_normal.corner_radius_bottom_left = 8
	button_normal.corner_radius_bottom_right = 8
	button_normal.shadow_size = 4
	button_normal.shadow_color = Color(0, 0, 0, 0.5)
	
	# StyleBox para botón hover
	var button_hover = button_normal.duplicate()
	button_hover.bg_color = primary.lightened(0.2)
	button_hover.border_color = accent.lightened(0.3)
	
	# StyleBox para botón pressed
	var button_pressed = button_normal.duplicate()
	button_pressed.bg_color = primary.darkened(0.2)
	button_pressed.border_width_bottom = 2
	button_pressed.shadow_size = 2
	
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("hover", "Button", button_hover)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_color("font_color", "Button", text)
	theme.set_color("font_hover_color", "Button", text.lightened(0.2))
	theme.set_font_size("font_size", "Button", 16)

static func _setup_panel_theme(theme: Theme, bg: Color, accent: Color) -> void:
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = bg
	panel_style.border_width_left = 3
	panel_style.border_width_top = 3
	panel_style.border_width_right = 3
	panel_style.border_width_bottom = 3
	panel_style.border_color = accent
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.shadow_size = 8
	panel_style.shadow_color = Color(0, 0, 0, 0.6)
	
	theme.set_stylebox("panel", "PanelContainer", panel_style)

static func _setup_label_theme(theme: Theme, text: Color) -> void:
	theme.set_color("font_color", "Label", text)
	theme.set_font_size("font_size", "Label", 16)

static func _setup_line_edit_theme(theme: Theme, bg: Color, accent: Color, text: Color) -> void:
	var line_edit_normal = StyleBoxFlat.new()
	line_edit_normal.bg_color = bg
	line_edit_normal.border_width_left = 2
	line_edit_normal.border_width_top = 2
	line_edit_normal.border_width_right = 2
	line_edit_normal.border_width_bottom = 2
	line_edit_normal.border_color = accent.darkened(0.3)
	line_edit_normal.corner_radius_top_left = 6
	line_edit_normal.corner_radius_top_right = 6
	line_edit_normal.corner_radius_bottom_left = 6
	line_edit_normal.corner_radius_bottom_right = 6
	line_edit_normal.content_margin_left = 12
	line_edit_normal.content_margin_right = 12
	line_edit_normal.content_margin_top = 8
	line_edit_normal.content_margin_bottom = 8
	
	var line_edit_focus = line_edit_normal.duplicate()
	line_edit_focus.border_color = accent
	line_edit_focus.border_width_left = 3
	line_edit_focus.border_width_top = 3
	line_edit_focus.border_width_right = 3
	line_edit_focus.border_width_bottom = 3
	
	theme.set_stylebox("normal", "LineEdit", line_edit_normal)
	theme.set_stylebox("focus", "LineEdit", line_edit_focus)
	theme.set_color("font_color", "LineEdit", text)
	theme.set_color("font_placeholder_color", "LineEdit", text.darkened(0.4))
	theme.set_font_size("font_size", "LineEdit", 16)
