class_name UiTheme
extends RefCounted
## Shared palette and code-built Theme for the M07 interface (menus, HUD, panels).
## Apply once per root Control; every child inherits the styles and type variations.

const COLOR_BG := Color("#15110d")
const COLOR_PANEL := Color(0.118, 0.094, 0.071, 0.95)
const COLOR_PANEL_LIGHT := Color(0.165, 0.133, 0.098, 0.96)
const COLOR_BORDER := Color("#6b5233")
const COLOR_BORDER_LIGHT := Color("#8f7046")
const COLOR_TEXT := Color("#f1e6cf")
const COLOR_MUTED := Color("#b9a888")
const COLOR_ACCENT := Color("#e0b45c")
const COLOR_GOOD := Color("#8fc07a")
const COLOR_WARN := Color("#e6a84a")
const COLOR_BAD := Color("#d86a5a")
const COLOR_INFO := Color("#7fb0d8")

const COLOR_BTN := Color("#33291d")
const COLOR_BTN_HOVER := Color("#43362a")
const COLOR_BTN_PRESSED := Color("#261e16")
const COLOR_BTN_DISABLED := Color("#221c16")


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 14

	# Labels and their variations.
	theme.set_color("font_color", "Label", COLOR_TEXT)
	theme.set_font_size("font_size", "Label", 14)
	_add_label_variation(theme, &"TitleLabel", COLOR_ACCENT, 30)
	_add_label_variation(theme, &"SubtitleLabel", COLOR_MUTED, 15)
	_add_label_variation(theme, &"HeadingLabel", COLOR_ACCENT, 15)
	_add_label_variation(theme, &"MutedLabel", COLOR_MUTED, 12)
	_add_label_variation(theme, &"ChipLabel", COLOR_TEXT, 13)
	_add_label_variation(theme, &"GoodLabel", COLOR_GOOD, 14)
	_add_label_variation(theme, &"WarnLabel", COLOR_WARN, 14)
	_add_label_variation(theme, &"BadLabel", COLOR_BAD, 14)

	# Panels and their variations.
	theme.set_stylebox("panel", "PanelContainer", _box(COLOR_PANEL, COLOR_BORDER, 8, 12, 10))
	_add_panel_variation(theme, &"CardPanel", _box(COLOR_PANEL, COLOR_BORDER, 8, 12, 10))
	_add_panel_variation(theme, &"HudBar", _hud_box())
	_add_panel_variation(theme, &"ChipPanel", _box(Color(0.22, 0.17, 0.12, 0.85), Color(0.42, 0.33, 0.22, 0.7), 5, 7, 3))
	_add_panel_variation(theme, &"ToastPanel", _box(Color(0.16, 0.12, 0.08, 0.94), COLOR_ACCENT, 6, 10, 5))
	_add_panel_variation(theme, &"OverlayPanel", _box(Color(0.10, 0.08, 0.06, 0.97), COLOR_BORDER_LIGHT, 10, 18, 16))
	_add_panel_variation(theme, &"SlotPanel", _box(Color(0.18, 0.145, 0.105, 0.92), Color(0.42, 0.33, 0.22, 0.75), 6, 10, 8))

	# Buttons.
	_add_button_styles(theme, "Button", _box(COLOR_BTN, COLOR_BORDER, 5, 12, 7), _box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 5, 12, 7),
		_box(COLOR_BTN_PRESSED, COLOR_ACCENT, 5, 12, 7), _box(COLOR_BTN_DISABLED, Color(0.3, 0.24, 0.18, 0.6), 5, 12, 7), 14)
	_add_button_styles(theme, "OptionButton", _box(COLOR_BTN, COLOR_BORDER, 5, 10, 6), _box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 5, 10, 6),
		_box(COLOR_BTN_PRESSED, COLOR_ACCENT, 5, 10, 6), _box(COLOR_BTN_DISABLED, Color(0.3, 0.24, 0.18, 0.6), 5, 10, 6), 13)
	_add_button_styles(theme, "CheckBox", _box(COLOR_BTN, COLOR_BORDER, 5, 10, 6), _box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 5, 10, 6),
		_box(COLOR_BTN_PRESSED, COLOR_ACCENT, 5, 10, 6), _box(COLOR_BTN_DISABLED, Color(0.3, 0.24, 0.18, 0.6), 5, 10, 6), 13)

	theme.set_type_variation(&"MenuActionButton", "Button")
	_add_button_styles(theme, "MenuActionButton", _box(COLOR_BTN, COLOR_BORDER, 6, 18, 12), _box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 6, 18, 12),
		_box(COLOR_BTN_PRESSED, COLOR_ACCENT, 6, 18, 12), _box(COLOR_BTN_DISABLED, Color(0.3, 0.24, 0.18, 0.6), 6, 18, 12), 18)
	theme.set_type_variation(&"IconButton", "Button")
	_add_button_styles(theme, "IconButton", _box(Color(0.2, 0.16, 0.11, 0.92), Color(0.4, 0.31, 0.2, 0.85), 5, 6, 6),
		_box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 5, 6, 6), _box(COLOR_BTN_PRESSED, COLOR_ACCENT, 5, 6, 6),
		_box(COLOR_BTN_DISABLED, Color(0.25, 0.2, 0.15, 0.5), 5, 6, 6), 13)
	theme.set_type_variation(&"TabButton", "Button")
	_add_button_styles(theme, "TabButton", _box(Color(0.16, 0.13, 0.09, 0.92), Color(0.36, 0.28, 0.18, 0.8), 6, 8, 8),
		_box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 6, 8, 8), _box(Color(0.3, 0.24, 0.15, 0.95), COLOR_ACCENT, 6, 8, 8),
		_box(COLOR_BTN_DISABLED, Color(0.25, 0.2, 0.15, 0.5), 6, 8, 8), 13)
	theme.set_type_variation(&"DangerButton", "Button")
	_add_button_styles(theme, "DangerButton", _box(Color(0.24, 0.15, 0.12, 0.92), Color(0.5, 0.28, 0.22, 0.85), 5, 8, 5),
		_box(Color(0.36, 0.18, 0.14, 0.95), COLOR_BAD, 5, 8, 5), _box(COLOR_BTN_PRESSED, COLOR_BAD, 5, 8, 5),
		_box(COLOR_BTN_DISABLED, Color(0.25, 0.2, 0.15, 0.5), 5, 8, 5), 13)
	theme.set_type_variation(&"SmallButton", "Button")
	_add_button_styles(theme, "SmallButton", _box(COLOR_BTN, COLOR_BORDER, 4, 8, 4), _box(COLOR_BTN_HOVER, COLOR_BORDER_LIGHT, 4, 8, 4),
		_box(COLOR_BTN_PRESSED, COLOR_ACCENT, 4, 8, 4), _box(COLOR_BTN_DISABLED, Color(0.3, 0.24, 0.18, 0.6), 4, 8, 4), 12)
	theme.set_constant("icon_max_width", "Button", 20)
	theme.set_constant("icon_max_width", "MenuActionButton", 24)
	theme.set_constant("icon_max_width", "IconButton", 20)
	theme.set_constant("icon_max_width", "TabButton", 22)
	theme.set_constant("icon_max_width", "SmallButton", 16)
	theme.set_constant("icon_max_width", "DangerButton", 16)
	theme.set_constant("h_separation", "Button", 8)

	# Dropdown menus.
	theme.set_stylebox("panel", "PopupMenu", _box(Color(0.13, 0.105, 0.08, 0.98), COLOR_BORDER_LIGHT, 6, 6, 6))
	theme.set_stylebox("hover", "PopupMenu", _box(Color(0.28, 0.22, 0.15, 0.95), COLOR_ACCENT, 4, 6, 4))
	theme.set_color("font_color", "PopupMenu", COLOR_TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	theme.set_font_size("font_size", "PopupMenu", 13)

	# Season progress bar.
	theme.set_stylebox("background", "ProgressBar", _box(Color(0.1, 0.08, 0.06, 0.9), Color(0.35, 0.28, 0.19, 0.8), 4, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(COLOR_ACCENT, COLOR_ACCENT, 4, 0, 0))
	theme.set_color("font_color", "ProgressBar", COLOR_TEXT)
	theme.set_font_size("font_size", "ProgressBar", 11)

	# Separators.
	var separator := StyleBoxLine.new()
	separator.color = Color(0.42, 0.33, 0.22, 0.55)
	separator.thickness = 1
	theme.set_stylebox("separator", "HSeparator", separator)
	theme.set_constant("separation", "HSeparator", 8)

	# Tooltips.
	theme.set_stylebox("panel", "TooltipPanel", _box(Color(0.08, 0.065, 0.05, 0.97), COLOR_BORDER_LIGHT, 4, 8, 5))
	theme.set_color("font_color", "TooltipLabel", COLOR_TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 13)
	return theme


static func apply(control: Control) -> void:
	control.theme = build()


static func readiness_color(state: StringName) -> Color:
	match state:
		&"READY":
			return COLOR_GOOD
		&"READY_WITH_LIMITATIONS", &"TRAINING", &"RESTING":
			return COLOR_WARN
		&"TEMPORARILY_UNAVAILABLE", &"RECOVERING", &"UNAVAILABLE":
			return COLOR_BAD
	return COLOR_MUTED


static func mood_color(value: float) -> Color:
	if value >= 60.0:
		return COLOR_GOOD
	if value >= 40.0:
		return COLOR_WARN
	return COLOR_BAD


static func season_color(season: String) -> Color:
	match season:
		"SPRING":
			return Color("#9ed08a")
		"SUMMER":
			return Color("#f2c65c")
		"AUTUMN":
			return Color("#e0964f")
		"WINTER":
			return Color("#9cc7e8")
	return COLOR_TEXT


static func _add_label_variation(theme: Theme, variation: StringName, color: Color, size: int) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_color("font_color", variation, color)
	theme.set_font_size("font_size", variation, size)


static func _add_panel_variation(theme: Theme, variation: StringName, style: StyleBoxFlat) -> void:
	theme.set_type_variation(variation, "PanelContainer")
	theme.set_stylebox("panel", variation, style)


static func _add_button_styles(theme: Theme, type_name: String, normal: StyleBoxFlat, hover: StyleBoxFlat,
		pressed: StyleBoxFlat, disabled: StyleBoxFlat, font_size: int) -> void:
	theme.set_stylebox("normal", type_name, normal)
	theme.set_stylebox("hover", type_name, hover)
	theme.set_stylebox("pressed", type_name, pressed)
	theme.set_stylebox("disabled", type_name, disabled)
	theme.set_stylebox("focus", type_name, _focus_box())
	theme.set_color("font_color", type_name, COLOR_TEXT)
	theme.set_color("font_hover_color", type_name, Color.WHITE)
	theme.set_color("font_pressed_color", type_name, COLOR_ACCENT)
	theme.set_color("font_focus_color", type_name, COLOR_TEXT)
	theme.set_color("font_disabled_color", type_name, COLOR_MUTED.darkened(0.3))
	theme.set_color("icon_normal_color", type_name, COLOR_TEXT)
	theme.set_color("icon_hover_color", type_name, Color.WHITE)
	theme.set_color("icon_pressed_color", type_name, COLOR_ACCENT)
	theme.set_color("icon_focus_color", type_name, COLOR_TEXT)
	theme.set_color("icon_disabled_color", type_name, COLOR_MUTED.darkened(0.35))
	theme.set_font_size("font_size", type_name, font_size)


static func _box(bg: Color, border: Color, radius: int, margin_h: int, margin_v: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	return box


static func _hud_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.055, 0.04, 0.93)
	box.border_color = COLOR_BORDER
	box.border_width_bottom = 2
	box.corner_radius_bottom_left = 6
	box.corner_radius_bottom_right = 6
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box


static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = COLOR_ACCENT
	box.set_border_width_all(2)
	box.set_corner_radius_all(5)
	return box
