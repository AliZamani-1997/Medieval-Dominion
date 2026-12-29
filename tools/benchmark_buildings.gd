extends SceneTree
## S1 profile: 30 building instances in one scene, measured with the real renderer.
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/benchmark_buildings.gd -- [view_size 75] [frames 120]
## Prints average/min/max frame time (ms), FPS, draw calls, primitives and static memory.

const MODELS: Array[String] = [
	"BLD_House_L1", "BLD_House_L2", "BLD_House_L3",
	"BLD_Sawmill_L1", "BLD_Sawmill_L2", "BLD_Sawmill_L3",
	"BLD_Stonecutter_L1", "BLD_Stonecutter_L2", "BLD_Stonecutter_L3",
	"BLD_Church_L2", "BLD_School_L1", "BLD_Healer_L1", "BLD_Market_L2",
	"BLD_Smithy_L1", "BLD_Builder_L1", "BLD_Guard_L2", "BLD_Mill_L2", "BLD_Bakery_L1",
]
const COUNT := 30
const COLUMNS := 6
const SPACING := 18.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var view_size := float(args[0]) if args.size() >= 1 else 75.0
	var frames := int(args[1]) if args.size() >= 2 else 120
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	StageBuilder.setup_environment(world)
	StageBuilder.setup_ground(world)
	var camera := IsometricCamera.new()
	camera.name = "IsometricCamera"
	world.add_child(camera)
	camera.target = Vector3.ZERO
	camera.view_size = view_size
	camera._apply()
	var spawned := 0
	for index in COUNT:
		var model: String = MODELS[index % MODELS.size()]
		var col := index % COLUMNS
		var row := index / COLUMNS
		var pos := Vector2((col - (COLUMNS - 1) * 0.5) * SPACING, (row - 2.0) * SPACING)
		if StageBuilder.spawn_model(world, model, pos, 0.0):
			spawned += 1
	for i in 30:
		await process_frame
	var times: Array[float] = []
	var draw_calls := 0
	var primitives := 0
	var last := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		primitives = maxi(primitives, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var total := 0.0
	var minimum := 1.0e9
	var maximum := 0.0
	for value in times:
		total += value
		minimum = minf(minimum, value)
		maximum = maxf(maximum, value)
	var average := total / float(maxi(times.size(), 1))
	var memory_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	print("BENCH30 buildings=%d view_size=%.0f frames=%d avg_ms=%.2f min_ms=%.2f max_ms=%.2f fps=%.1f draw_calls=%d primitives=%d mem_mb=%.1f" % [
		spawned, view_size, times.size(), average, minimum, maximum,
		1000.0 / maxf(average, 0.001), draw_calls, primitives, memory_mb])
	world.queue_free()
	await process_frame
	quit(0)
