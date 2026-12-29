shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// 頂點色 = 顏色（線性），UV = 公尺座標，UV2.x = 樣式：0 素面 1 座椅 2 玻璃 3 紅白相間 4 螢幕 5 照明燈具
uniform vec3 seat_a : source_color = vec3(0.10, 0.42, 0.36);
uniform vec3 seat_b : source_color = vec3(0.80, 0.84, 0.80);
uniform vec3 sky_color : source_color = vec3(0.7, 0.8, 0.9);
uniform float wet = 0.0;
uniform float lights = 0.0;          // 陰雨天室內亮燈
uniform float night = 0.0; uniform float snow = 0.0;
varying flat int kind; varying float up;
void vertex() { kind = int(UV2.x + 0.5); up = NORMAL.y; }
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
void fragment() {
	vec3 c = COLOR.rgb; vec3 e = vec3(0.0); vec2 q = UV; vec2 fw = fwidth(q);
	if (kind == 1) {
		vec2 g = q / vec2(0.55, 0.92); vec2 f = fract(g); float d = 1.0 - smoothstep(0.25, 0.9, max(fw.x / 0.55, fw.y / 0.92));
		float aisle = step(fract(q.x / 11.0), 0.12); float sector = step(0.5, fract(floor(q.x / 11.0) * 0.5 + 0.1));
		vec3 seat = mix(seat_a, seat_b, step(0.90, hash(floor(g))) * 0.35) * mix(0.90, 1.08, sector);
		float is_seat = step(0.10, f.x) * step(f.x, 0.90) * step(0.30, f.y) * step(f.y, 0.85) * (1.0 - aisle);
		float shade = 0.72 + 0.28 * smoothstep(0.0, 0.3, f.y);
		vec3 avg = mix(seat * 0.60 + COLOR.rgb * 0.28, COLOR.rgb, aisle);
		c = mix(avg, mix(COLOR.rgb * shade, seat, is_seat), d);
	} else if (kind == 2) {
		vec2 g = q / vec2(1.8, 3.2); vec2 f = fract(g); float d = 1.0 - smoothstep(0.3, 1.0, max(fw.x / 1.8, fw.y / 3.2));
		float frame = max(step(f.x, 0.05), step(f.y, 0.06)) * d + 0.10 * (1.0 - d);
		float fr = pow(1.0 - abs(dot(normalize(VIEW), NORMAL)), 3.0); float on = step(0.25, hash(floor(g))) * lights;
		c = mix(vec3(0.035, 0.055, 0.065), vec3(0.55), frame);
		e = (sky_color * (0.16 + 0.55 * fr) + vec3(1.0, 0.78, 0.48) * mix(0.26, 0.60, night) * on) * (1.0 - frame) * COLOR.rgb;
	} else if (kind == 3) { c = mix(vec3(0.80), vec3(0.62, 0.02, 0.025), step(0.5, fract(q.y * 1.25))); }
	else if (kind == 4) { e = COLOR.rgb * mix(0.8, 2.6, night); }
	else if (kind == 5) { vec2 f = abs(fract(q) - 0.5); float bulb = 1.0 - smoothstep(0.30, 0.42, length(f)); c = mix(vec3(0.10), vec3(0.75), bulb); e = vec3(1.0, 0.96, 0.86) * 1.5 * mix(0.35, 1.0, bulb) * night; }
	if (kind == 0) c = mix(c, vec3(0.49, 0.505, 0.535) * 1.1, snow * smoothstep(0.75, 0.92, up) * 0.9);
	ALBEDO = c * (1.0 - 0.22 * wet); EMISSION = e;
}
