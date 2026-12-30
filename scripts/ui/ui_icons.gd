class_name UiIcons
extends RefCounted
## Icon catalog and small helpers for the icon-driven UI (M07).
## Icons are 64x64 white SVGs in res://assets/ui/icons/; tint them with modulate or icon colors.

const ICON_DIR := "res://assets/ui/icons/"

## Every icon file shipped in res://assets/ui/icons/<name>.svg.
const CATALOG: Array[String] = [
	"coin", "food", "wood", "stone", "iron", "leather", "cloth", "mood", "house", "star",
	"people", "person", "job_farmer", "job_woodcutter", "job_quarryman", "job_builder",
	"job_guard", "job_idle", "season_spring", "season_summer", "season_autumn", "season_winter",
	"pause", "play", "speed", "clock", "soldier", "militia", "role_infantry", "role_archer",
	"role_scout", "role_quartermaster", "role_leader", "check", "alert", "moon", "target",
	"cross", "workshop", "sword", "shield", "armor", "pack", "flame", "bolt", "new_game",
	"continue", "save", "load", "settings", "quit", "back", "close", "menu", "info", "crest",
	"fullscreen", "gauge", "weather_cloud", "weather_rain", "weather_fog", "weather_storm",
	"church", "school", "healer",
]

const SERVICE_ICONS: Dictionary = {
	&"school": "school", &"church": "church", &"healer": "healer",
}

const JOB_ICONS: Dictionary = {
	&"farmer": "job_farmer", &"woodcutter": "job_woodcutter", &"quarryman": "job_quarryman",
	&"builder": "job_builder", &"guard": "job_guard",
}
const ROLE_ICONS: Dictionary = {
	&"role_infantry": "role_infantry", &"role_archer": "role_archer", &"role_sentinel": "shield",
	&"role_scout": "role_scout", &"role_quartermaster": "role_quartermaster",
	&"role_leader": "role_leader",
}
const SEASON_ICONS: Dictionary = {
	"SPRING": "season_spring", "SUMMER": "season_summer",
	"AUTUMN": "season_autumn", "WINTER": "season_winter",
}
const WEATHER_ICONS: Dictionary = {
	&"CLEAR": "season_summer", &"CLOUDY": "weather_cloud", &"RAIN": "weather_rain",
	&"HEAVY_RAIN": "weather_storm", &"FOG": "weather_fog", &"SNOW": "season_winter",
	&"SNOWSTORM": "weather_storm",
}
const WEATHER_COLORS: Dictionary = {
	&"CLEAR": Color("#f2c65c"), &"CLOUDY": Color("#b9c2cc"), &"RAIN": Color("#8fb4d8"),
	&"HEAVY_RAIN": Color("#6f93bd"), &"FOG": Color("#c4c9cf"), &"SNOW": Color("#b8d8f0"),
	&"SNOWSTORM": Color("#d9e6f5"),
}
const READINESS_ICONS: Dictionary = {
	&"READY": "check", &"READY_WITH_LIMITATIONS": "alert", &"RESTING": "moon",
	&"TRAINING": "target", &"TEMPORARILY_UNAVAILABLE": "clock", &"RECOVERING": "flame",
	&"UNAVAILABLE": "cross",
}
const ACTIVITY_ICONS: Dictionary = {
	&"SLEEPING": "moon", &"WAKING": "season_spring", &"EATING": "food",
	&"PREPARING_FOR_WORK": "pack", &"TRAVELLING": "continue", &"WORKING": "job_builder",
	&"RESTING": "moon", &"SOCIALIZING": "people", &"HOUSEHOLD_TASK": "house",
	&"SHOPPING": "coin", &"WORSHIP": "star", &"SICK": "cross", &"UNEMPLOYED": "job_idle",
	&"IDLE": "job_idle", &"STUDYING": "school", &"WAITING": "clock",
	&"SHELTERING": "house", &"FIGHTING": "sword",
}
const RESOURCE_ICONS: Dictionary = {
	"food": "food", "wood": "wood", "stone": "stone", "iron": "iron",
	"leather": "leather", "cloth": "cloth",
}
const RESOURCE_COLORS: Dictionary = {
	"food": Color("#e6c26a"), "wood": Color("#b98a5a"), "stone": Color("#b9b3a6"),
	"iron": Color("#a9bccf"), "leather": Color("#c98f5c"), "cloth": Color("#c9a6c4"),
	"coin": Color("#f0c868"),
}

static var _cache: Dictionary = {}


static func texture(icon_name: String) -> Texture2D:
	if _cache.has(icon_name):
		return _cache[icon_name]
	var path := "%s%s.svg" % [ICON_DIR, icon_name]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[icon_name] = tex
	return tex


static func has_icon(icon_name: String) -> bool:
	return texture(icon_name) != null


static func icon_rect(icon_name: String, color: Color = Color.WHITE, size: float = 20.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(icon_name)
	rect.modulate = color
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.name = "Icon_%s" % icon_name
	return rect


static func icon_button(icon_name: String, tooltip: String = "", color: Color = UiTheme.COLOR_TEXT,
		size: float = 20.0) -> Button:
	## Icon-only button with a tooltip and tinted icon states.
	var button := Button.new()
	button.theme_type_variation = &"IconButton"
	button.icon = texture(icon_name)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(36.0, 36.0)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", int(size))
	button.add_theme_color_override("icon_normal_color", color)
	button.add_theme_color_override("icon_hover_color", color.lightened(0.25))
	button.add_theme_color_override("icon_pressed_color", UiTheme.COLOR_ACCENT)
	button.add_theme_color_override("icon_focus_color", color)
	button.add_theme_color_override("icon_disabled_color", color.darkened(0.55))
	button.name = "Btn_%s" % icon_name
	return button


static func small_icon_button(icon_name: String, tooltip: String = "", variation: StringName = &"SmallButton",
		color: Color = UiTheme.COLOR_TEXT, size: float = 16.0) -> Button:
	## Compact labelled-by-icon button used inside panel rows.
	var button := Button.new()
	button.theme_type_variation = variation
	button.icon = texture(icon_name)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(32.0, 26.0)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", int(size))
	button.add_theme_color_override("icon_normal_color", color)
	button.add_theme_color_override("icon_hover_color", color.lightened(0.25))
	button.add_theme_color_override("icon_pressed_color", UiTheme.COLOR_ACCENT)
	button.add_theme_color_override("icon_focus_color", color)
	button.add_theme_color_override("icon_disabled_color", color.darkened(0.55))
	button.name = "Btn_%s" % icon_name
	return button


static func chip(icon_name: String, text: String, icon_color: Color = UiTheme.COLOR_TEXT,
		tooltip: String = "") -> PanelContainer:
	## Small rounded icon + value chip (HUD counters, panel stats).
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ChipPanel"
	panel.tooltip_text = tooltip
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	row.add_child(icon_rect(icon_name, icon_color, 18.0))
	var label := Label.new()
	label.theme_type_variation = &"ChipLabel"
	label.text = text
	label.name = "Value"
	row.add_child(label)
	return panel


static func set_chip(chip_panel: PanelContainer, text: String) -> void:
	var label := chip_panel.find_child("Value", true, false) as Label
	if label != null:
		label.text = text


static func job_icon(job_id: StringName) -> String:
	return str(JOB_ICONS.get(job_id, "job_idle"))


static func role_icon(role_id: StringName) -> String:
	return str(ROLE_ICONS.get(role_id, "person"))


static func season_icon(season: String) -> String:
	return str(SEASON_ICONS.get(season, "season_spring"))


static func weather_icon(weather: StringName) -> String:
	return str(WEATHER_ICONS.get(weather, "season_summer"))


static func weather_color(weather: StringName) -> Color:
	return WEATHER_COLORS.get(weather, UiTheme.COLOR_TEXT)


static func readiness_icon(state: StringName) -> String:
	return str(READINESS_ICONS.get(state, "alert"))


static func activity_icon(activity: StringName) -> String:
	return str(ACTIVITY_ICONS.get(activity, "person"))


static func resource_icon(good: String) -> String:
	return str(RESOURCE_ICONS.get(good, "pack"))


static func resource_color(good: String) -> Color:
	return RESOURCE_COLORS.get(good, UiTheme.COLOR_TEXT)
