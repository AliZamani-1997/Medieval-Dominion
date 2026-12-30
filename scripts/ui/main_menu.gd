class_name MainMenu
extends Control
## Title screen (M07): crest, New Game, Continue, Settings and Quit with icon-labelled buttons.
## New Game starts a fresh village; Continue restores the save file through GameSession.

signal start_new_game
signal continue_game
signal quit_requested

const MAIN_SCENE := "res://scenes/main.tscn"

## When false, buttons only emit signals (used by the headless UI test).
var change_scene_on_action: bool = true

var _menu_panel: PanelContainer
var _settings_panel: SettingsPanel
var _continue_button: Button


func _ready() -> void:
	UiTheme.apply(self)
	GameSettings.ensure_loaded()
	_build()
	refresh_continue_state()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = UiTheme.COLOR_BG
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var glow := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.34, 0.25, 0.15, 1.0))
	gradient.set_color(1, Color(0.06, 0.05, 0.04, 1.0))
	var glow_texture := GradientTexture2D.new()
	glow_texture.gradient = gradient
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.32)
	glow_texture.fill_to = Vector2(1.05, 1.05)
	glow_texture.width = 256
	glow_texture.height = 256
	glow.texture = glow_texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(header)
	var crest := UiIcons.icon_rect("crest", UiTheme.COLOR_ACCENT, 84.0)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header.add_child(crest)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Medieval Dominion"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	header.add_child(title)
	var subtitle := Label.new()
	subtitle.theme_type_variation = &"SubtitleLabel"
	subtitle.text = "Build a village. Raise a family. Keep the watch."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(subtitle)

	_menu_panel = PanelContainer.new()
	_menu_panel.theme_type_variation = &"OverlayPanel"
	_menu_panel.custom_minimum_size = Vector2(360.0, 0.0)
	_menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_menu_panel)
	var menu_box := VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 8)
	_menu_panel.add_child(menu_box)
	menu_box.add_child(_menu_button("new_game", "New Game", "Found a new village with four families",
		_on_new_game_pressed))
	_continue_button = _menu_button("continue", "Continue", "Load the last saved village",
		_on_continue_pressed)
	menu_box.add_child(_continue_button)
	menu_box.add_child(_menu_button("settings", "Settings", "Default speed, fullscreen and FPS counter",
		_on_settings_pressed))
	menu_box.add_child(HSeparator.new())
	menu_box.add_child(_menu_button("quit", "Quit", "Close the game", _on_quit_pressed))

	_settings_panel = SettingsPanel.new()
	_settings_panel.setup()
	_settings_panel.visible = false
	_settings_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settings_panel.closed.connect(_on_settings_closed)
	column.add_child(_settings_panel)

	var footer := Label.new()
	footer.theme_type_variation = &"MutedLabel"
	footer.text = "Medieval Dominion v0.1 — interface M07"
	footer.anchor_left = 0.0
	footer.anchor_top = 1.0
	footer.anchor_right = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = 14.0
	footer.offset_top = -30.0
	footer.offset_right = -14.0
	footer.offset_bottom = -10.0
	add_child(footer)


func _menu_button(icon_name: String, text: String, tooltip: String, handler: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"MenuActionButton"
	button.text = text
	UiIcons.set_button_icon(button, icon_name)
	button.expand_icon = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = tooltip
	button.pressed.connect(handler)
	button.name = "Menu%s" % text.to_pascal_case()
	return button


func refresh_continue_state() -> void:
	_continue_button.disabled = not SaveManager.has_save()
	_continue_button.tooltip_text = "Load the last saved village" if SaveManager.has_save() \
		else "No save file found yet"


func _on_new_game_pressed() -> void:
	GameSession.reset()
	start_new_game.emit()
	if change_scene_on_action and is_inside_tree():
		get_tree().change_scene_to_file(MAIN_SCENE)


func _on_continue_pressed() -> void:
	if not SaveManager.has_save():
		return
	GameSession.load_on_start = true
	continue_game.emit()
	if change_scene_on_action and is_inside_tree():
		get_tree().change_scene_to_file(MAIN_SCENE)


func _on_settings_pressed() -> void:
	_menu_panel.visible = false
	_settings_panel.visible = true


func _on_settings_closed() -> void:
	_settings_panel.visible = false
	_menu_panel.visible = true
	refresh_continue_state()


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if change_scene_on_action and is_inside_tree():
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE \
				and _settings_panel.visible:
			_on_settings_closed()
			get_viewport().set_input_as_handled()
