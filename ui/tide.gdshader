shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The change of screens: water rises over one and drains away from the next.

uniform vec2 size = vec2(720.0, 1280.0);
uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float t = 0.0;
uniform vec4 deep = vec4(0.055, 0.094, 0.141, 1.0);
uniform vec4 crest = vec4(0.114, 0.259, 0.341, 1.0);
uniform vec4 foam = vec4(0.81, 0.89, 0.90, 1.0);

varying vec2 p;

void vertex() {
	p = UV * size;
}

vec4 row(vec4 under, float y, vec3 color, float line) {
	float d = p.y - y;
	vec3 c = mix(color, foam.rgb, exp(-pow((d - 2.0) / 2.6, 2.0)) * line);
	return mix(under, vec4(c, 1.0), smoothstep(-0.8, 0.8, d));
}

void fragment() {
	float y = mix(size.y + 30.0, -110.0, level);
	float swell = sin(p.x / 330.0 * TAU + t * 2.2) * 15.0 + sin(p.x / 140.0 * TAU - t * 2.9) * 5.0;
	vec4 c = row(vec4(0.0), y + swell, crest.rgb, 0.55);
	c = row(c, y + 44.0 - swell * 0.6 + sin(p.x / 210.0 * TAU - t * 1.7) * 9.0, mix(crest.rgb, deep.rgb, 0.5), 0.35);
	c = row(c, y + 92.0 + sin(p.x / 270.0 * TAU + t * 1.9) * 12.0, deep.rgb, 0.2);
	COLOR = c;
}
