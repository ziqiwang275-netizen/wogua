shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ridge : source_color, filter_nearest, repeat_disable;
uniform sampler2D front_ridge : filter_nearest, repeat_disable;
uniform sampler2D fog_noise : filter_linear, repeat_enable;
uniform bool has_front_ridge = false;
uniform float front_u_offset = 0.0;
uniform float road_foot_v = 1.0;
uniform float bank_height = 32.0; // Height of the mist in the exported texture's pixels.
uniform vec4 mist_color : source_color = vec4(0.227, 0.306, 0.424, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.0;
uniform float wind = 0.006;
uniform float phase = 0.0;

float mirrored_x(float u, float width) {
	float column = floor(fract(u) * width * 2.0);
	return (min(column, width * 2.0 - 1.0 - column) + 0.5) / width;
}

void fragment() {
	vec2 size_px = vec2(textureSize(ridge, 0));
	float y = floor(UV.y * size_px.y) + 0.5;
	vec2 sample_uv = vec2(mirrored_x(UV.x, size_px.x), y / size_px.y);
	vec4 rock = texture(ridge, sample_uv);
	COLOR = rock;
	if (rock.a > 0.0 && density > 0.0) {
		float broad = texture(fog_noise, vec2(UV.x * 3.0 + TIME * wind, y * 0.004 + phase)).r;
		float wisp = texture(fog_noise, vec2(UV.x * 6.0 - TIME * wind * 0.65, y * 0.017 + phase + broad * 0.25)).r;
		float height = bank_height * mix(0.68, 1.16, broad);
		float foot = 0.0;
		if (has_front_ridge) {
			// Only the strip immediately above the next ridge's silhouette is visible.
			float fx = mirrored_x(UV.x + front_u_offset, size_px.x);
			for (int i = 0; i < 8; i++) {
				float reach = height * (float(i) + 0.5) / 8.0;
				foot += texture(front_ridge, vec2(fx, (floor(y + reach) + 0.5) / size_px.y)).a / 8.0;
			}
			foot = smoothstep(0.0, 1.0, foot);
		} else {
			float road_y = road_foot_v * size_px.y;
			foot = smoothstep(road_y - height, road_y - 3.0, y)
				* (1.0 - smoothstep(road_y, road_y + height * 0.30, y));
		}
		float below_crest = texture(ridge, sample_uv - vec2(0.0, 5.0 / size_px.y)).a;
		float ribbon = 0.5 + 0.5 * sin(y * 0.19 + broad * 9.0 + wisp * 4.0 + TIME * wind * 19.0);
		float clouds = smoothstep(0.23, 0.76, 0.45 * broad + 0.55 * wisp);
		COLOR = vec4(mix(rock.rgb, mist_color.rgb, foot * below_crest * density * mix(0.36, 1.0, clouds) * mix(0.72,1.0,ribbon)), rock.a);
	}
}
