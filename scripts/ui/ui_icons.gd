class_name UiIcons
extends RefCounted
## Icon catalog and small helpers for the icon-driven UI (M07).
## Every game icon comes from the owner-authored full-colour set in res://icons/items/
## (256x256 SVGs, never tinted). `OWNER_ICON_SLUGS` maps each UI icon name to its slug there;
## names whose slug is not delivered yet are requested in icons/WANTED.md and fall back to the
## monochrome placeholders in res://assets/ui/icons/ (64x64 white SVGs, tinted by the UI).

const ICON_DIR := "res://assets/ui/icons/"
const OWNER_DIR := "res://icons/items/"

## Every icon name the UI can ask for (65 names; each has a monochrome placeholder SVG).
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

## UI icon name -> slug in res://icons/items/ (owner-authored full-colour set).
## Mapped entries use existing item icons (goods, tools, gear). `ui_*` slugs are the UI
## chrome still to be drawn by the owner; they are listed in icons/WANTED.md and fall back to
## the monochrome placeholder until the SVG is added to icons/items/.
const OWNER_ICON_SLUGS: Dictionary = {
	# Resources and goods.
	"coin": "coin", "food": "food", "wood": "wood", "stone": "stone", "iron": "iron",
	"copper": "copper_ingot", "leather": "leather", "cloth": "cloth",
	# Jobs use their work tools.
	"job_farmer": "wheat", "job_woodcutter": "axe", "job_quarryman": "pickaxe",
	"job_builder": "hammer", "job_guard": "spear",
	# Soldiers, roles, combat gear and workshop symbols.
	"soldier": "bascinet", "militia": "club",
	"role_infantry": "sword", "role_archer": "bow", "role_scout": "dagger",
	"role_quartermaster": "ledger", "role_leader": "crown",
	"sword": "sword", "shield": "round_shield", "armor": "chainmail",
	"bolt": "arrows", "flame": "firewood", "workshop": "saw", "pack": "handcart",
	"house": "hearth",
	# UI chrome waiting for owner icons (see icons/WANTED.md).
	"mood": "ui_mood", "star": "ui_star", "people": "ui_people", "person": "ui_person",
	"job_idle": "ui_job_idle",
	"season_spring": "ui_season_spring", "season_summer": "ui_season_summer",
	"season_autumn": "ui_season_autumn", "season_winter": "ui_season_winter",
	"pause": "ui_pause", "play": "ui_play", "speed": "ui_speed", "clock": "ui_clock",
	"check": "ui_check", "alert": "ui_alert", "moon": "ui_moon", "target": "ui_target",
	"cross": "ui_cross",
	"new_game": "ui_new_game", "continue": "ui_continue", "save": "ui_save", "load": "ui_load",
	"settings": "ui_settings", "quit": "ui_quit", "back": "ui_back", "close": "ui_close",
	"menu": "ui_menu", "info": "ui_info", "crest": "ui_crest", "fullscreen": "ui_fullscreen",
	"gauge": "ui_gauge",
	"weather_cloud": "ui_weather_cloud", "weather_rain": "ui_weather_rain",
	"weather_fog": "ui_weather_fog", "weather_storm": "ui_weather_storm",
	"church": "ui_church", "school": "ui_school", "healer": "ui_healer",
}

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
	"food": "food", "wood": "wood", "stone": "stone", "iron": "iron", "copper": "copper",
	"leather": "leather", "cloth": "cloth",
}
const RESOURCE_COLORS: Dictionary = {
	"food": Color("#e6c26a"), "wood": Color("#b98a5a"), "stone": Color("#b9b3a6"),
	"iron": Color("#a9bccf"), "copper": Color("#d08a4a"), "leather": Color("#c98f5c"),
	"cloth": Color("#c9a6c4"), "coin": Color("#f0c868"),
}

static var _cache: Dictionary = {}
static var _owner_paths: Dictionary = {}


static func owner_path(icon_name: String) -> String:
	## Path of the owner-authored full-colour icon for this UI icon name, or "" when the icon
	## is not mapped or its SVG has not been delivered yet (pending in icons/WANTED.md).
	if _owner_paths.has(icon_name):
		return _owner_paths[icon_name]
	var path := ""
	var slug := str(OWNER_ICON_SLUGS.get(icon_name, ""))
	if slug != "":
		var candidate := "%s%s.svg" % [OWNER_DIR, slug]
		if ResourceLoader.exists(candidate):
			path = candidate
	_owner_paths[icon_name] = path
	return path


static func owner_slug(icon_name: String) -> String:
	## Slug in res://icons/items/ that this UI icon name maps to (delivered or pending).
	return str(OWNER_ICON_SLUGS.get(icon_name, ""))


static func uses_owner_icon(icon_name: String) -> bool:
	## True when the icon is served from res://icons/items/ (full colour, never tinted).
	return owner_path(icon_name) != ""


static func pending_owner_icons() -> Array[String]:
	## Catalog icon names whose owner icon is still missing (requested in icons/WANTED.md).
	var pending: Array[String] = []
	for icon_name in CATALOG:
		if not uses_owner_icon(icon_name):
			pending.append(icon_name)
	return pending


static func texture(icon_name: String) -> Texture2D:
	if _cache.has(icon_name):
		return _cache[icon_name]
	var path := owner_path(icon_name)
	if path == "":
		path = "%s%s.svg" % [ICON_DIR, icon_name]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[icon_name] = tex
	return tex


static func has_icon(icon_name: String) -> bool:
	return texture(icon_name) != null


static func tint_for(icon_name: String, color: Color) -> Color:
	## Owner full-colour icons keep their own colours; monochrome placeholders take the tint.
	return Color.WHITE if uses_owner_icon(icon_name) else color


static func apply_color(rect: TextureRect, icon_name: String, color: Color = Color.WHITE) -> void:
	## Sets texture and tint of an icon rect (for icons that change at runtime).
	rect.texture = texture(icon_name)
	rect.modulate = tint_for(icon_name, color)


static func icon_rect(icon_name: String, color: Color = Color.WHITE, size: float = 20.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(icon_name)
	rect.modulate = tint_for(icon_name, color)
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.name = "Icon_%s" % icon_name
	return rect


static func set_button_icon(button: Button, icon_name: String, color: Color = UiTheme.COLOR_TEXT) -> void:
	## Assigns an icon to a button with the right tint rules: owner icons stay full colour,
	## monochrome placeholders take the tint states.
	button.icon = texture(icon_name)
	if uses_owner_icon(icon_name):
		button.add_theme_color_override("icon_normal_color", Color.WHITE)
		button.add_theme_color_override("icon_hover_color", Color.WHITE)
		button.add_theme_color_override("icon_pressed_color", Color.WHITE)
		button.add_theme_color_override("icon_focus_color", Color.WHITE)
		button.add_theme_color_override("icon_disabled_color", Color(1.0, 1.0, 1.0, 0.4))
	else:
		button.add_theme_color_override("icon_normal_color", color)
		button.add_theme_color_override("icon_hover_color", color.lightened(0.25))
		button.add_theme_color_override("icon_pressed_color", UiTheme.COLOR_ACCENT)
		button.add_theme_color_override("icon_focus_color", color)
		button.add_theme_color_override("icon_disabled_color", color.darkened(0.55))


static func icon_button(icon_name: String, tooltip: String = "", color: Color = UiTheme.COLOR_TEXT,
		size: float = 20.0) -> Button:
	## Icon-only button with a tooltip and tinted (placeholder) or full-colour icon states.
	var button := Button.new()
	button.theme_type_variation = &"IconButton"
	button.expand_icon = true
	button.custom_minimum_size = Vector2(36.0, 36.0)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", int(size))
	set_button_icon(button, icon_name, color)
	button.name = "Btn_%s" % icon_name
	return button


static func small_icon_button(icon_name: String, tooltip: String = "", variation: StringName = &"SmallButton",
		color: Color = UiTheme.COLOR_TEXT, size: float = 16.0) -> Button:
	## Compact labelled-by-icon button used inside panel rows.
	var button := Button.new()
	button.theme_type_variation = variation
	button.expand_icon = true
	button.custom_minimum_size = Vector2(32.0, 26.0)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", int(size))
	set_button_icon(button, icon_name, color)
	button.name = "Btn_%s" % icon_name
	return button


static func chip(icon_name: String, text: String, icon_color: Color = UiTheme.COLOR_TEXT,
		tooltip: String = "") -> PanelContainer:
	## Small rounded icon + value chip (HUD counters, panel stats).
	var panel := _chip_panel(tooltip)
	var row := panel.get_child(0) as HBoxContainer
	row.add_child(icon_rect(icon_name, icon_color, 18.0))
	_add_chip_value(row, text)
	return panel


static func chip_texture(texture: Texture2D, text: String, tooltip: String = "") -> PanelContainer:
	## Chip with an explicit full-colour item texture (untinted), e.g. a good or animal icon.
	var panel := _chip_panel(tooltip)
	var row := panel.get_child(0) as HBoxContainer
	var rect := TextureRect.new()
	rect.texture = texture
	rect.modulate = Color.WHITE
	rect.custom_minimum_size = Vector2(18.0, 18.0)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rect)
	_add_chip_value(row, text)
	return panel


static func _chip_panel(tooltip: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ChipPanel"
	panel.tooltip_text = tooltip
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	return panel


static func _add_chip_value(row: HBoxContainer, text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"ChipLabel"
	label.text = text
	label.name = "Value"
	row.add_child(label)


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
