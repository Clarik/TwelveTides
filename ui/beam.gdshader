shader_type canvas_item;
render_mode unshaded, blend_add;
// The lighthouse's turning light: two soft beams and a glow around the lamp.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(720.0, 900.0);
uniform vec2 lamp = vec2(600.0, 500.0);
uniform float angle = 0.0;
uniform float t = 0.0;
uniform float on = 1.0;
uniform float flare = 0.0;

varying vec2 p;

void vertex() {
	p = UV * size;
}

void fragment() {
	vec2 d = p - lamp;
	float sum = 0.0;
	float haze = 0.7 + 0.6 * texture(noise, p / vec2(620.0, 330.0) + vec2(t * 0.012, 0.0)).r;
	for (int i = 0; i < 2; i++) {
		float a = angle + float(i) * PI;
		// Squashed, so it seems to sweep towards us and away
		vec2 dir = normalize(vec2(cos(a), sin(a) * 0.20 - 0.05));
		float near = 0.5 + 0.5 * sin(a);
		float along = dot(d, dir);
		float across = abs(dot(d, vec2(-dir.y, dir.x)));
		float wide = 7.0 + max(along, 0.0) * (0.045 + 0.10 * near);
		sum += smoothstep(0.0, 26.0, along) * exp(-pow(across / wide, 2.0) * 1.7) * exp(-along / 780.0) * mix(0.75, 1.0, near);
	}
	float r = length(d);
	float facing = pow(abs(sin(angle)), 10.0);
	float glow = exp(-r / 16.0) * 0.75 + exp(-r / 62.0) * (0.20 + 0.14 * facing) + exp(-r / 260.0) * flare * 0.8;
	COLOR = vec4(vec3(1.0, 0.89, 0.62) * (sum * haze * (0.27 + flare * 0.6) + glow) * on, 1.0);
}
