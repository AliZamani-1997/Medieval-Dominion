class_name WaterMaterial
extends RefCounted
## S13 shared water material (Graphics §12): wraps res://shaders/water.gdshader with the
## default pond colours. Used by the village pond (WorldDecor) and the region lake
## (TerrainRegion). Visual only.

const SHADER_PATH := "res://shaders/water.gdshader"


static func shader() -> Shader:
	if not ResourceLoader.exists(SHADER_PATH):
		return null
	return load(SHADER_PATH) as Shader


static func make(deep: Color = Color(0.08, 0.22, 0.32, 0.92), shallow: Color = Color(0.20, 0.42, 0.50, 0.88),
		wave_speed: float = 0.6) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var water_shader := shader()
	if water_shader != null:
		material.shader = water_shader
	material.set_shader_parameter("deep_color", deep)
	material.set_shader_parameter("shallow_color", shallow)
	material.set_shader_parameter("wave_speed", wave_speed)
	return material
