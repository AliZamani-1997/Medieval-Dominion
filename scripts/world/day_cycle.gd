class_name DayCycle
extends Node
## S13 visual day cycle (Graphics §10–§11): maps the representative day (0–180 s of the
## simulation clock) to sun elevation and azimuth, light colour and energy, ambient energy
## and fog tint on top of the weather base values. Visual only: never changes simulation
## state, respects pause and time scale because it follows the simulation clock.

const DAY_LENGTH := 180.0
## Keyframes of the representative day: dawn 0–20 s, day 20–140 s, evening 140–160 s,
## night 160–180 s (see DailySchedule).
const KEYS: Array[Dictionary] = [
	{"t": 0.0, "elevation": -22.0, "yaw": -78.0, "energy": 0.68, "ambient": 0.80, "color": Color(1.0, 0.82, 0.66), "fog": Color(0.88, 0.78, 0.70)},
	{"t": 0.11, "elevation": -46.0, "yaw": -52.0, "energy": 0.92, "ambient": 0.95, "color": Color(1.0, 0.93, 0.82), "fog": Color(0.84, 0.86, 0.88)},
	{"t": 0.42, "elevation": -64.0, "yaw": -34.0, "energy": 1.0, "ambient": 1.0, "color": Color(1.0, 0.97, 0.92), "fog": Color(0.82, 0.86, 0.90)},
	{"t": 0.72, "elevation": -48.0, "yaw": -14.0, "energy": 0.95, "ambient": 0.96, "color": Color(1.0, 0.92, 0.80), "fog": Color(0.86, 0.84, 0.86)},
	{"t": 0.80, "elevation": -26.0, "yaw": 4.0, "energy": 0.70, "ambient": 0.84, "color": Color(1.0, 0.76, 0.56), "fog": Color(0.90, 0.74, 0.62)},
	{"t": 0.89, "elevation": -12.0, "yaw": 16.0, "energy": 0.32, "ambient": 0.54, "color": Color(0.62, 0.68, 0.88), "fog": Color(0.50, 0.56, 0.72)},
	{"t": 1.0, "elevation": -10.0, "yaw": 24.0, "energy": 0.26, "ambient": 0.48, "color": Color(0.55, 0.62, 0.85), "fog": Color(0.44, 0.50, 0.68)},
]

var weather: WeatherController = null
var env: Environment = null
var sun: DirectionalLight3D = null
## Last applied values (read by tests and diagnostics).
var phase: String = "day"
var elapsed: float = -1.0
var elevation: float = -52.0
var yaw: float = -35.0
var energy_factor: float = 1.0
var ambient_factor: float = 1.0
var sun_color: Color = Color(1.0, 0.96, 0.90)
var fog_color: Color = Color(0.80, 0.86, 0.92)
var applied_sun_energy: float = 0.0
var applied_ambient_energy: float = 0.0


func setup(weather_ref: WeatherController, env_ref: Environment, sun_ref: DirectionalLight3D) -> void:
	weather = weather_ref
	env = env_ref
	sun = sun_ref


func apply(season_elapsed: float) -> void:
	## Applies the day phase for this simulation time. Called every frame with the season
	## clock, so a paused clock leaves the lighting unchanged.
	elapsed = clampf(season_elapsed, 0.0, DAY_LENGTH)
	var t := elapsed / DAY_LENGTH
	var lower: Dictionary = KEYS[0]
	var upper: Dictionary = KEYS[KEYS.size() - 1]
	for index in KEYS.size() - 1:
		if t >= float(KEYS[index]["t"]) and t <= float(KEYS[index + 1]["t"]):
			lower = KEYS[index]
			upper = KEYS[index + 1]
			break
	var span := maxf(float(upper["t"]) - float(lower["t"]), 0.0001)
	var k := clampf((t - float(lower["t"])) / span, 0.0, 1.0)
	elevation = lerpf(float(lower["elevation"]), float(upper["elevation"]), k)
	yaw = lerpf(float(lower["yaw"]), float(upper["yaw"]), k)
	energy_factor = lerpf(float(lower["energy"]), float(upper["energy"]), k)
	ambient_factor = lerpf(float(lower["ambient"]), float(upper["ambient"]), k)
	sun_color = (lower["color"] as Color).lerp(upper["color"], k)
	fog_color = (lower["fog"] as Color).lerp(upper["fog"], k)
	phase = phase_name(t)
	_apply_nodes()


func _apply_nodes() -> void:
	applied_sun_energy = base_sun_energy() * energy_factor
	applied_ambient_energy = base_ambient_energy() * ambient_factor
	if sun != null:
		sun.rotation_degrees = Vector3(elevation, yaw, 0.0)
		sun.light_color = sun_color
		sun.light_energy = applied_sun_energy
	if env != null:
		env.ambient_light_energy = applied_ambient_energy
		env.fog_light_color = base_fog_color().lerp(fog_color, 0.55)


func base_sun_energy() -> float:
	if weather != null:
		return float(weather.profile().get("sun_energy", 0.95))
	return 0.95


func base_ambient_energy() -> float:
	if weather != null:
		return float(weather.profile().get("ambient_energy", 1.0))
	return 1.0


func base_fog_color() -> Color:
	if weather != null:
		return weather.profile().get("fog_color", Color(0.80, 0.86, 0.92))
	return Color(0.80, 0.86, 0.92)


static func phase_name(t: float) -> String:
	## Dawn 0–20 s, day 20–140 s, evening 140–160 s, night 160–180 s.
	if t < 0.11:
		return "dawn"
	if t < 0.78:
		return "day"
	if t < 0.89:
		return "evening"
	return "night"
