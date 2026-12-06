shader_type canvas_item;
// 暖地光从提灯处铺向左槛。暗室和冷窗不随曝光改变。
uniform float reach : hint_range(0.0, 1.0) = 0.0;
uniform vec2 source = vec2(327.0, 165.0);
void fragment() {
	vec4 tile = texture(TEXTURE,UV);
	vec2 d = (floor(UV*vec2(679.0,276.0))-source) * vec2(1.0,1.52);
	float edge = length(d);
	float light = clamp((reach*442.0-edge)/76.0,0.0,1.0);
	COLOR = vec4(tile.rgb,tile.a*floor(light*7.0+0.5)/7.0);
}
