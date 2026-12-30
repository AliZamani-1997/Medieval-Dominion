class_name WaterMaterial
extends RefCounted
## S13 shared water material (Graphics §12) upgraded in G6 (docs/quality/Graphics.md §7):
## wraps res://shaders/water.gdshader with the default pond colours, radial depth radius,
## fresnel reflection and shoreline foam. Used by the village pond (WorldDecor) and the
## region lake (TerrainRegion). Visual only.

const SHADER_PATH := "res://shaders/water.gdshader"


static func shader() -> Shader:
	if not ResourceLoader.exists(SHADER_PATH):
		return null
	return load(SHADER_PATH) as Shader


static func make(deep: Color = Color(0.08, 0.22, 0.32, 0.92), shallow: Color = Color(0.20, 0.42, 0.50, 0.88),
		wave_speed: float = 0.6, disc_radius: float = 5.5) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var water_shader := shader()
	if water_shader != null:
		material.shader = water_shader
	material.set_shader_parameter("deep_color", deep)
	material.set_shader_parameter("shallow_color", shallow)
	material.set_shader_parameter("wave_speed", wave_speed)
	material.set_shader_parameter("disc_radius", disc_radius)
	material.set_shader_parameter("foam_color", Color(0.86, 0.92, 0.95, 1.0))
	material.set_shader_parameter("reflection_color", Color(0.62, 0.74, 0.86, 1.0))
	return material


static func set_weather(material: ShaderMaterial, wetness: float, snow_cover: float) -> void:
	## G6: rain and snow widen the foam ring a little.
	if material == null:
		return
	material.set_shader_parameter("foam_width",
		0.14 + 0.06 * clampf(wetness, 0.0, 1.0) + 0.05 * clampf(snow_cover, 0.0, 1.0))
