class_name PauseMenu
extends Control
## Pause / system menu overlay (M07). Opened with Esc from the main scene.
## Emits request signals; the main scene performs save, load and scene changes.

signal resume_requested
signal save_requested
signal load_requested
signal main_menu_requested
signal quit_requested

var _menu_panel: PanelContainer
var _settings_panel: SettingsPanel
var _save_button: Button
var _load_button: Button


func setup() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if is_inside_tree():
		_fit_viewport()
		get_viewport().size_changed.connect(_fit_viewport)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.025, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_menu_panel = PanelContainer.new()
	_menu_panel.theme_type_variation = &"OverlayPanel"
	_menu_panel.custom_minimum_size = Vector2(360.0, 0.0)
	center.add_child(_menu_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_menu_panel.add_child(box)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	box.add_child(title_row)
	title_row.add_child(UiIcons.icon_rect("pause", UiTheme.COLOR_ACCENT, 26.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Game Paused"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	box.add_child(HSeparator.new())

	box.add_child(_menu_button("play", "Resume", "Return to the village (Esc)",
		func() -> void: resume_requested.emit()))
	_save_button = _menu_button("save", "Save Game", "Write the current village to the save file (F5)",
		func() -> void: save_requested.emit())
	box.add_child(_save_button)
	_load_button = _menu_button("load", "Load Game", "Restore the last save (F9)",
		func() -> void: load_requested.emit())
	box.add_child(_load_button)
	box.add_child(_menu_button("settings", "Settings", "Default speed, fullscreen and FPS counter",
		_open_settings))
	box.add_child(HSeparator.new())
	box.add_child(_menu_button("house", "Main Menu", "Leave the village and return to the title screen",
		func() -> void: main_menu_requested.emit()))
	box.add_child(_menu_button("quit", "Quit to Desktop", "Close the game",
		func() -> void: quit_requested.emit()))

	_settings_panel = SettingsPanel.new()
	_settings_panel.setup()
	_settings_panel.visible = false
	_settings_panel.closed.connect(_close_settings)
	center.add_child(_settings_panel)


func _fit_viewport() -> void:
	## Top-level overlay under a CanvasLayer is sized explicitly to the viewport.
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _menu_button(icon_name: String, text: String, tooltip: String, handler: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"MenuActionButton"
	button.text = text
	UiIcons.set_button_icon(button, icon_name)
	button.expand_icon = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = tooltip
	button.pressed.connect(handler)
	button.name = "Pause%s" % text.to_pascal_case()
	return button


func open() -> void:
	_load_button.disabled = not SaveManager.has_save()
	_load_button.tooltip_text = "Restore the last save (F9)" if SaveManager.has_save() \
		else "No save file found yet"
	_settings_panel.visible = false
	_menu_panel.visible = true
	visible = true


func close() -> void:
	visible = false


func _open_settings() -> void:
	_menu_panel.visible = false
	_settings_panel.visible = true


func _close_settings() -> void:
	_settings_panel.visible = false
	_menu_panel.visible = true


func is_settings_open() -> bool:
	return _settings_panel.visible


func handle_back() -> bool:
	## Returns true when Esc was consumed by closing the settings card.
	if _settings_panel.visible:
		_close_settings()
		return true
	return false
