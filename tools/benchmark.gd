extends SceneTree
## Frame-time benchmark for the M06 performance gate (run with a real renderer, not --headless).
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/benchmark.gd -- [quality 0..3] [frames 180]
## Prints average/min/max frame time (ms), FPS, draw calls, primitives and static memory.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var quality := int(args[0]) if args.size() >= 1 else 2
	var frames := int(args[1]) if args.size() >= 2 else 180
	GameSettings.graphics_quality = clampi(quality, 0, 3)
	GameSettings.default_speed_index = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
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
	print("BENCH quality=%s frames=%d avg_ms=%.2f min_ms=%.2f max_ms=%.2f fps=%.1f draw_calls=%d primitives=%d mem_mb=%.1f" % [
		WorldDecor.QUALITY_NAMES[clampi(quality, 0, 3)], times.size(), average, minimum, maximum,
		1000.0 / maxf(average, 0.001), draw_calls, primitives, memory_mb])
	scene.queue_free()
	await process_frame
	quit(0)
