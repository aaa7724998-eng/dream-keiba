shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
// 蹄子離地時帶起的土塊、草葉、塵團與水滴。整匹馬一次繪製，位置全由步伐相位算出，重播與慢動作結果一致。
// VERTEX = 三個亂數，UV = 角落，UV2 = (第幾隻腳 0 右後 1 左後 2 右前 3 左前, 亂數)
uniform float stride_count = 0.0;   // 累計步數，小數部分即 stride_phase
uniform float speed = 16.0; uniform float stride = 7.0;
uniform float right_lead = 0.0;
uniform float amount = 0.0; uniform float wet = 0.0;
uniform vec3 soil = vec3(0.105, 0.068, 0.036); uniform vec3 water : source_color = vec3(0.60, 0.62, 0.62);
uniform float grass = 1.0;           // 1 草地 0 沙地
uniform float snow = 0.0;            // 雪地：揚起雪粉
varying flat int kind; varying flat vec3 rnd; varying float age; varying flat vec2 rot;
void vertex() {
	int k = int(UV2.x + 0.5); vec3 r = VERTEX;
	int m = right_lead > 0.5 ? (k ^ 1) : k;                       // 右領先腳左右對調
	float land = m == 0 ? 0.0 : (m == 1 ? 0.15 : (m == 2 ? 0.35 : 0.52));
	float x = stride_count - land - 0.15 - r.z * 0.05; float a = fract(x); float n = floor(x);
	vec3 q = fract(r + fract(vec3(n * 0.618, n * 0.414, n * 0.732)));   // 每一步都不同
	float sec = a * stride / max(speed, 1.0); float dry = 1.0 - wet; float pick = fract(UV2.y * 61.7 + r.x * 3.0);
	// 0 土塊 1 草葉 2 塵團 3 水滴。沙地乾燥時塵多，草地草屑多，濕地水花多，雪地全是粉團
	float dust = max(mix(0.30, 0.04, grass) * dry * dry, 0.55 * snow); float drop = 0.42 * wet * (1.0 - snow); float leaf = 0.34 * grass * (1.0 - snow);
	kind = pick < dust ? 2 : (pick < dust + drop ? 3 : (pick < dust + drop + leaf ? 1 : 0)); float puff = kind == 2 ? 1.0 : 0.0; float big = step(0.82, q.x);
	float up = kind == 2 ? mix(0.5, 1.5, q.x) : (kind == 1 ? mix(1.4, 3.4, q.x) : mix(1.3, 3.9, q.y) * (1.0 - 0.22 * big)); float side = (q.y - 0.5) * (kind == 2 ? 1.4 : 2.6);
	float drag = kind == 1 ? 1.8 : (kind == 2 ? 3.0 : 0.3); float t = (1.0 - exp(-drag * sec)) / drag; float g = kind == 1 ? 4.0 : (kind == 2 ? 0.9 : 9.0);
	float z0 = k < 2 ? -1.05 : 0.10; float back = mix(0.5, 4.2, q.z) * (1.0 - 0.6 * puff);
	vec3 p = vec3((k & 1) == 1 ? 0.13 : -0.13, 0.03 + 0.05 * puff, z0) + vec3(side * t, up * t - 0.5 * g * sec * sec, back * t - speed * sec);
	float life = kind == 2 ? 0.62 : 0.80; float alive = step(UV2.y, amount) * step(0.0, p.y) * step(sec, life); age = sec / life;
	float size = kind == 0 ? mix(0.007, 0.020, q.z) * (1.0 + 1.1 * big) * (1.0 + 0.25 * wet) : (kind == 1 ? mix(0.022, 0.045, q.z) : (kind == 2 ? mix(0.045, 0.10, q.z) * sqrt(min(age * 5.0, 1.0)) * (1.0 + 1.3 * age) * smoothstep(1.0, 0.55, age) * (1.0 + 0.3 * snow) : mix(0.008, 0.020, q.z)));
	vec3 c = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz; vec2 u = UV * 2.0 - 1.0; rnd = q;
	if (kind == 3) {      // 水滴沿飛行方向拉長
		vec2 v = (MODELVIEW_MATRIX * vec4(side, up - g * sec, back - 0.35 * speed, 0.0)).xy; v = normalize(v + vec2(0.0001)); u = vec2(v.y, -v.x) * u.x * 0.62 + v * u.y * mix(1.4, 2.6, q.x);
	} else { float s = q.x * 6.28 + (kind == 2 ? 0.6 : 13.0) * sec * (q.y > 0.5 ? 1.0 : -1.0); u = mat2(vec2(cos(s), sin(s)), vec2(-sin(s), cos(s))) * u; rot = vec2(sin(s), cos(s)); }
	c.xy += u * size; VERTEX = c; NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = alive > 0.5 ? PROJECTION_MATRIX * vec4(c, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float th = atan(u.y, u.x); float d = length(u); vec3 base = mix(soil, vec3(0.62, 0.66, 0.72), snow * 0.9); vec3 c;
	if (kind == 0) {      // 土塊：不規則多角，兩階明暗
		float e = 0.74 + 0.15 * sin(th * 3.0 + rnd.x * 20.0) + 0.09 * sin(th * 5.0 + rnd.y * 20.0); if (d > e) discard; c = base * (dot(u, normalize(vec2(rnd.z - 0.5, 0.7))) > -0.05 ? 1.25 : 0.70);
	} else if (kind == 1) {      // 草葉：細長、微彎、兩頭尖
		float b = u.x - 0.30 * (u.y * u.y - 0.4) * (rnd.x > 0.5 ? 1.0 : -1.0); if (abs(b) > 0.17 * (1.0 - u.y * u.y)) discard; c = mix(vec3(0.090, 0.170, 0.030), vec3(0.200, 0.260, 0.060), rnd.y) * (b > 0.0 ? 1.15 : 0.75);
	} else if (kind == 2) {      // 塵團：幾個圓瓣疊成的雲朵，長大後縮小消失
		float h = -1.0; vec2 n = vec2(0.0); for (int i = 0; i < 5; i++) { float a = float(i) * 1.257 + rnd.x * 6.0; vec2 o = i == 0 ? vec2(0.0) : vec2(cos(a), sin(a)) * (0.34 + 0.16 * fract(rnd.y * 7.0 + float(i) * 0.37)); float r = i == 0 ? 0.55 : 0.30 + 0.16 * fract(rnd.z * 5.0 + float(i) * 0.61); float z = r * r - dot(u - o, u - o); if (z > h) { h = z; n = (u - o) / r; } }
		if (h < 0.0) discard; vec3 lit = mix(base * 1.38 + 0.02, vec3(0.80, 0.84, 0.90), snow * 0.8); vec2 sky = rot; c = lit * (dot(n, sky) > -0.25 ? 1.0 : 0.84);
	} else { float w = 0.75 * sqrt(max(1.0 - u.y * u.y, 0.0)) * (0.65 - 0.35 * u.y); if (abs(u.x) > w) discard; c = mix(base * 1.6, water, 0.55) * (u.x < -0.15 * w ? 1.35 : 0.85); }
	ALBEDO = c; ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + VIEW * 0.4);
}
