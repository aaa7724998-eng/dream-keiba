// 馬與騎師共用的泥漬。q 單位為公尺，貼圖見 tools/make_mud.py
uniform float dirt : hint_range(0, 1) = 0.0;
uniform sampler2D mud_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 soil = vec3(0.105, 0.068, 0.036);      // 線性色，由 RaceHorse 依場地與濕度設定
uniform float soil_wet = 0.0;
uniform vec2 mess = vec2(0.0);                      // 每匹不同的位移，泥漬才不會都長一樣
// amount 0 到 1。回傳 rgb 泥色、a 遮蓋
vec4 mud(vec2 q, float amount) {
	vec2 p = vec2(q.x, -q.y) + mess; vec4 t = texture(mud_tex, p); float cloud = texture(mud_tex, p * 0.37 + 0.31).a;
	float a = clamp(amount * (0.55 + 0.90 * cloud), 0.0, 1.0); float w = 0.03 + fwidth(t.r) * 0.35;
	float big = smoothstep(1.0 - a, 1.0 - a + w, t.r) * step(0.02, t.r); float fine = smoothstep(1.0 - a, 1.0 - a + w, t.b) * step(0.02, t.b);
	vec3 c = soil * mix(0.82, 1.0, smoothstep(0.12, 0.30, t.g)); float up = textureLod(mud_tex, p + vec2(0.0030, -0.0042), 1.5).g; float lit = smoothstep(0.10, 0.22, t.g - up) * smoothstep(0.25, 0.45, t.g);
	c = mix(c, soil * 1.30 + 0.010, lit * 0.8); c += soil_wet * 0.13 * lit * smoothstep(0.50, 0.62, t.g) * smoothstep(0.85, 0.72, t.g);      // 邊緣略深、受光面略亮，濕泥再加一點反光
	return vec4(mix(soil * 0.85, c, big), max(big, fine * 0.90));
}
// 薄薄一層泥沙，邊緣像乾刷
float mud_film(vec2 q, float amount) { vec2 p = vec2(q.x, -q.y) * vec2(1.0, 0.8) + mess; float n = texture(mud_tex, p * 0.9).a * 0.65 + texture(mud_tex, p * 3.7).a * 0.35; return smoothstep(1.0 - amount, 1.18 - amount, n + 0.12); }
// 底色很深時把泥提亮，黑馬與黑靴上才看得見
vec3 on_dark(vec3 m, vec3 under) { return m * mix(2.3, 1.0, smoothstep(0.015, 0.11, dot(under, vec3(0.3, 0.6, 0.1)))) ; }
