shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Graphics upgrade G2 (docs/quality/Graphics.md §2): procedural grass tuft shader.
// Wind sway grows with blade height, base and tip colours blend over the blade, the
// season tint follows the world and snow dusts the tips. Per-instance colour (COLOR)
// varies each tuft. Visual only.

uniform vec4 base_color : source_color = vec4(0.19, 0.31, 0.12, 1.0);
uniform vec4 tip_color : source_color = vec4(0.45, 0.58, 0.25, 1.0);
uniform vec4 season_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 snow_color : source_color = vec4(0.90, 0.93, 0.97, 1.0);
uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform float snow_amount = 0.0;
uniform float blade_height = 0.46;

varying float v_h;

void vertex() {
	v_h = clamp(VERTEX.y / blade_height, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wp.x * 0.5 + wp.z * 0.4;
	float sway = sin(TIME * wind_speed + phase) + 0.4 * sin(TIME * wind_speed * 2.1 + phase * 1.3);
	float gust = 0.65 + 0.35 * sin(TIME * 0.31 + wp.x * 0.06 + wp.z * 0.05);
	VERTEX.xz += vec2(0.8, 0.35) * (sway * wind_strength * gust * v_h * v_h);
}

void fragment() {
	vec3 col = mix(base_color.rgb, tip_color.rgb, v_h) * season_tint.rgb * COLOR.rgb;
	float snow = clamp(snow_amount * 0.85, 0.0, 1.0);
	col = mix(col, snow_color.rgb, snow * (0.35 + 0.45 * v_h));
	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
