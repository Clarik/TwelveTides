shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Up to three rows of waves, each in front of the last. The glitter lies under
// the moon and the lamp; the ripples spread from whatever stands in the water.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(720.0, 500.0);
uniform float above = 40.0;      // how far this reaches above the horizon
uniform float t = 0.0;
uniform int rows = 1;
uniform vec4 shape[3];           // offset from the horizon, height, speed, length
uniform vec4 tone[3];
uniform vec4 foam_tone = vec4(0.81, 0.89, 0.90, 1.0);
uniform vec4 moon_tone = vec4(0.0);
uniform vec4 lamp_tone = vec4(0.0);
uniform float moon_x = 100.0;
uniform float lamp_x = 600.0;
uniform vec3 ripple = vec3(360.0, 150.0, 0.0);   // where, how wide, how strong

varying vec2 p;

void vertex() {
	p = UV * size - vec2(0.0, above);
}

void fragment() {
	vec4 sum = vec4(0.0);
	float aa = max(fwidth(p.y), 0.4);
	float shine = smoothstep(0.50, 0.72,
			texture(noise, vec2(p.x / 260.0 + t * 0.020, p.y / 46.0 - t * 0.035)).r * 0.5
			+ texture(noise, vec2(p.x / 150.0 - t * 0.026, p.y / 24.0 + 0.3)).r * 0.5);
	for (int i = 0; i < rows; i++) {
		vec4 s = shape[i];
		float x = p.x / s.w * TAU;
		float w = sin(x + t * s.z) * s.y + sin(x * 2.3 - t * s.z * 1.4) * s.y * 0.30
				+ sin(x * 0.41 + t * s.z * 0.55 + float(i) * 2.0) * s.y * 0.55;
		float d = p.y - s.x - w;
		float cover = smoothstep(-aa, aa, d);
		float n = texture(noise, vec2(p.x / 520.0 + t * s.z * 0.018, p.y / 120.0 + float(i) * 0.37)).r;
		float calm = exp(-max(d, 0.0) / 70.0);
		vec3 c = tone[i].rgb;
		c *= 1.0 + 0.30 * exp(-max(d, 0.0) / 15.0) + (n - 0.5) * 0.35 * calm;
		float foam = exp(-pow((d - 1.6) / 1.7, 2.0)) * (0.16 + 0.55 * smoothstep(0.35, 0.75, n))
				+ smoothstep(0.55, 0.80, n) * exp(-max(d, 0.0) / 10.0) * 0.14;
		if (i == 0 && ripple.z > 0.0) {
			float r = length(vec2((p.x - ripple.x) / ripple.y, (d - 13.0) / 15.0));
			foam += smoothstep(0.55, 1.0, sin(r * 8.0 - t * 2.4)) * exp(-abs(r - 0.95) * 3.2) * 0.34 * ripple.z;
		}
		c = mix(c, foam_tone.rgb, clamp(foam, 0.0, 1.0));
		float reach = calm * shine;
		c += moon_tone.rgb * reach * exp(-pow((p.x - moon_x) / (70.0 + max(d, 0.0) * 1.2), 2.0));
		c += lamp_tone.rgb * reach * exp(-pow((p.x - lamp_x) / (46.0 + max(d, 0.0) * 1.1), 2.0));
		sum = mix(sum, vec4(c, 1.0), cover);
	}
	// The lowest row runs on under the cards and gets darker
	sum.rgb *= 1.0 - 0.32 * smoothstep(120.0, 620.0, p.y);
	COLOR = sum;
}
