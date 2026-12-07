shader_type canvas_item;

// 在幼魂原有轮廓上按源像素消散，不切换成原样板的成人头巾轮廓。
uniform float fade : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float grain = fract(dot(mod(cell, vec2(7.0, 13.0)), vec2(0.572, 0.235)));
	float from_hem = 1.0 - fract(UV.y);
	float keep = step(fade, 0.52 * grain + 0.48 * from_hem);
	COLOR.a *= keep;
}
