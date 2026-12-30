shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Graphics upgrade G2 (docs/quality/Graphics.md §2): leaf / foliage surface with wind sway,
// seasonal tint, per-instance colour variation and snow dusting. Used by FoliageMaterial
// for the "MH_Foliage" surface of tree meshes; bark keeps its imported material. Visual only.

uniform vec4 albedo_color : source_color = vec4(0.44, 0.58, 0.21, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform float roughness_value = 0.65;
uniform float wind_height_min = 1.2;
uniform float wind_height_max = 4.6;
uniform float wind_strength = 0.35;
uniform float wind_speed = 1.4;
uniform float wind_dir = 0.65;
uniform float tint_strength = 1.0;
uniform float snow_amount = 0.0;
uniform float snow_cap = 0.55;
uniform vec4 snow_color : source_color = vec4(0.90, 0.93, 0.97, 1.0);
uniform vec4 season_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec3 v_tint;
varying vec3 world_normal;

void vertex() {
	v_tint = COLOR.rgb;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp((VERTEX.y - wind_height_min) / max(wind_height_max - wind_height_min, 0.01), 0.0, 1.0);
	h = h * h;
	float phase = wp.x * 0.37 + wp.z * 0.29;
	float sway = sin(TIME * wind_speed + phase) + 0.45 * sin(TIME * wind_speed * 2.3 + phase * 1.7 + 1.3);
	float gust = 0.72 + 0.28 * sin(TIME * 0.37 + wp.x * 0.05 + wp.z * 0.04);
	vec2 dir = vec2(cos(wind_dir), sin(wind_dir));
	VERTEX.xz += dir * (sway * wind_strength * gust * h);
	VERTEX.y += sin(TIME * wind_speed * 1.7 + phase * 2.1) * 0.015 * wind_strength * h;
}

void fragment() {
	vec3 base = albedo_color.rgb;
	if (use_texture) {
		base *= texture(albedo_texture, UV).rgb;
	}
	base *= v_tint;
	base = mix(base, base * season_tint.rgb, tint_strength);
	float snow = clamp(snow_amount * smoothstep(0.15, 0.80, world_normal.y) * snow_cap, 0.0, 1.0);
	ALBEDO = mix(base, snow_color.rgb, snow);
	ROUGHNESS = mix(roughness_value, 0.85, snow);
	METALLIC = 0.0;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.18, 0.20, 0.08) * (1.0 - snow);
}
