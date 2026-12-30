shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Graphics upgrade G4 (docs/quality/Graphics.md §5, §10): upright camera-facing torch flame
// with a wobbling teardrop body and a brighter core, additive and unshaded so it stays
// readable from the isometric camera and feeds the environment glow. Visual only.

uniform vec4 outer_color : source_color = vec4(1.0, 0.42, 0.10, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.90, 0.55, 1.0);
uniform float intensity = 1.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

void vertex() {
	// Upright camera-facing billboard (keeps the node origin, uses the view axes).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;
	float wob = (noise1(TIME * 5.3) - 0.5) * 0.5 * y;
	float width = mix(0.62, 0.06, pow(y, 0.75)) * (0.85 + 0.3 * noise1(TIME * 6.7 + 3.0));
	float body = smoothstep(width, width * 0.25, abs(x + wob));
	body *= smoothstep(0.0, 0.07, y) * smoothstep(1.0, 0.72, y);
	float core = smoothstep(width * 0.5, 0.0, abs(x + wob)) * smoothstep(0.05, 0.45, y) * smoothstep(0.9, 0.5, y);
	vec3 col = mix(outer_color.rgb, inner_color.rgb, core);
	float flick = 0.85 + 0.15 * sin(TIME * 12.0) + 0.2 * (noise1(TIME * 9.0) - 0.5);
	ALBEDO = col * intensity * flick * 1.6;
	ALPHA = clamp(body, 0.0, 1.0);
}
