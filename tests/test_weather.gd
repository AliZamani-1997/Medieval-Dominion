extends SceneTree
## Headless checks for M05 weather: state machine, seasonal weights, snow/wetness,
## determinism, idempotent season rolls, visuals modifiers and save/load.
## Run: godot --headless --path . --script res://tests/test_weather.gd

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func _init() -> void:
	var weather := WeatherController.new()
	weather.setup(1)
	check(WeatherController.TYPES.size() == 7, "seven weather types exist")
	check(weather.current_weather == WeatherController.CLEAR, "weather starts clear")
	var profiles_ok := true
	for weather_type in WeatherController.TYPES:
		var profile: Dictionary = WeatherController.PROFILES.get(weather_type, {})
		for key in ["fog_density", "fog_color", "sun_energy", "ambient_energy", "rain", "snow", "wetness", "snow_cover", "severity"]:
			if not profile.has(key):
				profiles_ok = false
	check(profiles_ok, "every weather type has visual modifiers and a severity")
	check(weather.severity() == 0 and not weather.is_precipitation(), "clear weather has no severity and no precipitation")
	weather.set_weather(WeatherController.HEAVY_RAIN)
	check(weather.is_precipitation() and weather.severity() == 3 and weather.wetness == 1.0,
		"heavy rain is precipitation with wetness 1.0 and severity 3")
	check(weather.display_name() == "Heavy Rain", "weather display name is readable")
	weather.set_weather(WeatherController.FOG)
	check(not weather.is_precipitation() and weather.severity() == 2, "fog is not precipitation")
	# Seasonal weights: winter never rolls rain, summer never rolls snow
	var winter_types := 0
	var summer_bad := 0
	var snow_seen := false
	for index in 200:
		var winter_result := weather.roll_for_season("WINTER", index + 10)
		if WeatherController.SEASON_WEIGHTS["WINTER"].has(winter_result):
			winter_types += 1
		if winter_result == WeatherController.SNOW or winter_result == WeatherController.SNOWSTORM:
			snow_seen = true
		var summer_result := weather.roll_for_season("SUMMER", index + 10)
		if summer_result == WeatherController.SNOW or summer_result == WeatherController.SNOWSTORM \
				or summer_result == WeatherController.FOG and false:
			summer_bad += 1
	check(winter_types == 200, "winter rolls only winter-appropriate weather")
	check(snow_seen, "snow occurs in winter rolls")
	check(summer_bad == 0, "summer never rolls snow")
	# Idempotent roll for the same season label
	var first := weather.roll_for_season("AUTUMN", 500)
	var second := weather.roll_for_season("AUTUMN", 500)
	check(first == second, "rolling the same season label again returns the same weather")
	# Determinism with the same seed
	var a := WeatherController.new()
	var b := WeatherController.new()
	a.setup(42)
	b.setup(42)
	var same := true
	for index in 20:
		var season_name: String = ["SPRING", "SUMMER", "AUTUMN", "WINTER"][index % 4]
		if a.roll_for_season(season_name, index + 1) != b.roll_for_season(season_name, index + 1):
			same = false
	check(same, "same seed gives the same weather sequence")
	# Snow accumulation and melting
	a.setup(5)
	a.set_weather(WeatherController.SNOW, "WINTER")
	check(absf(a.snow_cover - 0.5) < 0.001, "snow adds half cover")
	a.set_weather(WeatherController.SNOWSTORM, "WINTER")
	check(absf(a.snow_cover - 1.0) < 0.001, "snowstorm fills the snow cover to 1.0")
	a.set_weather(WeatherController.CLEAR, "SUMMER")
	check(absf(a.snow_cover - 0.4) < 0.001, "summer clear weather melts snow")
	a.set_weather(WeatherController.CLEAR, "SPRING")
	check(a.snow_cover < 0.4 and a.wetness == 0.0, "spring clear weather dries the ground")
	a.set_weather(WeatherController.RAIN, "SPRING")
	check(a.wetness == 0.8, "rain wets the ground")
	# Invalid weather and signal
	var emitted := [0]
	a.weather_changed.connect(func(_w: StringName, _s: String) -> void: emitted[0] += 1)
	a.set_weather(WeatherController.CLOUDY, "SPRING")
	check(emitted[0] == 1 and a.current_weather == WeatherController.CLOUDY, "weather change emits the signal")
	a.set_weather(&"METEOR", "SPRING")
	check(a.current_weather == WeatherController.CLOUDY, "unknown weather type is ignored")
	# Save/load round trip
	a.set_weather(WeatherController.SNOWSTORM, "WINTER")
	var saved: Variant = JSON.parse_string(JSON.stringify(a.to_dict()))
	var copy := WeatherController.new()
	copy.setup(99)
	copy.from_dict(saved)
	check(copy.current_weather == a.current_weather and copy.current_season == a.current_season,
		"weather and season survive save/load")
	check(absf(copy.snow_cover - a.snow_cover) < 0.001 and absf(copy.wetness - a.wetness) < 0.001,
		"snow cover and wetness survive save/load")
	check(copy.last_rolled_season == a.last_rolled_season, "last rolled season label survives save/load")
	var next_a := a.roll_for_season("SPRING", 777)
	var next_b := copy.roll_for_season("SPRING", 777)
	check(next_a == next_b, "saved generator state continues the same weather sequence")
	a.free()
	b.free()
	copy.free()
	weather.free()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
