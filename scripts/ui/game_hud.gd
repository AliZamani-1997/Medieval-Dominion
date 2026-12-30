class_name GameHud
extends Control
## Icon-driven in-game HUD (M07): top bar with season, year, coins, population, soldiers
## and time controls; side tabs for the society and military panels; compact toast messages.

signal society_toggle_requested
signal military_toggle_requested
signal challenges_toggle_requested
signal production_toggle_requested
signal animals_toggle_requested

var _society: PopulationManager
var _military: MilitaryManager
var _time_controller: TimeController
var _weather: WeatherController = null
var _season_icon: TextureRect
var _season_label: Label
var _year_label: Label
var _progress: ProgressBar
var _weather_chip: PanelContainer
var _coins_chip: PanelContainer
var _pop_chip: PanelContainer
var _soldiers_chip: PanelContainer
var _fps_label: Label
var _pause_button: Button
var _speed_button: Button
var _end_season_button: Button
var _society_tab: Button
var _military_tab: Button
var _challenges_tab: Button
var _production_tab: Button
var _animals_tab: Button
var _toast: PanelContainer
var _toast_icon: TextureRect
var _toast_label: Label
var _toast_remaining: float = 0.0


func setup(society: PopulationManager, military: MilitaryManager, time_controller: TimeController,
		weather: WeatherController = null) -> void:
	_society = society
	_military = military
	_time_controller = time_controller
	_weather = weather
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if is_inside_tree():
		_fit_viewport()
		get_viewport().size_changed.connect(_fit_viewport)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	_build_bar()
	_build_tabs()
	_build_toast()
	_time_controller.pause_changed.connect(func(_paused: bool) -> void: refresh())
	_time_controller.time_scale_changed.connect(func(_scale: float) -> void: refresh())
	_time_controller.season_changed.connect(func(_index: int, _year: int) -> void: refresh())
	_society.state_changed.connect(refresh)
	_military.state_changed.connect(refresh)
	if _weather != null:
		_weather.weather_changed.connect(func(_w: StringName, _s: String) -> void: refresh())
	refresh()


func _fit_viewport() -> void:
	## Top-level HUD root under a CanvasLayer is sized explicitly to the viewport.
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _build_bar() -> void:
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"HudBar"
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 0.0
	bar.anchor_bottom = 0.0
	bar.offset_left = 0.0
	bar.offset_right = 0.0
	bar.offset_top = 0.0
	bar.offset_bottom = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)

	_season_icon = UiIcons.icon_rect("season_spring", UiTheme.season_color("SPRING"), 24.0)
	row.add_child(_season_icon)
	_season_label = Label.new()
	_season_label.theme_type_variation = &"HeadingLabel"
	row.add_child(_season_label)
	_year_label = Label.new()
	_year_label.theme_type_variation = &"MutedLabel"
	_year_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_year_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(130.0, 10.0)
	_progress.show_percentage = false
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.tooltip_text = "Season progress"
	row.add_child(_progress)
	_weather_chip = UiIcons.chip("season_summer", "Clear", UiTheme.COLOR_TEXT, "Weather")
	row.add_child(_weather_chip)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_coins_chip = UiIcons.chip("coin", "0.00", UiIcons.resource_color("coin"), "Treasury coins")
	row.add_child(_coins_chip)
	_pop_chip = UiIcons.chip("people", "0 / 20", UiTheme.COLOR_INFO, "Population / village goal")
	row.add_child(_pop_chip)
	_soldiers_chip = UiIcons.chip("soldier", "0", UiTheme.COLOR_ACCENT,
		"Active soldiers (professional + militia)")
	row.add_child(_soldiers_chip)

	_fps_label = Label.new()
	_fps_label.theme_type_variation = &"MutedLabel"
	_fps_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fps_label.visible = false
	row.add_child(_fps_label)

	_pause_button = UiIcons.icon_button("pause", "Pause / resume (Space)")
	_pause_button.pressed.connect(func() -> void: _time_controller.toggle_pause())
	row.add_child(_pause_button)

	_speed_button = Button.new()
	_speed_button.theme_type_variation = &"SmallButton"
	_speed_button.icon = UiIcons.texture("speed")
	_speed_button.expand_icon = true
	_speed_button.text = "1x"
	_speed_button.tooltip_text = "Time speed (T)"
	_speed_button.custom_minimum_size = Vector2(64.0, 34.0)
	_speed_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_button.pressed.connect(func() -> void: _time_controller.cycle_speed())
	row.add_child(_speed_button)

	_end_season_button = UiIcons.icon_button("clock", "End season now (N)")
	_end_season_button.pressed.connect(func() -> void: _time_controller.skip_season())
	row.add_child(_end_season_button)


func _build_tabs() -> void:
	var tabs := VBoxContainer.new()
	tabs.anchor_left = 0.0
	tabs.anchor_top = 0.0
	tabs.offset_left = 12.0
	tabs.offset_top = 66.0
	tabs.offset_right = 54.0
	tabs.offset_bottom = 222.0
	tabs.add_theme_constant_override("separation", 6)
	add_child(tabs)
	_society_tab = _make_tab("people", "Society panel (C)", func() -> void: society_toggle_requested.emit())
	tabs.add_child(_society_tab)
	_military_tab = _make_tab("soldier", "Military panel (M)", func() -> void: military_toggle_requested.emit())
	tabs.add_child(_military_tab)
	_challenges_tab = _make_tab("alert", "Challenges panel (K)", func() -> void: challenges_toggle_requested.emit())
	tabs.add_child(_challenges_tab)
	_production_tab = _make_tab("workshop", "Workshop panel (P)", func() -> void: production_toggle_requested.emit())
	tabs.add_child(_production_tab)
	_animals_tab = _make_tab("pack", "Animal panel (A)", func() -> void: animals_toggle_requested.emit())
	tabs.add_child(_animals_tab)


func _make_tab(icon_name: String, tooltip: String, handler: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"TabButton"
	button.toggle_mode = true
	button.icon = UiIcons.texture(icon_name)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(42.0, 42.0)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", 24)
	button.pressed.connect(handler)
	button.name = "Tab_%s" % icon_name
	return button


func _build_toast() -> void:
	# Bottom-centre toast holder; drawn above the panels (HUD z_index is raised in setup).
	var holder := CenterContainer.new()
	holder.name = "ToastHolder"
	holder.anchor_left = 0.0
	holder.anchor_right = 1.0
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 0.0
	holder.offset_right = 0.0
	holder.offset_top = -58.0
	holder.offset_bottom = -58.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_toast = PanelContainer.new()
	_toast.theme_type_variation = &"ToastPanel"
	_toast.custom_minimum_size = Vector2(420.0, 0.0)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	holder.add_child(_toast)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_toast.add_child(row)
	_toast_icon = UiIcons.icon_rect("info", UiTheme.COLOR_ACCENT, 18.0)
	row.add_child(_toast_icon)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_toast_label)


func show_message(text: String, icon_name: String = "info", duration: float = 6.0) -> void:
	## Compact toast replacing the old multi-line text log.
	_toast_icon.texture = UiIcons.texture(icon_name)
	_toast_icon.modulate = UiTheme.COLOR_ACCENT
	_toast_label.text = text
	_toast.visible = true
	_toast_remaining = duration


func set_panel_state(society_open: bool, military_open: bool, challenges_open: bool = false,
		production_open: bool = false, animals_open: bool = false) -> void:
	_society_tab.set_pressed_no_signal(society_open)
	_military_tab.set_pressed_no_signal(military_open)
	_challenges_tab.set_pressed_no_signal(challenges_open)
	_production_tab.set_pressed_no_signal(production_open)
	_animals_tab.set_pressed_no_signal(animals_open)


func refresh() -> void:
	if _society == null or _military == null or _time_controller == null:
		return
	var season := _time_controller.season_name()
	var season_color := UiTheme.season_color(season)
	_season_icon.texture = UiIcons.texture(UiIcons.season_icon(season))
	_season_icon.modulate = season_color
	_season_label.text = season.capitalize()
	_season_label.add_theme_color_override("font_color", season_color)
	_year_label.text = "Year %d" % _time_controller.year()
	_progress.value = _time_controller.season_progress() * 100.0
	UiIcons.set_chip(_coins_chip, SocietyPanel._format_coins(_society.treasury.balance("treasury")))
	UiIcons.set_chip(_pop_chip, "%d / %d" % [_society.population(), _society.population_goal()])
	UiIcons.set_chip(_soldiers_chip, "%d" % _military.active_count())
	_soldiers_chip.tooltip_text = "Active soldiers: %d professional, %d militia" % [
		_military.professional_count(), _military.militia_count()]
	if _weather != null:
		var weather_key := _weather.current_weather
		UiIcons.set_chip(_weather_chip, _weather.display_name())
		var weather_icon := _weather_chip.find_child("Icon_*", true, false) as TextureRect
		if weather_icon != null:
			weather_icon.texture = UiIcons.texture(UiIcons.weather_icon(weather_key))
			weather_icon.modulate = UiIcons.weather_color(weather_key)
		_weather_chip.tooltip_text = "Weather: %s (%s)" % [_weather.display_name(), _weather.current_season.capitalize()]
	var paused := _time_controller.paused
	_pause_button.icon = UiIcons.texture("play" if paused else "pause")
	_pause_button.tooltip_text = "Resume (Space)" if paused else "Pause (Space)"
	_speed_button.text = "%dx" % int(_time_controller.time_scale)


func _process(delta: float) -> void:
	if _toast != null and _toast.visible:
		_toast_remaining -= delta
		if _toast_remaining <= 0.0:
			_toast.visible = false
	if _fps_label != null:
		var show := GameSettings.show_fps
		_fps_label.visible = show
		if show:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
