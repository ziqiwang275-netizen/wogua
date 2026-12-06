shader_type canvas_item;
// 只压亮窗，不动窗下的陀螺、幼魂和手灯。使用原画坐标，随卷轴移动。
void fragment() {
    vec2 d = abs(UV / TEXTURE_PIXEL_SIZE - vec2(627.0, 251.0));
    float pane = 1.0 - smoothstep(0.80, 1.08, max(d.x / 50.0, d.y / 43.0));
    float spill = 1.0 - smoothstep(34.0, 94.0, length(d));
    COLOR.rgb = mix(COLOR.rgb, vec3(30.0, 46.0, 67.0) / 255.0, 0.42 * pane + 0.16 * spill);
}
