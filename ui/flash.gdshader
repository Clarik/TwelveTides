shader_type canvas_item;
// Turns a drawing white (hit), gold (tamed) or dark (beaten).
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint.rgb, amount);
}
