shader_type canvas_item;
render_mode unshaded;
uniform float reach = 250.0;
varying vec2 local_point;
void vertex() {
	local_point = VERTEX;
}
void fragment() {
	float distance_fade = 1.0 - smoothstep(0.10, 0.92, length(local_point) / max(reach, 1.0));
	float side = abs(local_point.y) / max(1.0, local_point.x * 0.625);
	COLOR.a *= (1.0 - smoothstep(0.14, 1.0, side)) * distance_fade * (0.69 + 0.035 * sin(TIME * 5.2) + 0.018 * sin(TIME * 9.1));
}
