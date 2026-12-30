shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Graphics upgrade G6 (docs/quality/Graphics.md §7): animated water for the village pond and
// the region lake. Radial depth (deep centre -> shallow shore), animated normal from ripple
// derivatives, fresnel sky reflection colour, sun glint through low roughness, animated
// shoreline foam and a light translucency. `deep_color`, `shallow_color` and `wave_speed`
// keep their S13 meaning. Visual only.

uniform vec4 deep_color : source_color = vec4(0.06, 0.17, 0.26, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.20, 0.42, 0.48, 0.88);
uniform vec4 foam_color : source_color = vec4(0.86, 0.92, 0.95, 1.0);
uniform vec4 reflection_color : source_color = vec4(0.62, 0.74, 0.86, 1.0);
uniform float wave_speed = 0.6;
uniform float wave_strength = 0.03;
uniform float ripple_scale = 3.5;
uniform float disc_radius = 5.5;
uniform float foam_width = 0.14;
uniform float clarity = 0.55;
uniform float fresnel_power = 3.0;

varying float v_radial;

void vertex() {
	float wave = sin((VERTEX.x + VERTEX.z) * 1.3 + TIME * wave_speed)
		+ sin((VERTEX.x - VERTEX.z) * 2.1 - TIME * wave_speed * 1.4);
	VERTEX.y += wave * 0.5 * wave_strength;
	v_radial = clamp(length(VERTEX.xz) / max(disc_radius, 0.01), 0.0, 1.0);
}

void fragment() {
	float t = TIME * wave_speed;
	// Two crossing ripple trains; their analytic derivatives tilt the surface normal.
	float phase_a = (UV.x + UV.y) * ripple_scale * 6.283 + t * 2.0;
	float phase_b = (UV.x - UV.y) * ripple_scale * 4.7 - t * 1.6;
	float ripple = sin(phase_a) + sin(phase_b);
	float tilt_x = cos(phase_a) + 0.72 * cos(phase_b);
	float tilt_z = cos(phase_a) - 0.72 * cos(phase_b);
	float calm = mix(0.35, 1.0, 1.0 - v_radial * 0.5);
	vec3 wn = normalize(vec3(tilt_x * 0.16 * calm, 1.0, tilt_z * 0.16 * calm));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Depth: deep in the middle, shallow toward the shore, with a little ripple mixing.
	float shore = smoothstep(0.45, 1.0, v_radial + (ripple * 0.04));
	float blend = clamp(shore + 0.18 * ripple, 0.0, 1.0);
	vec3 body = mix(deep_color.rgb, shallow_color.rgb, blend);

	// Fresnel: grazing angles reflect the sky colour, steep angles show the water body.
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, fresnel_power);
	vec3 col = mix(body, reflection_color.rgb, clamp(fresnel * 0.8, 0.0, 1.0));

	// Animated shoreline foam ring (wavy inner edge, strongest right at the rim).
	float angle = atan(UV.y - 0.5, UV.x - 0.5);
	float edge = v_radial + 0.035 * sin(angle * 16.0 + t * 3.0) + 0.02 * sin(angle * 29.0 - t * 4.3);
	float foam = smoothstep(1.0 - foam_width, 1.0 - foam_width * 0.25, edge);
	foam *= 0.75 + 0.25 * sin(angle * 40.0 + ripple * 2.0 + t * 5.0);
	col = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0));

	ALBEDO = col;
	ALPHA = mix(mix(deep_color.a, shallow_color.a, blend), 1.0, max(fresnel * 0.65, foam));
	ROUGHNESS = mix(0.06, 0.55, clamp(foam, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = 0.65;
	EMISSION = col * (0.03 + 0.02 * clarity);
}
