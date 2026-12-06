shader_type canvas_item;
render_mode unshaded;
uniform sampler2D weather : repeat_enable, filter_linear;
void fragment() {
	vec2 p = floor(UV * vec2(960.,540.)) / vec2(960.,540.);
	vec2 drift = vec2(TIME * .0024, 0.);
	float broad = texture(weather, p * vec2(.66,3.3) - drift).r;
	float detail = texture(weather, p * vec2(1.6,5.2) - drift * 1.45 + vec2(.13,broad*.12)).r;
	float field = broad*.70 + detail*.30;
	float body = smoothstep(.33,.72,field);
	float edge = smoothstep(.39,.52,field) * (1.-smoothstep(.52,.65,field));
	COLOR = vec4(mix(vec3(.075,.102,.152),vec3(.246,.306,.393),edge*.32),body*.42*(1.-smoothstep(.48,.82,p.y)));
}
