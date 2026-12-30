shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Graphics upgrade G1 (docs/quality/Graphics.md §1): procedural multi-layer terrain.
// Vertex colour carries the layer masks: R = rock, G = sand, B = dirt / road corridor;
// grass is the base layer. World-space value noise adds macro patches, dry streaks,
// grain, strata and detail bump, so nothing tiles and every map size looks the same.
// Wetness darkens and glosses the ground, snow settles on flat high ground, and the
// season tint multiplies grass/rock/sand/dirt. Visual only.

uniform vec4 grass_a : source_color = vec4(0.34, 0.44, 0.24, 1.0);
uniform vec4 grass_b : source_color = vec4(0.42, 0.47, 0.25, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.56, 0.53, 0.31, 1.0);
uniform vec4 rock_color : source_color = vec4(0.45, 0.43, 0.40, 1.0);
uniform vec4 rock_dark : source_color = vec4(0.30, 0.29, 0.27, 1.0);
uniform vec4 sand_color : source_color = vec4(0.72, 0.64, 0.46, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.40, 0.32, 0.22, 1.0);
uniform vec4 mud_color : source_color = vec4(0.25, 0.21, 0.16, 1.0);
uniform vec4 snow_color : source_color = vec4(0.90, 0.93, 0.97, 1.0);
uniform vec4 season_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
uniform float bump_strength = 0.55;
uniform float macro_scale = 0.035;
uniform float detail_scale = 0.42;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 layer_masks;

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
	return vnoise(p) * 0.65 + vnoise(p * 2.07 + 13.1) * 0.35;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	layer_masks = COLOR.rgb;
}

void fragment() {
	vec2 p = world_pos.xz;
	float macro = fbm2(p * macro_scale);
	float macro2 = vnoise(p * macro_scale * 2.3 + 31.7);
	float detail = vnoise(p * detail_scale);
	float detail2 = vnoise(p * detail_scale * 2.9 + 7.3);
	vec3 wn = normalize(world_normal);
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);

	// Layer masks with noisy edges so no layer boundary is a hard line.
	float rock = clamp(layer_masks.r + smoothstep(0.16, 0.42, slope) * 0.9, 0.0, 1.0);
	rock = smoothstep(0.35, 0.62, rock + (detail - 0.5) * 0.30);
	float sand = smoothstep(0.30, 0.65, layer_masks.g + (detail2 - 0.5) * 0.25) * (1.0 - rock);
	float dirt = smoothstep(0.25, 0.60, layer_masks.b + (detail - 0.5) * 0.45) * (1.0 - rock);

	// Grass: macro patches, dry streaks, fine grain, season tint.
	vec3 grass = mix(grass_a.rgb, grass_b.rgb, macro);
	grass = mix(grass, grass_dry.rgb, smoothstep(0.55, 0.85, macro2) * 0.55);
	grass *= 0.86 + 0.28 * detail;
	grass *= season_tint.rgb;

	// Rock: strata bands and lighter weathered faces.
	float strata = vnoise(vec2(p.x * 0.11 + p.y * 0.05, world_pos.y * 0.9 + p.y * 0.03));
	vec3 rock_col = mix(rock_dark.rgb, rock_color.rgb, strata);
	rock_col *= 0.82 + 0.36 * detail2;
	rock_col *= season_tint.rgb;

	// Sand and dirt / mud.
	vec3 sand_col = sand_color.rgb * (0.86 + 0.26 * detail2) * season_tint.rgb;
	vec3 dirt_col = mix(dirt_color.rgb, mud_color.rgb, clamp(wetness * 0.85 + (detail - 0.5) * 0.25, 0.0, 1.0));
	dirt_col *= 0.85 + 0.30 * detail;

	vec3 col = grass;
	col = mix(col, sand_col, sand);
	col = mix(col, dirt_col, dirt);
	col = mix(col, rock_col, rock);

	// Snow settles on flat ground (less on steep rock); wetness darkens and glosses.
	float snow = snow_cover * smoothstep(0.15, 0.60, wn.y + (detail2 - 0.5) * 0.25) * (1.0 - rock * 0.75);
	snow = clamp(snow, 0.0, 1.0);
	col = mix(col, snow_color.rgb, snow);
	col *= mix(1.0, 0.70, wetness * (1.0 - snow));

	float rough = mix(0.95, 0.86, rock);
	rough = mix(rough, 0.97, sand);
	rough = mix(rough, 0.90, dirt);
	rough = mix(rough, 0.55, snow);
	rough = mix(rough, 0.38, wetness * (1.0 - snow));

	// Detail bump from the noise gradient (three extra taps, world-space).
	float e = 0.35;
	float h0 = detail + detail2 * 0.5;
	float hx = vnoise((p + vec2(e, 0.0)) * detail_scale) + vnoise((p + vec2(e, 0.0)) * detail_scale * 2.9 + 7.3) * 0.5;
	float hz = vnoise((p + vec2(0.0, e)) * detail_scale) + vnoise((p + vec2(0.0, e)) * detail_scale * 2.9 + 7.3) * 0.5;
	float bump = bump_strength * (1.0 - snow * 0.65) * (1.0 - rock * 0.35);
	vec3 perturbed = normalize(wn + vec3(h0 - hx, 0.0, h0 - hz) * bump * 3.0);

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(perturbed, 0.0)).xyz);
}
