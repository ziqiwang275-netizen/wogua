shader_type canvas_item;
// F 批门框的透明轮廓在首尾共用。夜景直接取 C 批相同坐标的瓦、木与青砖。
uniform sampler2D night_plate : source_color,filter_nearest,repeat_disable;
uniform bool gate = false;
uniform bool dawn = false;

vec3 ink(float r, float g, float b) {
	return vec3(r,g,b) / 255.0;
}

void fragment() {
	vec4 day = texture(TEXTURE, UV);
	vec4 light = day;
	if (!dawn && gate) {
		vec2 pt = (UV * vec2(424.0,352.0) + vec2(0.0,112.0)) / vec2(960.0,540.0);
		light = vec4(texture(night_plate,pt).rgb,day.a);
	} else if (!dawn) {
		// 旧夜板含一整座大门。左侧借用净底的远山、村舍轮廓，右侧保留夜板原生窗灯。
		vec2 p = UV * vec2(960.0,540.0);
		vec3 original = texture(night_plate,UV).rgb;
		float y = dot(day.rgb,vec3(0.2126,0.7152,0.0722))*255.0;
		vec3 blue = ink(13.,17.,23.);
		if (y >= 29.0) {blue = ink(23.,30.,39.);}
		if (y >= 54.0) {blue = ink(29.,37.,46.);}
		if (y >= 65.0) {blue = ink(30.,46.,67.);}
		if (y >= 85.0) {blue = ink(34.,53.,76.);}
		if (y >= 103.0) {blue = ink(40.,58.,84.);}
		if (y >= 124.0) {blue = ink(45.,64.,92.);}
		if (p.y < 280.0 && y > 104.0) {
			float sky_y = min(p.y,174.0);
			vec3 sky = texture(night_plate,vec2((434.0+mod(floor(p.x),112.0))/960.0,sky_y/540.0)).rgb;
			blue = mix(sky,blue,smoothstep(156.,206.,p.y));
		}
		float use_old = max(smoothstep(425.,525.,p.x),smoothstep(458.,467.,p.y));
		if (p.y < 111.0) { use_old = max(use_old,1.0-smoothstep(65.,110.,p.y)); }
		light = vec4(mix(blue,original,use_old),1.0);
	}
	COLOR = light;
}
