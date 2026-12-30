shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// S13 animated water (Graphics §12): gentle vertex waves plus a moving ripple pattern on
// the surface, shared by the village pond and the region lake. Visual only.

uniform vec4 deep_color : source_color = vec4(0.08, 0.22, 0.32, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.20, 0.42, 0.50, 0.88);
uniform float wave_speed = 0.6;
uniform float wave_strength = 0.03;
uniform float ripple_scale = 3.5;

void vertex() {
	float wave = sin((VERTEX.x + VERTEX.z) * 1.3 + TIME * wave_speed)
		+ sin((VERTEX.x - VERTEX.z) * 2.1 - TIME * wave_speed * 1.4);
	VERTEX.y += wave * 0.5 * wave_strength;
}

void fragment() {
	float ripple = sin((UV.x + UV.y) * ripple_scale * 6.283 + TIME * wave_speed * 2.0)
		+ sin((UV.x - UV.y) * ripple_scale * 4.7 - TIME * wave_speed * 1.6);
	float blend = clamp(0.5 + 0.25 * ripple, 0.0, 1.0);
	vec3 base = mix(deep_color.rgb, shallow_color.rgb, blend);
	ALBEDO = base;
	ALPHA = mix(deep_color.a, shallow_color.a, blend);
	ROUGHNESS = 0.08 + 0.05 * blend;
	METALLIC = 0.15;
	EMISSION = base * 0.04;
}
