shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Lights the finished drawing of a beast: moon on its upper edge, shade near the
// water, and the flashes, darkness and gold that go with what happens to it.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float t = 0.0;
uniform float deep : hint_range(0.0, 1.0) = 0.0;      // still under water
uniform float flash : hint_range(0.0, 1.0) = 0.0;     // just hit
uniform float gold : hint_range(0.0, 1.0) = 0.0;      // turning into a card
uniform float gone : hint_range(0.0, 1.0) = 0.0;      // how much has blown away
uniform float anger : hint_range(0.0, 1.0) = 0.0;
uniform vec4 water = vec4(0.05, 0.12, 0.19, 1.0);

void fragment() {
	// The body sways a little, more at the top than at the waterline
	vec2 uv = UV;
	uv.x += sin(uv.y * 7.0 + t * 1.5) * 0.0055 * (1.0 - uv.y);
	vec4 c = texture(TEXTURE, uv);
	float rim = clamp(c.a - texture(TEXTURE, uv + vec2(-0.011, -0.014)).a, 0.0, 1.0);
	float under = clamp(c.a - texture(TEXTURE, uv + vec2(0.016, 0.012)).a, 0.0, 1.0);
	float form = 0.92 + 0.22 * (1.0 - uv.y) + 0.10 * (0.5 - uv.x);
	c.rgb *= form;
	c.rgb *= 1.0 - under * 0.28;
	c.rgb += mix(vec3(0.62, 0.76, 0.90), vec3(1.0, 0.42, 0.28), anger) * rim * mix(0.42, 0.75, anger) * c.a;
	float wet = smoothstep(0.60, 0.84, uv.y);
	c.rgb = mix(c.rgb, water.rgb * c.a, wet * 0.62);
	c.rgb = mix(c.rgb, water.rgb * 0.55 * c.a, deep);
	c.rgb = mix(c.rgb, vec3(1.0, 0.97, 0.90) * c.a, flash);
	c.rgb = mix(c.rgb, vec3(1.0, 0.86, 0.52) * c.a, gold);
	// Blows away from the bottom up, glowing where it frays
	float n = texture(noise, UV * 1.7 + vec2(0.0, t * 0.03)).r * 0.75 + (1.0 - UV.y) * 0.25;
	float edge = gone * 1.15 - 0.08;
	float keep = smoothstep(edge, edge + 0.05, n);
	float fray = keep * (1.0 - smoothstep(edge + 0.05, edge + 0.16, n)) * step(0.001, gone);
	c *= keep;
	c.rgb += vec3(1.0, 0.78, 0.30) * fray * c.a;
	COLOR = c;
}
