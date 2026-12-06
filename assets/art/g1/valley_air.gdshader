shader_type canvas_item;

// A moving ribbon in the existing valley only. Never scroll or distort the painted road.
uniform sampler2D cloud : repeat_enable, filter_linear;
uniform bool cliff = false;
uniform float drift = 0.0;

void fragment() {
	vec4 rock = texture(TEXTURE, UV);
	vec2 p = floor(UV * vec2(960.0,540.0));
	float h = cliff ? 319.0 - p.x * 0.12 : 296.0 + p.x * 0.12;
	float band = 1.0 - smoothstep(5.0, cliff ? 28.0 : 42.0, abs(p.y - h));
	float side = cliff ? smoothstep(40.0, 104.0, p.x) * (1.0 - smoothstep(158.0, 206.0, p.x))
		: smoothstep(92.0, 200.0, p.x) * (1.0 - smoothstep(337.0, 480.0, p.x));
	float noise = texture(cloud,vec2((p.x - drift) / 216.0 - TIME * 0.016, p.y / 51.0)).r;
	float air = band * side * smoothstep(0.34,0.75,noise);
	COLOR = vec4(mix(rock.rgb,vec3(0.27843,0.35686,0.46667),air*0.22),rock.a);
}

