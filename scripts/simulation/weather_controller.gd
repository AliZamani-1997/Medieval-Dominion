class_name WeatherController
extends Node
## Weather and season state (M05): clear, cloudy, rain, heavy rain, fog, snow, snowstorm.
## Seasonal weighted rolls with a seeded generator; visual modifiers are read by the
## world decor; snow cover and wetness accumulate and melt; state is saved with the world.

signal weather_changed(weather: StringName, season: String)

const CLEAR := &"CLEAR"
const CLOUDY := &"CLOUDY"
const RAIN := &"RAIN"
const HEAVY_RAIN := &"HEAVY_RAIN"
const FOG := &"FOG"
const SNOW := &"SNOW"
const SNOWSTORM := &"SNOWSTORM"
const TYPES: Array[StringName] = [&"CLEAR", &"CLOUDY", &"RAIN", &"HEAVY_RAIN", &"FOG", &"SNOW", &"SNOWSTORM"]

## Per-season weather weights.
const SEASON_WEIGHTS: Dictionary = {
	"SPRING": {&"CLEAR": 0.35, &"CLOUDY": 0.25, &"RAIN": 0.25, &"HEAVY_RAIN": 0.05, &"FOG": 0.10},
	"SUMMER": {&"CLEAR": 0.55, &"CLOUDY": 0.20, &"RAIN": 0.15, &"HEAVY_RAIN": 0.05, &"FOG": 0.05},
	"AUTUMN": {&"CLEAR": 0.25, &"CLOUDY": 0.25, &"RAIN": 0.20, &"HEAVY_RAIN": 0.05, &"FOG": 0.25},
	"WINTER": {&"CLEAR": 0.20, &"CLOUDY": 0.25, &"SNOW": 0.30, &"SNOWSTORM": 0.10, &"FOG": 0.15},
}

## Visual modifiers per weather type (fog stays depth fog; no volumetric fog).
const PROFILES: Dictionary = {
	&"CLEAR": {"fog_density": 0.18, "fog_color": Color(0.80, 0.86, 0.92), "sun_energy": 0.95,
		"ambient_energy": 1.0, "rain": 0.0, "snow": 0.0, "wetness": 0.0, "snow_cover": 0.0, "severity": 0},
	&"CLOUDY": {"fog_density": 0.30, "fog_color": Color(0.72, 0.76, 0.82), "sun_energy": 0.72,
		"ambient_energy": 0.95, "rain": 0.0, "snow": 0.0, "wetness": 0.1, "snow_cover": 0.0, "severity": 1},
	&"RAIN": {"fog_density": 0.45, "fog_color": Color(0.62, 0.68, 0.76), "sun_energy": 0.55,
		"ambient_energy": 0.85, "rain": 0.6, "snow": 0.0, "wetness": 0.8, "snow_cover": 0.0, "severity": 2},
	&"HEAVY_RAIN": {"fog_density": 0.60, "fog_color": Color(0.52, 0.58, 0.66), "sun_energy": 0.40,
		"ambient_energy": 0.75, "rain": 1.0, "snow": 0.0, "wetness": 1.0, "snow_cover": 0.0, "severity": 3},
	&"FOG": {"fog_density": 0.85, "fog_color": Color(0.78, 0.80, 0.82), "sun_energy": 0.50,
		"ambient_energy": 0.90, "rain": 0.0, "snow": 0.0, "wetness": 0.3, "snow_cover": 0.0, "severity": 2},
	&"SNOW": {"fog_density": 0.50, "fog_color": Color(0.84, 0.88, 0.94), "sun_energy": 0.55,
		"ambient_energy": 0.95, "rain": 0.0, "snow": 0.6, "wetness": 0.2, "snow_cover": 0.7, "severity": 2},
	&"SNOWSTORM": {"fog_density": 0.80, "fog_color": Color(0.86, 0.89, 0.94), "sun_energy": 0.35,
		"ambient_energy": 0.80, "rain": 0.0, "snow": 1.0, "wetness": 0.2, "snow_cover": 1.0, "severity": 4},
}

var rng := RandomNumberGenerator.new()
var current_weather: StringName = CLEAR
var current_season: String = "SPRING"
var snow_cover: float = 0.0
var wetness: float = 0.0
var last_rolled_season: String = ""


func setup(seed_value: int = 1) -> void:
	rng.seed = seed_value
	current_weather = CLEAR
	current_season = "SPRING"
	snow_cover = 0.0
	wetness = 0.0
	last_rolled_season = ""


func roll_for_season(season_name: String, year: int) -> StringName:
	## Picks the season's weather from the seasonal weights. Rolling the same season
	## label again returns the previous result (idempotent across load/replay).
	var label := "%d %s" % [year, season_name]
	if label == last_rolled_season:
		return current_weather
	last_rolled_season = label
	current_season = season_name
	var weights: Dictionary = SEASON_WEIGHTS.get(season_name, SEASON_WEIGHTS["SPRING"])
	var total := 0.0
	for key in weights:
		total += float(weights[key])
	var roll := rng.randf() * total
	var chosen: StringName = CLEAR
	for key in TYPES:
		if not weights.has(key):
			continue
		roll -= float(weights[key])
		if roll <= 0.0:
			chosen = key
			break
	return set_weather(chosen, season_name)


func set_weather(weather: StringName, season_name: String = "") -> StringName:
	if not TYPES.has(weather):
		return current_weather
	if season_name != "":
		current_season = season_name
	current_weather = weather
	if weather == SNOW:
		snow_cover = minf(1.0, snow_cover + 0.5)
	elif weather == SNOWSTORM:
		snow_cover = minf(1.0, snow_cover + 0.8)
	elif current_season == "SUMMER":
		snow_cover = maxf(0.0, snow_cover - 0.6)
	else:
		snow_cover = maxf(0.0, snow_cover - 0.15)
	wetness = float(PROFILES[weather]["wetness"])
	weather_changed.emit(current_weather, current_season)
	return current_weather


func profile() -> Dictionary:
	return PROFILES.get(current_weather, PROFILES[CLEAR])


func severity() -> int:
	return int(profile().get("severity", 0))


func is_precipitation() -> bool:
	return current_weather in [RAIN, HEAVY_RAIN, SNOW, SNOWSTORM]


func display_name() -> String:
	return String(current_weather).capitalize().replace("_", " ")


func to_dict() -> Dictionary:
	return {
		"weather": String(current_weather),
		"season": current_season,
		"snow_cover": snow_cover,
		"wetness": wetness,
		"last_rolled_season": last_rolled_season,
		"rng_state": str(rng.state),
	}


func from_dict(data: Dictionary) -> void:
	current_weather = StringName(str(data.get("weather", "CLEAR")))
	if not TYPES.has(current_weather):
		current_weather = CLEAR
	current_season = str(data.get("season", "SPRING"))
	snow_cover = clampf(float(data.get("snow_cover", 0.0)), 0.0, 1.0)
	wetness = clampf(float(data.get("wetness", 0.0)), 0.0, 1.0)
	last_rolled_season = str(data.get("last_rolled_season", ""))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	weather_changed.emit(current_weather, current_season)
