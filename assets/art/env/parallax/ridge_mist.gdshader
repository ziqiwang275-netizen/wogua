shader_type canvas_item;
render_mode unshaded;

// One strip covers a ridge and its reflection. The half-texel sampling
// keeps both ends and the base on source pixels when the camera moves.
uniform sampler2D ridge : source_color, filter_nearest, repeat_disable;
uniform sampler2D fog_noise : filter_linear, repeat_enable;
uniform int trim_left = 0;
uniform vec3 night_tint = vec3(0.56, 0.64, 0.72);
uniform vec4 mist_color : source_color = vec4(0.365, 0.447, 0.549, 1.0);
uniform float density : hint_range(0.0, 0.5) = 0.25;
uniform float wind = 0.005;
uniform float phase = 0.0;

void fragment() {
	vec2 size_px = vec2(textureSize(ridge, 0));
	float width_px = size_px.x - float(trim_left);
	float x = floor(UV.x * (2.0 * width_px));
	float y = floor(UV.y * 270.0);
	float mirror_x = min(x, 2.0 * width_px - 1.0 - x);
	vec2 texel = vec2(float(trim_left) + mirror_x, clamp(y, 0.0, size_px.y - 1.0));
	vec4 rock = texture(ridge, (texel + 0.5) / size_px);
	// Two drifting scales distort the mist bank. Integer x frequencies
	// and seamless engine noise keep the repeat boundary continuous.
	float u = (x + 0.5) / (2.0 * width_px);
	float broad = texture(fog_noise, vec2(u + TIME * wind, y * 0.006 + phase)).r;
	float wisps = texture(fog_noise, vec2(u * 3.0 - TIME * wind * 0.65, y * 0.023 + phase)).r;
	float bend = texture(fog_noise, vec2(u + TIME * wind, phase + 0.32)).r;
	float height = y + (bend - 0.5) * 29.0;
	float bank = smoothstep(44.0, 66.0, height) * (1.0 - smoothstep(78.0, 109.0, height));
	float fog = density * bank * smoothstep(0.16, 0.82, broad * 0.50 + wisps * 0.50);
	float coverage = step(0.5, rock.a);
	float alpha = fog + coverage * (1.0 - fog);
	vec3 rgb = mist_color.rgb * fog + rock.rgb * night_tint * coverage * (1.0 - fog);
	COLOR = vec4(rgb / max(alpha, 0.0001), alpha);
}
