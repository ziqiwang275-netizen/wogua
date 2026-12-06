shader_type canvas_item;
// 两张夜路净底在树干的暗部交叠 120 个原画像素，地线与人物不参与混合。
void fragment() {
	vec4 c = texture(TEXTURE,UV);
	float x = floor(UV.x*960.0);
	COLOR = vec4(c.rgb, c.a*smoothstep(0.0,120.0,x));
}
