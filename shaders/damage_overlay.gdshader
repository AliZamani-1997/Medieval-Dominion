shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Graphics upgrade G7 (docs/quality/Graphics.md §11): soot and crack overlay for damaged
// buildings. Drawn as `material_overlay` over the untouched building meshes; `damage`
// (0..1) comes from the existing gameplay condition (1 - house_condition). Visual only.

uniform float damage = 0.0;
uniform vec4 soot_color : source_color = vec4(0.10, 0.09, 0.08, 1.0);
uniform vec4 char_color : source_color = vec4(0.15, 0.09, 0.05, 1.0);
uniform float pattern_scale = 0.55;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.62 + vnoise(p * 2.1 + 5.3) * 0.38;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * pattern_scale + vec2(world_pos.y * 0.9, world_pos.y * 0.35);
	float n = fbm2(p);
	// Soot patches grow with damage and sit heavier low on the walls (fire smoke rises).
	float low = 1.0 - smoothstep(0.0, 4.5, world_pos.y);
	float soot = smoothstep(0.62 - damage * 0.50, 0.90, n + low * 0.18) * damage;
	// Thin crack ridges appear once the damage is past light wear.
	float ridge = abs(fbm2(p * 2.4 + 11.7) - 0.5);
	float cracks = (1.0 - smoothstep(0.0, 0.035, ridge)) * smoothstep(0.35, 0.80, damage);
	ALBEDO = mix(soot_color.rgb, char_color.rgb, clamp(cracks, 0.0, 1.0));
	ALPHA = clamp(soot * 0.76 + cracks * 0.85, 0.0, 0.92);
}
