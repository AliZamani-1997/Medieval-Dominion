class_name SettingsPanel
extends PanelContainer
## Settings card (M07): default game speed, fullscreen and FPS counter.
## Changes apply immediately and are persisted with GameSettings.

signal closed
signal settings_changed

var _speed_option: OptionButton
var _fullscreen_option: OptionButton
var _fps_option: OptionButton
var _quality_option: OptionButton
var _updating: bool = false


func setup() -> void:
	name = "SettingsPanel"
	theme_type_variation = &"OverlayPanel"
	custom_minimum_size = Vector2(400.0, 0.0)
	GameSettings.ensure_loaded()
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	root.add_child(title_row)
	title_row.add_child(UiIcons.icon_rect("settings", UiTheme.COLOR_ACCENT, 24.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Settings"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close settings (Esc)")
	close_button.pressed.connect(func() -> void: closed.emit())
	title_row.add_child(close_button)
	root.add_child(HSeparator.new())

	_speed_option = _add_option_row(root, "speed", "Default game speed",
		"Time scale applied when a new game starts or a save is loaded",
		GameSettings.SPEED_LABELS, GameSettings.default_speed_index, _on_speed_selected)
	_fullscreen_option = _add_option_row(root, "fullscreen", "Fullscreen",
		"Play in fullscreen window mode", ["Off", "On"],
		1 if GameSettings.fullscreen else 0, _on_fullscreen_selected)
	_fps_option = _add_option_row(root, "gauge", "FPS counter",
		"Show the frame rate in the HUD", ["Off", "On"],
		1 if GameSettings.show_fps else 0, _on_fps_selected)
	_quality_option = _add_option_row(root, "star", "Graphics quality",
		"Visual quality preset: shadows, grass, trees and weather particles",
		GameSettings.QUALITY_LABELS, GameSettings.graphics_quality, _on_quality_selected)

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.text = "Saved to user://settings.cfg"
	root.add_child(hint)


func _add_option_row(parent: VBoxContainer, icon_name: String, label_text: String, tooltip: String,
		items: Array, selected: int, handler: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.tooltip_text = tooltip
	parent.add_child(row)
	row.add_child(UiIcons.icon_rect(icon_name, UiTheme.COLOR_TEXT, 20.0))
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(110.0, 0.0)
	for index in items.size():
		option.add_item(str(items[index]), index)
	option.select(clampi(selected, 0, items.size() - 1))
	option.item_selected.connect(handler)
	row.add_child(option)
	return option


func _on_speed_selected(index: int) -> void:
	if _updating:
		return
	GameSettings.default_speed_index = clampi(index, 0, GameSettings.MAX_SPEED_INDEX)
	_commit()


func _on_fullscreen_selected(index: int) -> void:
	if _updating:
		return
	GameSettings.fullscreen = index == 1
	GameSettings.apply_display()
	_commit()


func _on_fps_selected(index: int) -> void:
	if _updating:
		return
	GameSettings.show_fps = index == 1
	_commit()


func _on_quality_selected(index: int) -> void:
	if _updating:
		return
	GameSettings.graphics_quality = clampi(index, 0, GameSettings.MAX_QUALITY_INDEX)
	_commit()


func _commit() -> void:
	GameSettings.save_settings()
	settings_changed.emit()
