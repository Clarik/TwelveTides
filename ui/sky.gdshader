shader_type canvas_item;
render_mode unshaded;
// Night sky with slow clouds, stars and a moon, turning into morning.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(720.0, 900.0);
uniform float hy = 700.0;
uniform float t = 0.0;
uniform vec4 top = vec4(0.04, 0.07, 0.11, 1.0);
uniform vec4 low = vec4(0.13, 0.26, 0.35, 1.0);
uniform vec2 moon = vec2(100.0, 200.0);
uniform float dawn = 0.0;

const vec3 PAPER = vec3(0.949, 0.910, 0.835);
varying vec2 p;

float hash(vec2 q) {
	vec3 a = fract(vec3(q.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	p = UV * size;
}

void fragment() {
	float k = clamp(p.y / (hy + 40.0), 0.0, 1.0);
	float night = 1.0 - dawn;
	vec3 c = mix(top.rgb, low.rgb, k * mix(0.55, 1.0, k));
	float md = length(p - moon);

	float n = texture(noise, p / vec2(1500.0, 520.0) + vec2(t * 0.0030, 0.0)).r * 0.6
			+ texture(noise, p / vec2(760.0, 250.0) - vec2(t * 0.0045, 0.3)).r * 0.4;
	float cloud = smoothstep(0.47, 0.76, n) * smoothstep(0.0, 0.3, k);

	vec2 cell = floor(p / 54.0);
	vec2 r = vec2(hash(cell), hash(cell + 71.0));
	float rad = mix(0.7, 2.1, pow(hash(cell + 13.0), 3.0));
	float far = length(p - (cell + 0.15 + 0.7 * r) * 54.0);
	float twinkle = 0.6 + 0.4 * sin(t * mix(0.5, 1.9, r.x) + r.y * 40.0);
	float star = smoothstep(rad + 0.9, rad - 0.3, far) + 0.25 * exp(-far / (rad * 1.6));
	c += PAPER * star * step(0.45, hash(cell + 29.0)) * twinkle * 0.8 * night * (1.0 - cloud * 0.85) * (1.0 - k * 0.6);

	vec3 lit = mix(low.rgb * 1.2 + 0.015, PAPER, (0.05 + 0.30 * exp(-md / 190.0)) * night + 0.45 * dawn);
	c = mix(c, lit, cloud * 0.38);

	c += vec3(0.70, 0.82, 1.0) * (exp(-md / 70.0) * 0.20 + exp(-md / 260.0) * 0.07) * night;
	float disc = smoothstep(34.7, 33.3, md) * smoothstep(28.3, 29.7, length(p - moon - vec2(13.0, -7.0)));
	c = mix(c, PAPER, disc * 0.95 * night);

	float sd = length(p - vec2(size.x * 0.3, hy + 40.0 - 90.0 * dawn));
	c += vec3(1.0, 0.70, 0.40) * exp(-sd / 210.0) * 0.5 * dawn;
	c = mix(c, vec3(1.0, 0.94, 0.81), smoothstep(61.0, 59.0, sd) * dawn);

	// A grain too fine to see, which keeps the dark colours from showing bands
	c += (hash(floor(FRAGCOORD.xy)) - 0.5) / 160.0;
	COLOR = vec4(c, 1.0);
}
