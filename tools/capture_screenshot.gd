extends SceneTree
## Screenshot helper for visual QA (run with a real renderer, not --headless).
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/capture_screenshot.gd -- <scene> <output png> [target_x target_z view_size] [demo]
## Example:
##   godot --path . --script res://tools/capture_screenshot.gd -- res://scenes/test_stage.tscn res://screenshots/test_stage_overview.png
## "demo" assigns the first-year table jobs and ends one season on scenes that have a Society node.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := "res://scenes/test_stage.tscn"
	var out_path := "res://screenshots/test_stage_overview.png"
	if args.size() >= 1:
		scene_path = args[0]
	if args.size() >= 2:
		out_path = args[1]
	var demo := args.has("demo")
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
	for i in 10:
		await process_frame
	var image := root.get_texture().get_image()
	var err := image.save_png(ProjectSettings.globalize_path(out_path))
	print("CAPTURE ", out_path, " err=", err, " size=", image.get_size())
	quit()
