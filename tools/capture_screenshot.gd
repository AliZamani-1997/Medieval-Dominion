extends SceneTree
## Screenshot helper for visual QA (run with a real renderer, not --headless).
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/capture_screenshot.gd -- <scene> <output png> [target_x target_z view_size] [demo]
## Example:
##   godot --path . --script res://tools/capture_screenshot.gd -- res://scenes/test_stage.tscn res://screenshots/test_stage_overview.png
## "demo" assigns the first-year table jobs and ends one season on scenes that have a Society node.
## "military" also arms the workshop, recruits a professional soldier, trains and equips him,
## mobilizes a militia member and opens the military panel (M04).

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
	if military_demo:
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
			var panel := scene.get("_military_panel") as MilitaryPanel
			if panel != null:
				panel.visible = true
	for i in 10:
		await process_frame
	var image := root.get_texture().get_image()
	var err := image.save_png(ProjectSettings.globalize_path(out_path))
	print("CAPTURE ", out_path, " err=", err, " size=", image.get_size())
	quit()
