shader_type canvas_item;
// 右柱内缘 1431 A。把裁切线藏在柱内，保留人物和手灯过门时的自然遮挡。
varying float world_x;
void vertex() {
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}
void fragment() {
	if (world_x >= 2876.0) { discard; }
}
