extends SceneTree
## Headless UI checks for M07: icon catalog, theme, settings, main menu, HUD, icon panels,
## pause menu and the full main scene flow (Esc, tabs, save/load, continue).
## Run: godot --headless --path . --script res://tests/test_ui.gd

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


# ------------------------------------------------------------------ helpers

func backup_save() -> Variant:
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		return FileAccess.get_file_as_bytes(SaveManager.SAVE_PATH)
	return null


func restore_save(backup: Variant) -> void:
	if backup == null:
		if FileAccess.file_exists(SaveManager.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
		return
	DirAccess.make_dir_recursive_absolute(SaveManager.SAVE_DIR)
	var file := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_buffer(backup)
		file.close()


func _collect_rows(node: Node, key: String, out: Array) -> void:
	for child in node.get_children():
		if child.has_meta(key):
			out.append(child)
		_collect_rows(child, key, out)


func rows_with_meta(node: Node, key: String) -> Array:
	var result: Array = []
	_collect_rows(node, key, result)
	return result


func row_with_meta(node: Node, key: String, value: int) -> Node:
	for row in rows_with_meta(node, key):
		if int(row.get_meta(key)) == value:
			return row
	return null


func count_icon_rects(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is TextureRect:
			count += 1
		count += count_icon_rects(child)
	return count


func find_label_with_text(node: Node, text: String) -> Label:
	for child in node.get_children():
		if child is Label and (child as Label).text == text:
			return child
		var found := find_label_with_text(child, text)
		if found != null:
			return found
	return null


func find_button_with_text(node: Node, text: String) -> Button:
	for child in node.get_children():
		if child is Button and (child as Button).text == text:
			return child
		var found := find_button_with_text(child, text)
		if found != null:
			return found
	return null


func collect_buttons_with_text(node: Node, text: String, out: Array) -> void:
	for child in node.get_children():
		if child is Button and (child as Button).text == text:
			out.append(child)
		collect_buttons_with_text(child, text, out)


func collect_option_buttons(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is OptionButton:
			out.append(child)
		collect_option_buttons(child, out)


func find_toast(node: Node) -> PanelContainer:
	for child in node.get_children():
		if child is PanelContainer and (child as Control).theme_type_variation == &"ToastPanel":
			return child
		var found := find_toast(child)
		if found != null:
			return found
	return null


func icon_buttons_have_tooltips(node: Node) -> bool:
	for child in node.get_children():
		if child is Button:
			var button := child as Button
			if button.icon != null and button.text == "" and button.tooltip_text == "":
				print("  missing tooltip on ", button.name)
				return false
		if not icon_buttons_have_tooltips(child):
			return false
	return true


# ------------------------------------------------------------------ 1. icons and theme

func test_icons_and_theme() -> void:
	check(UiIcons.CATALOG.size() == 65, "icon catalog lists 65 icons (%d)" % UiIcons.CATALOG.size())
	var missing: Array[String] = []
	for icon_name in UiIcons.CATALOG:
		var texture := UiIcons.texture(icon_name)
		if texture == null or texture.get_width() < 16 or texture.get_height() < 16:
			missing.append(icon_name)
	check(missing.is_empty(), "every catalog icon loads as a texture%s" % ("" if missing.is_empty() else ": " + str(missing)))
	# Monochrome placeholder folder: exactly the catalogued names (fallback for pending owner icons).
	var files := DirAccess.get_files_at(UiIcons.ICON_DIR)
	var on_disk := 0
	var uncatalogued: Array[String] = []
	for file_name in files:
		if not file_name.ends_with(".svg"):
			continue
		on_disk += 1
		var icon_name := file_name.trim_suffix(".svg")
		if not UiIcons.CATALOG.has(icon_name):
			uncatalogued.append(icon_name)
	check(on_disk == UiIcons.CATALOG.size(), "placeholder folder holds exactly the catalogued SVGs (%d)" % on_disk)
	check(uncatalogued.is_empty(), "no uncatalogued placeholder files exist%s" % ("" if uncatalogued.is_empty() else ": " + str(uncatalogued)))
	# Every UI icon name maps to a slug in the owner icon folder (icons/items/).
	var unmapped: Array[String] = []
	for icon_name in UiIcons.CATALOG:
		if UiIcons.owner_slug(icon_name) == "":
			unmapped.append(icon_name)
	check(unmapped.is_empty(), "every catalog icon maps to an icons/items slug%s" % ("" if unmapped.is_empty() else ": " + str(unmapped)))
	check(UiIcons.owner_slug("copper") == "copper_ingot", "copper resource maps to the copper_ingot icon")
	# Icons with an existing owner SVG are served from icons/items/ (full colour, untinted).
	var owner_names: Array[String] = ["coin", "food", "wood", "stone", "iron", "copper", "leather", "cloth",
		"job_farmer", "job_woodcutter", "job_quarryman", "job_builder", "job_guard",
		"soldier", "militia", "role_infantry", "role_archer", "role_scout", "role_quartermaster",
		"role_leader", "sword", "shield", "armor", "bolt", "flame", "workshop", "pack", "house"]
	var owner_ok := true
	for icon_name in owner_names:
		var tex := UiIcons.texture(icon_name)
		if not UiIcons.uses_owner_icon(icon_name) or tex == null or not tex.resource_path.begins_with(UiIcons.OWNER_DIR):
			owner_ok = false
			print("  not served from icons/items: ", icon_name)
	check(owner_ok, "goods, jobs, roles, gear and house icons come from icons/items/ (%d names)" % owner_names.size())
	# Pending UI icons fall back to the monochrome placeholders and are listed in icons/WANTED.md.
	var pending := UiIcons.pending_owner_icons()
	var pending_ok := true
	var wanted_missing: Array[String] = []
	var wanted_text := FileAccess.get_file_as_string("res://icons/WANTED.md")
	for icon_name in pending:
		var tex := UiIcons.texture(icon_name)
		if tex == null or not tex.resource_path.begins_with(UiIcons.ICON_DIR):
			pending_ok = false
		var slug := UiIcons.owner_slug(icon_name)
		if slug == "" or wanted_text.find(slug) < 0:
			wanted_missing.append(icon_name)
	check(pending_ok, "pending UI icons use the placeholder folder (%d pending)" % pending.size())
	check(wanted_missing.is_empty(), "every pending UI icon is listed in icons/WANTED.md%s" % ("" if wanted_missing.is_empty() else ": " + str(wanted_missing)))
	check(pending.has("close") and pending.has("pause") and pending.has("season_winter") and pending.has("church"),
		"UI chrome without an item equivalent is pending (close, pause, season, church)")
	check(not pending.has("coin") and not pending.has("sword") and not pending.has("soldier"),
		"icons with an item equivalent are not pending")
	check(UiIcons.job_icon(&"farmer") == "job_farmer" and UiIcons.job_icon(&"unknown") == "job_idle", "job id maps to its icon with an idle fallback")
	check(UiIcons.season_icon("WINTER") == "season_winter" and UiIcons.role_icon(&"role_sentinel") == "shield", "season and role ids map to icons")
	check(UiIcons.readiness_icon(&"READY") == "check" and UiIcons.readiness_icon(&"RESTING") == "moon", "readiness states map to icons")
	check(UiIcons.activity_icon(&"SLEEPING") == "moon" and UiIcons.resource_icon("iron") == "iron", "activity and resource ids map to icons")
	check(UiIcons.resource_icon("copper") == "copper" and UiIcons.uses_owner_icon("copper"), "copper resource icon is the owner copper ingot")
	# Full-colour owner icons are never tinted; monochrome placeholders take the tint.
	var coin_rect := UiIcons.icon_rect("coin", Color("#f0c868"), 18.0)
	check(coin_rect.texture == UiIcons.texture("coin") and coin_rect.modulate == Color.WHITE
		and coin_rect.custom_minimum_size == Vector2(18, 18), "icon_rect keeps a full-colour icon untinted")
	var close_rect := UiIcons.icon_rect("close", Color("#f0c868"), 18.0)
	check(close_rect.texture == UiIcons.texture("close") and close_rect.modulate == Color("#f0c868"),
		"icon_rect tints a placeholder icon with the given colour")
	var button := UiIcons.icon_button("close", "Close panel")
	check(button.icon == UiIcons.texture("close") and button.tooltip_text == "Close panel" and button.text == "",
		"icon_button builds an icon-only button with a tooltip")
	check(button.get_theme_color("icon_normal_color") == UiTheme.COLOR_TEXT, "placeholder icon button keeps the tinted icon states")
	var sword_button := UiIcons.icon_button("sword", "To arms")
	check(sword_button.icon == UiIcons.texture("sword")
		and sword_button.get_theme_color("icon_normal_color") == Color.WHITE
		and sword_button.get_theme_color("icon_pressed_color") == Color.WHITE,
		"owner icon button keeps its full colours in every state")
	var small := UiIcons.small_icon_button("target", "Drill", &"SmallButton", UiTheme.COLOR_TEXT, 16.0)
	check(small.icon == UiIcons.texture("target") and small.tooltip_text == "Drill" and small.theme_type_variation == &"SmallButton", "small_icon_button builds a compact icon button")
	var chip := UiIcons.chip("coin", "12.50", UiTheme.COLOR_ACCENT, "Treasury")
	UiIcons.set_chip(chip, "13.00")
	var value_label := chip.find_child("Value", true, false) as Label
	check(value_label != null and value_label.text == "13.00" and chip.tooltip_text == "Treasury", "chip shows an icon + value and updates its text")
	check(count_icon_rects(chip) == 1, "chip contains one icon")
	var coin_chip_icon := chip.find_child("Icon_coin", true, false) as TextureRect
	check(coin_chip_icon != null and coin_chip_icon.modulate == Color.WHITE, "chip shows a full-colour coin icon untinted")
	var pending_chip := UiIcons.chip("people", "8 / 20", UiTheme.COLOR_INFO, "Population")
	var people_chip_icon := pending_chip.find_child("Icon_people", true, false) as TextureRect
	check(people_chip_icon != null and people_chip_icon.modulate == UiTheme.COLOR_INFO, "chip tints a placeholder icon")
	var wheat_tex := ItemIconCatalog.texture_for(&"wheat", "crop")
	check(wheat_tex != null, "owner item texture loads for chip_texture")
	var item_chip := UiIcons.chip_texture(wheat_tex, "30", "Wheat stock")
	check(count_icon_rects(item_chip) == 1 and (item_chip.find_child("Value", true, false) as Label).text == "30",
		"chip_texture builds a chip around an owner item texture")
	var theme := UiTheme.build()
	check(theme.has_stylebox("panel", "PanelContainer") and theme.has_stylebox("normal", "Button"), "theme defines panel and button styles")
	check(theme.get_type_variation_base(&"CardPanel") == &"PanelContainer" and theme.get_type_variation_base(&"HudBar") == &"PanelContainer", "theme registers panel type variations")
	check(theme.get_type_variation_base(&"IconButton") == &"Button" and theme.get_type_variation_base(&"MenuActionButton") == &"Button", "theme registers button type variations")
	check(theme.has_stylebox("panel", "TooltipPanel") and theme.has_color("font_color", "TooltipLabel"), "theme styles tooltips")
	check(UiTheme.readiness_color(&"READY") == UiTheme.COLOR_GOOD and UiTheme.readiness_color(&"UNAVAILABLE") == UiTheme.COLOR_BAD, "readiness colors map to good/warn/bad")
	check(UiTheme.mood_color(70.0) == UiTheme.COLOR_GOOD and UiTheme.mood_color(45.0) == UiTheme.COLOR_WARN and UiTheme.mood_color(20.0) == UiTheme.COLOR_BAD, "mood colors follow satisfaction thresholds")
	check(UiTheme.season_color("WINTER") != UiTheme.season_color("SUMMER"), "seasons have distinct accent colors")


# ------------------------------------------------------------------ 2. settings and time speed

func test_settings_and_speed() -> void:
	var temp_path := "user://test_ui_settings.cfg"
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	GameSettings.load_settings(temp_path)
	check(GameSettings.default_speed_index == 0 and not GameSettings.fullscreen and not GameSettings.show_fps
		and GameSettings.graphics_quality == 2, "missing settings file falls back to defaults")
	GameSettings.default_speed_index = 2
	GameSettings.fullscreen = true
	GameSettings.show_fps = true
	GameSettings.graphics_quality = 1
	check(GameSettings.save_settings(temp_path) == OK, "settings save to disk")
	GameSettings.default_speed_index = 0
	GameSettings.fullscreen = false
	GameSettings.show_fps = false
	GameSettings.graphics_quality = 2
	GameSettings.load_settings(temp_path)
	check(GameSettings.default_speed_index == 2 and GameSettings.fullscreen and GameSettings.show_fps
		and GameSettings.graphics_quality == 1, "settings round-trip through ConfigFile")
	GameSettings.graphics_quality = 2
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	GameSettings.load_settings()
	var clock := TimeController.new()
	clock.set_speed_index(2)
	check(clock.time_scale == 4.0 and clock.speed_index() == 2, "time controller speed index 2 is 4x")
	clock.cycle_speed()
	check(clock.time_scale == 1.0 and clock.speed_index() == 0, "cycling speed wraps from 4x back to 1x")
	clock.set_speed_index(99)
	check(clock.speed_index() == 2, "speed index clamps to the available steps")
	clock.free()


# ------------------------------------------------------------------ 3. main menu

func test_main_menu() -> void:
	var backup: Variant = backup_save()
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
	var original_settings := [GameSettings.default_speed_index, GameSettings.fullscreen, GameSettings.show_fps,
		GameSettings.graphics_quality]
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := packed.instantiate() as MainMenu
	root.add_child(menu)
	await process_frame
	menu.change_scene_on_action = false
	var new_button := menu.find_child("MenuNewGame", true, false) as Button
	var continue_button := menu.find_child("MenuContinue", true, false) as Button
	var settings_button := menu.find_child("MenuSettings", true, false) as Button
	var quit_button := menu.find_child("MenuQuit", true, false) as Button
	check(new_button != null and continue_button != null and settings_button != null and quit_button != null,
		"main menu builds New Game, Continue, Settings and Quit buttons")
	check(new_button.icon != null and continue_button.icon != null and settings_button.icon != null
		and quit_button.icon != null, "every main menu button has an icon")
	check(new_button.tooltip_text != "" and settings_button.tooltip_text != "", "main menu buttons carry tooltips")
	check(menu.theme != null, "main menu applies the shared UI theme")
	check(find_label_with_text(menu, "Medieval Dominion") != null, "main menu shows the game title")
	check(continue_button.disabled, "Continue is disabled when no save exists")
	var events: Array[String] = []
	menu.start_new_game.connect(func() -> void: events.append("new"))
	menu.continue_game.connect(func() -> void: events.append("continue"))
	menu.quit_requested.connect(func() -> void: events.append("quit"))
	continue_button.pressed.emit()
	check(events.is_empty() and not GameSession.load_on_start, "Continue without a save does nothing")
	GameSession.load_on_start = true
	new_button.pressed.emit()
	check(events == ["new"] and not GameSession.load_on_start, "New Game emits its signal and clears the load flag")
	SaveManager.save_game({"season_index": 1, "society": {}, "military": {}})
	menu.refresh_continue_state()
	check(not continue_button.disabled, "Continue is enabled once a save exists")
	continue_button.pressed.emit()
	check(events.has("continue") and GameSession.load_on_start, "Continue emits its signal and requests loading the save")
	settings_button.pressed.emit()
	var settings_panel := menu.find_child("SettingsPanel", true, false) as SettingsPanel
	var menu_panel := new_button.get_parent().get_parent() as Control
	check(settings_panel != null and settings_panel.visible, "Settings opens the settings card")
	check(not menu_panel.visible, "menu card is hidden while settings are open")
	var options: Array = []
	collect_option_buttons(settings_panel, options)
	check(options.size() == 4, "settings card has speed, fullscreen, FPS and graphics quality selectors")
	(options[0] as OptionButton).select(2)
	(options[0] as OptionButton).item_selected.emit(2)
	check(GameSettings.default_speed_index == 2, "speed selector updates the default speed setting")
	(options[1] as OptionButton).select(1)
	(options[1] as OptionButton).item_selected.emit(1)
	check(GameSettings.fullscreen, "fullscreen selector updates the setting")
	(options[2] as OptionButton).select(1)
	(options[2] as OptionButton).item_selected.emit(1)
	check(GameSettings.show_fps, "FPS selector updates the setting")
	(options[3] as OptionButton).select(0)
	(options[3] as OptionButton).item_selected.emit(0)
	check(GameSettings.graphics_quality == 0, "graphics quality selector updates the preset")
	var settings_close := settings_panel.find_child("Btn_close", true, false) as Button
	check(settings_close != null and settings_close.tooltip_text != "", "settings close button has a tooltip")
	settings_close.pressed.emit()
	check(not settings_panel.visible and menu_panel.visible, "closing settings returns to the menu card")
	quit_button.pressed.emit()
	check(events.has("quit"), "Quit emits quit_requested")
	menu.queue_free()
	await process_frame
	GameSettings.default_speed_index = original_settings[0]
	GameSettings.fullscreen = original_settings[1]
	GameSettings.show_fps = original_settings[2]
	GameSettings.graphics_quality = original_settings[3]
	GameSettings.save_settings()
	GameSession.reset()
	restore_save(backup)


# ------------------------------------------------------------------ 4. HUD, panels and pause menu

func test_hud_panels_and_pause_menu() -> void:
	var society := PopulationManager.new()
	society.setup(1, true)
	var military := MilitaryManager.new()
	military.setup(society, 1, true)
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(1)
	weather.set_weather(WeatherController.RAIN, "SPRING")
	var clock := TimeController.new()
	root.add_child(clock)
	var layer := CanvasLayer.new()
	root.add_child(layer)

	var hud := GameHud.new()
	layer.add_child(hud)
	hud.setup(society, military, clock, weather)
	await process_frame
	var people_tab := hud.find_child("Tab_people", true, false) as Button
	var soldier_tab := hud.find_child("Tab_soldier", true, false) as Button
	var alert_tab := hud.find_child("Tab_alert", true, false) as Button
	check(people_tab != null and soldier_tab != null and alert_tab != null,
		"HUD side tabs exist for society, military and challenges")
	check(find_label_with_text(hud, "Rain") != null, "HUD weather chip shows the current weather")
	weather.set_weather(WeatherController.FOG, "AUTUMN")
	check(find_label_with_text(hud, "Fog") != null, "HUD weather chip follows weather changes")
	check(find_label_with_text(hud, "Spring") != null and find_label_with_text(hud, "Year 1") != null,
		"HUD shows the season name and year")
	check(find_label_with_text(hud, "8 / 20") != null and find_label_with_text(hud, "0.00") != null
		or find_label_with_text(hud, SocietyPanel._format_coins(society.treasury.balance("treasury"))) != null,
		"HUD chips show population and treasury")
	check(find_label_with_text(hud, "8 / 20") != null, "HUD population chip shows population / goal")
	var pause_button := hud.find_child("Btn_pause", true, false) as Button
	var end_season_button := hud.find_child("Btn_clock", true, false) as Button
	var speed_button := find_button_with_text(hud, "1x")
	check(pause_button != null and pause_button.tooltip_text != "" and end_season_button != null
		and end_season_button.tooltip_text != "" and speed_button != null, "HUD time controls are icon buttons with tooltips")
	pause_button.pressed.emit()
	check(clock.paused and pause_button.icon == UiIcons.texture("play"), "pause button pauses the clock and flips to the play icon")
	pause_button.pressed.emit()
	check(not clock.paused and pause_button.icon == UiIcons.texture("pause"), "pause button resumes and flips back to the pause icon")
	speed_button.pressed.emit()
	check(clock.time_scale == 2.0 and speed_button.text == "2x", "speed button cycles to 2x and shows it")
	end_season_button.pressed.emit()
	check(clock.season_index == 1, "end-season button advances the season")
	hud.set_panel_state(true, false)
	check(people_tab.button_pressed and not soldier_tab.button_pressed, "HUD tab pressed state follows the open panel")
	hud.show_message("Hello village", "save", 0.5)
	var toast := find_toast(hud)
	check(toast != null and toast.visible and find_label_with_text(toast, "Hello village") != null,
		"toast shows a short message with an icon")
	hud._process(1.0)
	check(not toast.visible, "toast hides itself after its duration")

	# Society panel
	var society_panel := SocietyPanel.new()
	layer.add_child(society_panel)
	society_panel.setup(society)
	await process_frame
	var household_rows := rows_with_meta(society_panel, "household_id")
	var person_rows := rows_with_meta(society_panel, "person_id")
	check(household_rows.size() == 4, "society panel lists four households")
	check(person_rows.size() == 8, "society panel lists eight founders")
	var first_row := household_rows[0] as HBoxContainer
	check(first_row.find_child("Coins", true, false) != null and first_row.find_child("Food", true, false) != null
		and first_row.find_child("Wood", true, false) != null and first_row.find_child("Stone", true, false) != null
		and first_row.find_child("Mood", true, false) != null and first_row.find_child("LS", true, false) != null,
		"household row has coin, food, wood, stone, mood and living-standard stats")
	check(count_icon_rects(first_row) >= 6, "household row is icon-driven (6+ icons)")
	check((first_row.find_child("Mood", true, false) as Label).text == "70", "household mood value is shown")
	society.assign_job(1, &"farmer")
	await process_frame
	var person_row := row_with_meta(society_panel, "person_id", 1) as HBoxContainer
	var job_icon := person_row.find_child("JobIcon", true, false) as TextureRect
	check(job_icon != null and job_icon.texture == UiIcons.texture("job_farmer"),
		"job assignment updates the person's job icon")
	check(count_icon_rects(person_row) >= 2, "person row has activity and job icons")
	var job_button := person_row.find_child("JobButton", true, false) as OptionButton
	check(job_button != null and job_button.item_count == 6, "job selector lists Idle plus five jobs")
	job_button.select(2)
	job_button.item_selected.emit(2)
	check(society.persons[1].job_id == &"woodcutter", "job selector submits the validated job assignment")
	var society_close := society_panel.find_child("Btn_close", true, false) as Button
	check(society_close != null and society_close.tooltip_text != "", "society panel close button has a tooltip")
	var society_closed := [0]
	society_panel.close_requested.connect(func() -> void: society_closed[0] += 1)
	society_close.pressed.emit()
	check(society_closed[0] == 1, "society panel close button emits close_requested")

	# Military panel
	var military_panel := MilitaryPanel.new()
	layer.add_child(military_panel)
	military_panel.setup(military, society)
	await process_frame
	check(rows_with_meta(military_panel, "person_id").size() == 8, "military panel lists eight citizen candidates")
	var candidate_row := row_with_meta(military_panel, "person_id", 1) as HBoxContainer
	var recruit_button := candidate_row.find_child("Btn_soldier", true, false) as Button
	check(recruit_button != null and recruit_button.tooltip_text != "", "recruit button is an icon button with a tooltip")
	recruit_button.pressed.emit()
	check(military.active_profile(1) != null, "recruit button hires the citizen as a professional soldier")
	await process_frame
	check(rows_with_meta(military_panel, "profile_id").size() == 1, "soldier row appears in the roster")
	check(rows_with_meta(military_panel, "person_id").size() == 7, "recruited citizen leaves the candidate list")
	var soldier_row := rows_with_meta(military_panel, "profile_id")[0] as HBoxContainer
	check(soldier_row.find_child("ReadinessIcon", true, false) != null
		and soldier_row.find_child("RoleIcon", true, false) != null, "soldier row has readiness and role icons")
	check(count_icon_rects(soldier_row) >= 7, "soldier row is icon-driven (7+ icons)")
	var drill_button := soldier_row.find_child("Btn_target", true, false) as Button
	check(drill_button != null and drill_button.tooltip_text != "", "drill button has a tooltip")
	drill_button.pressed.emit()
	check(military.active_profile(1).active_training_id >= 0, "drill button starts Basic Drill training")
	var end_button := soldier_row.find_child("Btn_cross", true, false) as Button
	check(end_button != null and end_button.tooltip_text.find("Discharge") >= 0, "discharge button tooltip explains the action")
	end_button.pressed.emit()
	check(military.active_profile(1) == null, "discharge button ends the service")
	var store_before := float(military.equipment.store["wood"])
	var treasury_before := society.treasury.balance("treasury")
	var buy_buttons: Array = []
	collect_buttons_with_text(military_panel, "+5", buy_buttons)
	check(buy_buttons.size() == 5, "five buy-material buttons exist (wood, iron, copper, leather, cloth)")
	(buy_buttons[0] as Button).pressed.emit()
	check(absf(float(military.equipment.store["wood"]) - (store_before + 5.0)) < 0.001, "buy button purchases five wood")
	check(society.treasury.balance("treasury") == treasury_before - 1000, "buy button pays 10 coins through the treasury")
	var produce_button := find_button_with_text(military_panel, "Produce")
	check(produce_button != null, "workshop has a Produce button")
	produce_button.pressed.emit()
	check(military.equipment.jobs.size() == 1, "Produce button queues a workshop job")
	check(military_panel._message_label.text.find("Queued") >= 0, "workshop action reports through the inline message")
	var military_close := military_panel.find_child("Btn_close", true, false) as Button
	check(military_close != null and military_close.tooltip_text != "", "military panel close button has a tooltip")

	# Pause menu
	var pause_menu := PauseMenu.new()
	layer.add_child(pause_menu)
	pause_menu.setup()
	await process_frame
	check(not pause_menu.visible, "pause menu starts hidden")
	pause_menu.open()
	check(pause_menu.visible, "pause menu opens")
	var load_button := pause_menu.find_child("PauseLoadGame", true, false) as Button
	check(load_button != null and load_button.tooltip_text != "", "pause menu load button has a tooltip")
	var pause_events: Array[String] = []
	pause_menu.resume_requested.connect(func() -> void: pause_events.append("resume"))
	pause_menu.save_requested.connect(func() -> void: pause_events.append("save"))
	pause_menu.load_requested.connect(func() -> void: pause_events.append("load"))
	pause_menu.main_menu_requested.connect(func() -> void: pause_events.append("menu"))
	pause_menu.quit_requested.connect(func() -> void: pause_events.append("quit"))
	(pause_menu.find_child("PauseResume", true, false) as Button).pressed.emit()
	(pause_menu.find_child("PauseSaveGame", true, false) as Button).pressed.emit()
	(pause_menu.find_child("PauseMainMenu", true, false) as Button).pressed.emit()
	(pause_menu.find_child("PauseQuitToDesktop", true, false) as Button).pressed.emit()
	check(pause_events == ["resume", "save", "menu", "quit"], "pause menu buttons emit their request signals")
	var pause_settings := pause_menu.find_child("PauseSettings", true, false) as Button
	pause_settings.pressed.emit()
	check(pause_menu.is_settings_open(), "Settings opens inside the pause menu")
	check(pause_menu.handle_back(), "Esc closes the settings card first")
	check(not pause_menu.is_settings_open(), "settings card closes on Esc")
	check(not pause_menu.handle_back(), "second Esc is left to close the pause menu")
	pause_menu.close()
	check(not pause_menu.visible, "pause menu closes")
	check(icon_buttons_have_tooltips(hud) and icon_buttons_have_tooltips(society_panel)
		and icon_buttons_have_tooltips(military_panel) and icon_buttons_have_tooltips(pause_menu),
		"every icon-only button has a tooltip")

	layer.queue_free()
	clock.queue_free()
	weather.queue_free()
	military.queue_free()
	society.queue_free()
	await process_frame


# ------------------------------------------------------------------ 5. main scene integration

func test_main_scene_integration() -> void:
	var backup: Variant = backup_save()
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
	var original_settings := [GameSettings.default_speed_index, GameSettings.fullscreen, GameSettings.show_fps,
		GameSettings.graphics_quality]
	GameSettings.default_speed_index = 0
	GameSettings.fullscreen = false
	GameSettings.show_fps = false
	GameSettings.graphics_quality = 2
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var hud := scene.get("_hud") as GameHud
	var society_panel := scene.get("_panel") as SocietyPanel
	var military_panel := scene.get("_military_panel") as MilitaryPanel
	var challenges_panel := scene.get("_challenges_panel") as ChallengePanel
	var pause_menu := scene.get("_pause_menu") as PauseMenu
	var clock := scene.get_node("TimeController") as TimeController
	var military := scene.get("military") as MilitaryManager
	check(hud != null and society_panel != null and military_panel != null and pause_menu != null
		and challenges_panel != null, "main scene builds the HUD, panels, pause menu and challenge panel")
	check(not society_panel.visible and not military_panel.visible and not challenges_panel.visible,
		"panels start closed and open from the HUD tabs")
	scene.call("_toggle_society_panel")
	check(society_panel.visible and (hud.find_child("Tab_people", true, false) as Button).button_pressed,
		"society tab opens the society panel and stays pressed")
	scene.call("_toggle_military_panel")
	check(military_panel.visible and not society_panel.visible
		and (hud.find_child("Tab_soldier", true, false) as Button).button_pressed,
		"military tab opens the military panel and closes the society panel")
	scene.call("_toggle_challenges_panel")
	check(challenges_panel.visible and not military_panel.visible
		and (hud.find_child("Tab_alert", true, false) as Button).button_pressed,
		"challenges tab opens the challenges panel exclusively")
	scene.call("_toggle_challenges_panel")
	check(not challenges_panel.visible, "challenges tab closes the panel again")
	scene.call("_handle_escape")
	check(pause_menu.visible and clock.paused, "Esc opens the pause menu and pauses the clock")
	scene.call("_handle_escape")
	check(not pause_menu.visible and not clock.paused, "Esc again resumes the game")
	scene.call("_handle_escape")
	(pause_menu.find_child("PauseSaveGame", true, false) as Button).pressed.emit()
	check(SaveManager.has_save(), "Save Game in the pause menu writes the save file")
	var pause_load := pause_menu.find_child("PauseLoadGame", true, false) as Button
	check(not pause_load.disabled, "Load button is enabled after saving")
	scene.call("_handle_escape")
	check(not clock.paused, "closing the pause menu restores the clock")
	clock.skip_season()
	var toast := find_toast(hud)
	check(toast != null and toast.visible, "season settlement reports through the toast")
	check(bool(military.recruit_professional(1)["ok"]), "recruit a soldier after saving")
	scene.call("_load")
	check(military.active_count() == 0, "Load restores the saved state (no soldier)")
	check(clock.season_index == 0, "Load restores the saved season")
	clock.skip_season()
	clock.skip_season()
	check(bool(scene.call("_save")), "save at season index 2")
	scene.queue_free()
	await process_frame
	GameSession.load_on_start = true
	var continued := packed.instantiate()
	root.add_child(continued)
	await process_frame
	await process_frame
	var continued_clock := continued.get_node("TimeController") as TimeController
	check(continued_clock.season_index == 2, "GameSession.load_on_start resumes from the saved season")
	check(not GameSession.load_on_start, "load flag is consumed once")
	continued.queue_free()
	await process_frame
	GameSettings.default_speed_index = original_settings[0]
	GameSettings.fullscreen = original_settings[1]
	GameSettings.show_fps = original_settings[2]
	GameSettings.graphics_quality = original_settings[3]
	GameSettings.save_settings()
	GameSession.reset()
	restore_save(backup)


func _init() -> void:
	test_icons_and_theme()
	test_settings_and_speed()
	await test_main_menu()
	await test_hud_panels_and_pause_menu()
	await test_main_scene_integration()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
