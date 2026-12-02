shader_type canvas_item;
render_mode unshaded;

// One strip covers a ridge and its reflection. The half-texel sampling
// keeps both ends and the base on source pixels when the camera moves.
uniform sampler2D ridge : source_color, filter_nearest, repeat_disable;
uniform sampler2D fog_noise : filter_linear, repeat_enable;
uniform sampler2D front_ridge : filter_nearest, repeat_disable;
uniform bool has_front_ridge = false;
uniform float front_u_offset = 0.0;
uniform float bank_height = 15.0; // Art pixels above the visible foot.
uniform vec4 mist_color : source_color = vec4(0.365, 0.447, 0.549, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.0;
uniform float wind = 0.005;
uniform float phase = 0.0;

void fragment() {
	vec2 size_px = vec2(textureSize(ridge, 0));
	float width_px = size_px.x;
	float x = floor(UV.x * (2.0 * width_px));
	float y = floor(UV.y * 270.0);
	float mirror_x = min(x, 2.0 * width_px - 1.0 - x);
	// 480 art pixels span one screen; sample the 640-wide drawing isotropically.
	float source_y = floor(UV.y * 270.0 * width_px / 480.0);
	vec2 texel = vec2(mirror_x, min(source_y, size_px.y - 1.0));
	vec4 rock = texture(ridge, (texel + 0.5) / size_px);
	COLOR = rock;
	if (density > 0.0 && rock.a > 0.0) {
		float u = (x + 0.5) / (2.0 * width_px);
		float broad = texture(fog_noise, vec2(u + TIME * wind, y * 0.008 + phase)).r;
		float height = bank_height * mix(0.7, 1.0, broad);
		float foot = 0.0;
		if (has_front_ridge) {
			// The mountain in front defines the visible foot of this mountain.
			float front_u = fract(u + front_u_offset);
			float front_x = 1.0 - abs(2.0 * front_u - 1.0);
			for (int i = 0; i < 8; i++) {
				float reach = height * (float(i) + 0.5) / 8.0;
				float row = (y + reach) * width_px / 480.0;
				foot += texture(front_ridge, vec2(front_x, (floor(row) + 0.5) / size_px.y)).a / 8.0;
			}
			foot = smoothstep(0.0, 1.0, foot);
		} else {
			// The bottom of the near painting meets the road in both chapters.
			float base_y = size_px.y * 480.0 / width_px;
			foot = smoothstep(base_y - height, base_y - 3.0, y)
				* (1.0 - smoothstep(base_y, base_y + 4.0, y));
		}
		// Keep even a narrow peak visible where two silhouettes cross.
		float below_crest = texture(ridge, (texel + vec2(0.5, -4.5)) / size_px).a;
		float wisps = texture(fog_noise, vec2(u * 2.0 - TIME * wind * 0.65,
			y * 0.024 + phase + broad * 0.25)).r;
		float eddies = smoothstep(0.22, 0.78, broad * 0.45 + wisps * 0.55);
		vec3 fog_tone = mist_color.rgb * mix(0.57, 1.0, eddies);
		float fog = density * foot * below_crest * mix(0.72, 1.0, eddies);
		COLOR = vec4(mix(rock.rgb, fog_tone, fog), rock.a);
	}
}
