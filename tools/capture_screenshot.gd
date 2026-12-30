extends SceneTree
## Screenshot helper for visual QA (run with a real renderer, not --headless).
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/capture_screenshot.gd -- <scene> <output png> [target_x target_z view_size] [demo]
## Example:
##   godot --path . --script res://tools/capture_screenshot.gd -- res://scenes/test_stage.tscn res://screenshots/test_stage_overview.png
## "demo" assigns the first-year table jobs and ends one season on scenes that have a Society node.
## "military" also arms the workshop, recruits a professional soldier, trains and equips him,
## mobilizes a militia member and opens the society + military panels (M04/M07).
## "troops" does the same recruitment/mobilization without opening the panels (M08 close-ups).
## "pause" opens the pause menu overlay; add "settings" to open the settings card inside it.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := "res://scenes/test_stage.tscn"
	var out_path := "res://screenshots/test_stage_overview.png"
	if args.size() >= 1:
		scene_path = args[0]
	if args.size() >= 2:
		out_path = args[1]
	var demo := args.has("demo")
	var military_demo := args.has("military")
	var troops_demo := args.has("troops")
	var pause_demo := args.has("pause")
	var settings_demo := args.has("settings")
	var packed := load(scene_path) as PackedScene
	if packed == null:
		print("CAPTURE failed to load ", scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	if args.size() >= 5 and args[2] != "demo":
		var cam := scene.get_node_or_null("IsometricCamera") as IsometricCamera
		if cam != null:
			cam.target = Vector3(float(args[2]), 0.0, float(args[3]))
			cam.view_size = float(args[4])
			cam._apply()
	if demo:
		var society := scene.get("society") as PopulationManager
		if society != null:
			var plan: Array[StringName] = [
				&"woodcutter", &"farmer", &"quarryman", &"farmer",
				&"builder", &"farmer", &"guard", &"farmer",
			]
			for index in plan.size():
				society.assign_job(index + 1, plan[index])
			var time_controller := scene.get_node_or_null("TimeController") as TimeController
			if time_controller != null:
				for season in 4:
					time_controller.skip_season()
				time_controller.season_elapsed = 50.0
				society.set_schedule_time(50.0)
	if args.has("society"):
		var society_demo := scene.get("society") as PopulationManager
		if society_demo != null:
			var plan: Array[StringName] = [
				&"woodcutter", &"farmer", &"quarryman", &"farmer",
				&"builder", &"farmer", &"guard", &"farmer",
			]
			for index in plan.size():
				society_demo.assign_job(index + 1, plan[index])
			society_demo.open_service(&"school")
			var clock := scene.get_node_or_null("TimeController") as TimeController
			if clock != null:
				clock.skip_season()
				clock.season_elapsed = 50.0
				society_demo.set_schedule_time(50.0)
			var panel := scene.get("_panel") as SocietyPanel
			if panel != null:
				panel.visible = true
			var hud := scene.get("_hud") as GameHud
			if hud != null:
				hud.set_panel_state(true, false)
	if args.has("animals") and scene.has_method("_toggle_animal_panel"):
		# S9: one season so herds, growth and threats exist, then open the animal panel.
		var animal_clock := scene.get_node_or_null("TimeController") as TimeController
		if animal_clock != null:
			animal_clock.skip_season()
		scene.call("_toggle_animal_panel")
	if args.has("evening"):
		# S8 evening routine: jobs, an open church, one season, clock at 150 s (chores, shopping, worship).
		var evening_society := scene.get("society") as PopulationManager
		var evening_clock := scene.get_node_or_null("TimeController") as TimeController
		if evening_society != null and evening_clock != null:
			var evening_jobs: Array[StringName] = [
				&"woodcutter", &"farmer", &"quarryman", &"farmer",
				&"builder", &"farmer", &"guard", &"farmer",
			]
			for index in evening_jobs.size():
				evening_society.assign_job(index + 1, evening_jobs[index])
			evening_society.open_service(&"church")
			evening_clock.skip_season()
			evening_clock.season_elapsed = 150.0
			evening_society.set_schedule_time(150.0)
	if args.has("workshop"):
		var workshop := scene.get("production") as ProductionManager
		if workshop != null:
			workshop.buy_inputs_for(&"recipe_planks")
			workshop.queue_order(&"recipe_planks")
			workshop.buy_inputs_for(&"recipe_bricks")
			workshop.queue_order(&"recipe_bricks")
			workshop.advance(15.0)
			var workshop_panel := scene.get("_production_panel") as ProductionPanel
			if workshop_panel != null:
				workshop_panel.visible = true
				workshop_panel.refresh()
			var workshop_hud := scene.get("_hud") as GameHud
			if workshop_hud != null:
				workshop_hud.set_panel_state(false, false, false, true)
	if args.has("industry"):
		# S10 industry chains: smelting iron, tanning leather, weaving cloth, then forging an axe.
		var industry := scene.get("production") as ProductionManager
		if industry != null:
			industry.buy_inputs_for(&"recipe_iron")
			industry.queue_order(&"recipe_iron")
			industry.buy_inputs_for(&"recipe_leather")
			industry.queue_order(&"recipe_leather")
			industry.buy_inputs_for(&"recipe_cloth")
			industry.queue_order(&"recipe_cloth")
			industry.advance(30.0)
			industry.buy_inputs_for(&"recipe_tool_axe")
			industry.queue_order(&"recipe_tool_axe")
			industry.buy_inputs_for(&"recipe_iron")
			industry.queue_order(&"recipe_iron")
			industry.advance(5.0)
			var industry_panel := scene.get("_production_panel") as ProductionPanel
			if industry_panel != null:
				industry_panel.visible = true
				industry_panel.refresh()
				# The S8 recipes come first in workshop order: scroll down to the industry rows.
				await process_frame
				await process_frame
				var recipe_scroll := industry_panel.find_child("RecipeScroll", true, false) as ScrollContainer
				if recipe_scroll != null:
					# Bring the blacksmith row into view so the industry rows are all visible.
					var axe_row: Control = null
					var pending: Array[Node] = [industry_panel]
					while not pending.is_empty():
						var node: Node = pending.pop_back()
						if node.has_meta("recipe_id") and str(node.get_meta("recipe_id")) == "recipe_tool_axe":
							axe_row = node as Control
							break
						for child in node.get_children():
							pending.append(child)
					if axe_row != null:
						recipe_scroll.ensure_control_visible(axe_row)
			var industry_hud := scene.get("_hud") as GameHud
			if industry_hud != null:
				industry_hud.set_panel_state(false, false, false, true)
	if args.has("trade"):
		# S4 buyer order: one household short of food buys from a neighbour's surplus first,
		# only the remainder goes to the trader; the society panel and a summary toast are shown.
		var trade_society := scene.get("society") as PopulationManager
		var trade_clock := scene.get_node_or_null("TimeController") as TimeController
		if trade_society != null and trade_clock != null:
			var trade_jobs: Array[StringName] = [
				&"farmer", &"farmer", &"builder", &"builder",
				&"quarryman", &"farmer", &"guard", &"farmer",
			]
			for index in trade_jobs.size():
				var trade_person_id := index + 1
				trade_society.assign_job(trade_person_id, trade_jobs[index])
				var trade_job: JobDefinition = trade_society.jobs[trade_jobs[index]]
				if trade_job.required_tool != &"":
					var tool_id := trade_society.grant_item(
						trade_society.persons[trade_person_id].household_id, trade_job.required_tool)
					trade_society.assign_tool(trade_person_id, tool_id)
			for household in trade_society.households.values():
				household.stock["food"] = 30.0
				household.stock["wood"] = 6.0
			trade_society.households[2].stock["food"] = 5.0
			trade_clock.skip_season()
			trade_clock.skip_season()
			var trade_summary: Dictionary = trade_society.last_summary
			var family_bought := float((trade_summary.get("family_purchases", {}) as Dictionary).get("food", 0.0))
			var trader_bought := float((trade_summary.get("sales", {}) as Dictionary).get("food", 0.0))
			var trade_hud := scene.get("_hud") as GameHud
			if trade_hud != null:
				trade_hud.show_message("Neighbours first: %.0f food bought from another family, %.0f left for the trader" % [
					family_bought, trader_bought], "coin", 30.0)
			var trade_panel := scene.get("_panel") as SocietyPanel
			if trade_panel != null:
				trade_panel.visible = true
				trade_panel.refresh()
			if trade_hud != null:
				trade_hud.set_panel_state(true, false)
	if military_demo or troops_demo:
		var demo_society := scene.get("society") as PopulationManager
		var demo_military := scene.get("military") as MilitaryManager
		if demo_society != null and demo_military != null:
			var jobs: Array[StringName] = [
				&"woodcutter", &"farmer", &"quarryman", &"farmer",
				&"builder", &"farmer", &"guard", &"farmer",
			]
			for index in jobs.size():
				demo_society.assign_job(index + 1, jobs[index])
			var clock := scene.get_node_or_null("TimeController") as TimeController
			if clock != null:
				for season in 4:
					clock.skip_season()
				clock.season_elapsed = 50.0
				demo_society.set_schedule_time(50.0)
			var equipment := demo_military.equipment
			equipment.add_instance(&"weapon_spear", "government", 0, 0.9)
			equipment.add_instance(&"armor_gambeson", "government", 0, 0.9)
			equipment.add_instance(&"boots_leather", "government", 0, 0.9)
			equipment.queue_job(&"recipe_weapon_spear", &"woodworking")
			demo_military.recruit_professional(1)
			demo_military.apply_template(1, &"template_standard_issue", true)
			demo_military.start_training(1, &"training_basic_drill")
			demo_military.advance(40.0)
			demo_military.assign_role(1, &"role_infantry")
			demo_military.mobilize_militia(2)
			var military_panel := scene.get("_military_panel") as MilitaryPanel
			if military_panel != null and military_demo:
				military_panel.visible = true
			var society_panel := scene.get("_panel") as SocietyPanel
			if society_panel != null and military_demo:
				society_panel.visible = true
			var hud := scene.get("_hud") as GameHud
			if hud != null and military_demo:
				hud.set_panel_state(true, true)
	if args.has("toarms"):
		# S11: armoury gear, a training enrolment, the alarm bell (call to arms) and a fight.
		var arms_society := scene.get("society") as PopulationManager
		var arms_military := scene.get("military") as MilitaryManager
		var arms_combat := scene.get("combat") as CombatManager
		var arms_training := scene.get("training") as TrainingManager
		if arms_society != null and arms_military != null and arms_combat != null and arms_training != null:
			var arms_jobs: Array[StringName] = [
				&"woodcutter", &"farmer", &"quarryman", &"farmer",
				&"builder", &"farmer", &"guard", &"farmer",
			]
			for index in arms_jobs.size():
				arms_society.assign_job(index + 1, arms_jobs[index])
			var arms_clock := scene.get_node_or_null("TimeController") as TimeController
			if arms_clock != null:
				arms_clock.season_elapsed = 50.0
				arms_society.set_schedule_time(50.0)
			for definition_id in [&"weapon_spear", &"shield_wooden", &"armor_gambeson",
					&"helmet_iron", &"weapon_sword", &"weapon_bow"]:
				arms_military.equipment.add_instance(definition_id, "government", 0, 0.9)
			arms_training.enroll(1, &"melee")
			scene.call("_ring_bell", &"alarm")
			arms_combat.advance(10.0)
			arms_combat.start_encounter("wolves", [{"kind": "wolf", "count": 2}])
			arms_combat.advance(0.5)
			var arms_panel := scene.get("_military_panel") as MilitaryPanel
			if arms_panel != null:
				arms_panel.visible = true
				arms_panel.refresh()
			var arms_hud := scene.get("_hud") as GameHud
			if arms_hud != null:
				arms_hud.set_panel_state(false, true)
	if pause_demo and scene.has_method("_open_pause_menu"):
		scene.call("_open_pause_menu")
		var pause_menu := scene.get("_pause_menu") as PauseMenu
		if pause_menu != null and settings_demo:
			pause_menu._open_settings()
	if args.has("clear"):
		var clear_weather := scene.get("weather") as WeatherController
		var clear_decor := scene.get("_decor") as WorldDecor
		if clear_weather != null and clear_decor != null:
			clear_weather.snow_cover = 0.0
			clear_weather.wetness = 0.0
			clear_weather.set_weather(WeatherController.CLEAR, "SUMMER")
			clear_weather.snow_cover = 0.0
			clear_decor.apply_weather()
	if args.has("rain") or args.has("snow") or args.has("fog"):
		var weather := scene.get("weather") as WeatherController
		var decor := scene.get("_decor") as WorldDecor
		if weather != null and decor != null:
			if args.has("rain"):
				weather.set_weather(WeatherController.HEAVY_RAIN, "SPRING")
			elif args.has("snow"):
				weather.set_weather(WeatherController.SNOWSTORM, "WINTER")
			else:
				weather.set_weather(WeatherController.FOG, "AUTUMN")
			decor.apply_weather()
	if args.has("night") or args.has("dusk") or args.has("dawn"):
		# Graphics upgrade: day phases for visual QA (night torches/stars, dusk sky, dawn).
		var phase_clock := scene.get_node_or_null("TimeController") as TimeController
		var phase_society := scene.get("society") as PopulationManager
		if phase_clock != null:
			phase_clock.season_elapsed = 170.0 if args.has("night") else (152.0 if args.has("dusk") else 8.0)
			if phase_society != null:
				phase_society.set_schedule_time(phase_clock.season_elapsed)
	if args.has("autumn") or args.has("summer"):
		var season_weather := scene.get("weather") as WeatherController
		var season_decor := scene.get("_decor") as WorldDecor
		if season_weather != null and season_decor != null:
			season_weather.snow_cover = 0.0
			season_weather.wetness = 0.0
			season_weather.set_weather(WeatherController.CLEAR, "AUTUMN" if args.has("autumn") else "SUMMER")
			season_decor.apply_weather()
	if args.has("damaged"):
		# Graphics upgrade G7: heavy wear on the first two founding houses (visual damage).
		var damaged_society := scene.get("society") as PopulationManager
		if damaged_society != null:
			var damaged_ids: Array[int] = []
			for damaged_id in damaged_society.households:
				damaged_ids.append(int(damaged_id))
			damaged_ids.sort()
			for index in mini(2, damaged_ids.size()):
				damaged_society.households[damaged_ids[index]].house_condition = 0.18 if index == 0 else 0.42
			scene.call("_update_house_damage")
	if args.has("challenges") and scene.has_method("_toggle_challenges_panel"):
		var challenge_society := scene.get("society") as PopulationManager
		var challenge_clock := scene.get_node_or_null("TimeController") as TimeController
		if challenge_society != null and challenge_clock != null:
			for household in challenge_society.households.values():
				household.stock["food"] = 0.0
			challenge_clock.skip_season()
			scene.call("_toggle_challenges_panel")
	if (demo or military_demo or troops_demo) and scene.get("_workers") != null:
		# Let the villagers walk to their current daily destinations before capturing.
		var workers := scene.get("_workers") as WorkerVisualManager
		workers.update_visuals(45.0, 50.0)
	if args.has("evening") and scene.get("_workers") != null:
		var evening_workers := scene.get("_workers") as WorkerVisualManager
		evening_workers.update_visuals(60.0, 150.0)
		evening_workers.update_visuals(0.1, 150.0)
	for i in 10:
		await process_frame
	var image := root.get_texture().get_image()
	var err := image.save_png(ProjectSettings.globalize_path(out_path))
	print("CAPTURE ", out_path, " err=", err, " size=", image.get_size())
	quit()
