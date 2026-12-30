class_name GameOverPanel
extends Control
## Configurable failure overlay (M05): shown when a configured failure category ends the
## run. The player can load the last save or return to the main menu.

signal load_requested
signal main_menu_requested

var _reason_label: Label


func setup() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if is_inside_tree():
		_fit_viewport()
		get_viewport().size_changed.connect(_fit_viewport)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.02, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 8)
	box.add_child(title_row)
	title_row.add_child(UiIcons.icon_rect("cross", UiTheme.COLOR_BAD, 28.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.COLOR_BAD)
	title.text = "The Village Has Fallen"
	title_row.add_child(title)
	_reason_label = Label.new()
	_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_reason_label)
	box.add_child(HSeparator.new())
	box.add_child(_menu_button("load", "Load Last Save", func() -> void: load_requested.emit()))
	box.add_child(_menu_button("house", "Main Menu", func() -> void: main_menu_requested.emit()))


func _fit_viewport() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _menu_button(icon_name: String, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"MenuActionButton"
	button.text = text
	UiIcons.set_button_icon(button, icon_name)
	button.expand_icon = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(handler)
	button.name = "GameOver%s" % text.to_pascal_case()
	return button


func open(reason: String) -> void:
	_reason_label.text = reason
	visible = true


func close() -> void:
	visible = false
