extends SceneTree
## Headless test runner (S0): runs every rule suite in tests/ in its own Godot process.
## Run: godot --headless --path . --script res://tests/run_all.gd
## Prints one SUITE line per suite and a final SUMMARY line; exits 1 if any suite fails.

const SUITES: Array[String] = [
	"test_foundations.gd",
	"test_founders_jobs.gd",
	"test_society.gd",
	"test_family.gd",
	"test_economy.gd",
	"test_military.gd",
	"test_ui.gd",
	"test_visuals.gd",
	"test_animals.gd",
	"test_weather.gd",
	"test_challenges.gd",
	"test_assets.gd",
	"test_services.gd",
	"test_household_depth.gd",
	"test_production.gd",
	"test_needs_housing.gd",
	"test_s9_animals_gate.gd",
	"test_behaviour.gd",
	"test_s11_combat_training.gd",
	"test_s10_industry.gd",
	"test_s4_buyer_order.gd",
	"test_s5_generations_gate.gd",
	"test_s12_challenge_checklist.gd",
	"test_s13_world.gd",
	"test_s14_release.gd",
	"test_graphics_upgrade.gd",
]


func _init() -> void:
	var executable := OS.get_executable_path()
	var project_path := ProjectSettings.globalize_path("res://")
	var suites_passed := 0
	var total_checks := 0
	var total_failures := 0
	var failed: Array[String] = []
	for suite in SUITES:
		var output: Array = []
		var args := PackedStringArray([
			"--headless", "--path", project_path, "--script", "res://tests/" + suite,
		])
		var exit_code := OS.execute(executable, args, output, true)
		var text := ""
		for chunk in output:
			text += str(chunk)
		var result := _parse_result(text)
		var checks := int(result.get("checks", 0))
		var failures := int(result.get("failures", -1))
		var ok := result.has("checks") and failures == 0 and exit_code == 0
		if ok:
			suites_passed += 1
		else:
			failed.append(suite)
			total_failures += maxi(failures, 1)
		total_checks += checks
		print("SUITE %-18s checks=%d failures=%d exit=%d %s" % [
			suite.get_basename(), checks, maxi(failures, 0), exit_code, "PASS" if ok else "FAIL"])
		if not ok:
			for line in text.split("\n"):
				var trimmed := line.strip_edges()
				if trimmed.begins_with("FAIL") or trimmed.contains("SCRIPT ERROR") or trimmed.contains("ERROR:"):
					print("  " + trimmed)
	print("SUMMARY suites=%d passed=%d checks=%d failures=%d" % [
		SUITES.size(), suites_passed, total_checks, total_failures])
	quit(0 if failed.is_empty() else 1)


func _parse_result(text: String) -> Dictionary:
	## Reads the `RESULT checks=N failures=M` line printed by every suite.
	for line in text.split("\n"):
		var trimmed := line.strip_edges()
		if not trimmed.begins_with("RESULT "):
			continue
		var parsed := {}
		for token in trimmed.substr(7).split(" ", false):
			var parts := token.split("=")
			if parts.size() == 2:
				parsed[parts[0]] = int(parts[1])
		return parsed
	return {}
