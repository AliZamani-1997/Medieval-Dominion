shader_type sky;

// Graphics upgrade G4 (docs/quality/Graphics.md §5, §8, §13): procedural sky with a horizon
// gradient, sun disc and glow, drifting fbm clouds (coverage driven by the weather), stars at
// night and a horizon haze. Driven by DayCycle (sun direction/colour/night factor) and
// WorldDecor (cloud cover, haze). Works on the GL Compatibility renderer.

uniform vec4 zenith_color : source_color = vec4(0.22, 0.40, 0.72, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.74, 0.84, 0.94, 1.0);
uniform vec4 ground_color : source_color = vec4(0.38, 0.44, 0.34, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec3 sun_direction = vec3(0.35, 0.70, 0.50);
uniform float sun_energy = 1.0;
uniform float cloud_cover = 0.25;
uniform float cloud_speed = 0.012;
uniform vec4 cloud_lit : source_color = vec4(1.0, 0.98, 0.95, 1.0);
uniform vec4 cloud_shadow : source_color = vec4(0.55, 0.60, 0.68, 1.0);
uniform float night_factor = 0.0;
uniform float star_intensity = 0.7;
uniform vec4 haze_color : source_color = vec4(0.80, 0.85, 0.92, 1.0);
uniform float haze_strength = 0.35;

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

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		amplitude *= 0.5;
	}
	return value;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 sun_dir = normalize(sun_direction);
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// Sky gradient: horizon colour toward the zenith.
	vec3 col = mix(horizon_color.rgb, zenith_color.rgb, pow(up, 0.55));

	// Sun: soft glow, a tight corona and a small bright disc (dimmer at night).
	float daylight = 1.0 - night_factor * 0.85;
	col += sun_color.rgb * (pow(sun_dot, 10.0) * 0.22 + pow(sun_dot, 120.0) * 0.9) * sun_energy * daylight;
	col += sun_color.rgb * smoothstep(0.9992, 0.9998, sun_dot) * 2.5 * sun_energy * daylight;

	// Stars: sparse twinkling points in the upper sky, hidden by clouds and daylight.
	if (night_factor > 0.01 && dir.y > 0.03) {
		vec2 sp = dir.xz / (dir.y + 0.35) * 90.0;
		float star = hash21(floor(sp));
		float twinkle = 0.6 + 0.4 * sin(TIME * 2.0 + star * 40.0);
		col += vec3(0.90, 0.93, 1.0) * step(0.9965, star) * twinkle * star_intensity * night_factor * (1.0 - cloud_cover * 0.85);
	}

	// Clouds: project the view direction onto a drifting cloud layer.
	if (dir.y > 0.015) {
		vec2 cuv = dir.xz / (dir.y + 0.12) * 0.55 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = fbm(cuv);
		float cover = clamp(cloud_cover, 0.0, 1.0);
		float edge = 1.0 - cover * 1.05;
		float c = smoothstep(edge, edge + 0.32, n);
		c *= smoothstep(0.015, 0.12, dir.y);
		float lit = clamp(0.50 + (n - edge) * 1.6 + sun_dot * 0.30, 0.0, 1.0);
		vec3 ccol = mix(cloud_shadow.rgb, cloud_lit.rgb, lit) * mix(1.0, 0.22, night_factor);
		col = mix(col, ccol, clamp(c * 0.92, 0.0, 1.0));
	}

	// Horizon haze, then the ground half of the sky.
	col = mix(col, haze_color.rgb, haze_strength * pow(1.0 - up, 3.0) * (1.0 - night_factor * 0.7));
	col = mix(col, ground_color.rgb, smoothstep(0.0, -0.25, dir.y));
	COLOR = col;
}
