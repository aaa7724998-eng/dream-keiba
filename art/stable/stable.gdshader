shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// 馬房：頂點色 = 顏色（線性），UV = 公尺座標，UV2.x = 樣式：0 素面 1 直木板 2 橫木板 3 稻草地 4 紅磚 5 發光 6 窗外天空 7 乾草捆 8 窗外草地
uniform float night = 0.0; uniform float dusk = 0.0; uniform vec3 day_color : source_color = vec3(1.0); uniform float clock = 0.0;
varying flat int kind;
void vertex() { kind = int(UV2.x + 0.5); }
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fade(vec2 p, float w) { return 1.0 - smoothstep(0.3, 1.0, max(fwidth(p.x), fwidth(p.y)) / w); }
vec3 plank(vec3 c, vec2 q) {      // q.x 橫跨木板、q.y 沿木紋
	float w = 0.19; float i = floor(q.x / w); float f = fract(q.x / w); float d = fade(q, w);
	float g = noise(vec2(q.x * 55.0 + i * 7.0, q.y * 2.2)) * 0.6 + noise(vec2(q.x * 130.0, q.y * 5.0 + i)) * 0.4;
	c *= mix(0.88, 1.12, hash(vec2(i, 3.0))) * mix(1.0, 0.80 + 0.36 * g, d); return c * mix(1.0, 0.42, (1.0 - smoothstep(0.02, 0.06, min(f, 1.0 - f))) * d);
}
float straw(vec2 p) {      // 三個方向的細長草莖
	float s = 0.0;
	for (int i = 0; i < 3; i++) { float a = 0.5 + float(i) * 1.13; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p; vec2 g = q * vec2(5.0, 60.0); g.x += hash(vec2(floor(g.y), float(i))) * 9.0; s = max(s, step(0.55, hash(floor(g) + float(i) * 17.0)) * (1.0 - abs(fract(g.y) - 0.5) * 1.5) * (0.5 + 0.5 * hash(floor(g) + 4.0))); }
	return s;
}
void fragment() {
	vec3 c = COLOR.rgb; vec3 e = vec3(0.0);
	if (kind == 1) c = plank(c, UV); else if (kind == 2) c = plank(c, UV.yx);
	else if (kind == 3) { float d = fade(UV, 0.05); float s = mix(0.45, straw(UV), d); float n = noise(UV * 1.7); c *= mix(0.55, 1.35, s) * mix(0.82, 1.10, n); }
	else if (kind == 4) { vec2 g = UV / vec2(0.24, 0.12); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = fract(g); float d = fade(UV, 0.12); float j = step(f.x, 0.05) + step(f.y, 0.09); c = mix(c * mix(0.82, 1.15, hash(floor(g))), vec3(0.20, 0.17, 0.14), min(j, 1.0) * 0.8 * d); }
	else if (kind == 5) { e = c * mix(0.35, 1.7, night); }
	else if (kind == 6) { e = mix(c * 1.1, vec3(1.0, 0.50, 0.24) * mix(1.0, 0.7, UV.y), dusk) * mix(1.0, 0.07, night); vec2 q = UV * vec2(1.4, 2.6) + vec2(clock * 0.01, 0.0); e = mix(e, e * 1.35 + 0.05 * (1.0 - night), smoothstep(0.55, 0.72, noise(q * 1.6) * 0.7 + noise(q * 4.0) * 0.3)); c = vec3(0.0); }
	else if (kind == 7) { float s = straw(UV.yx * 1.2 + 3.0); c *= mix(0.62, 1.30, mix(0.5, s, fade(UV, 0.05))); }
	else if (kind == 8) { e = c * day_color * mix(1.0, 0.06, night); c = vec3(0.0); }
	ALBEDO = c; EMISSION = e;
}
