shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 p = (floor(UV * 96.0) + 0.5) / 96.0 - 0.5;
	float radius = length(p);
	float disc = 1.0 - smoothstep(0.154, 0.161, radius);
	float halo = exp(-radius * radius * 28.0) * (1.0 - smoothstep(0.35, 0.50, radius)) * 0.14;
	float flecks = sin(p.x * 86.0 + sin(p.y * 40.0)) * sin(p.y * 63.0 - p.x * 25.0);
	float mare = smoothstep(-0.45, 0.7, flecks + p.x * 4.0) * 0.045;
	COLOR = vec4(COLOR.rgb * (1.0 - mare * disc), max(halo, disc * 0.88) * COLOR.a);
}
