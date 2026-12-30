shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// UV = (沿賽道前進的公尺, 離內欄的公尺)。貼圖通道見 tools/make_turf.py
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform float width = 26.0;
uniform float dirt_track = 0.0;
uniform float wet : hint_range(0, 1) = 0.0;
uniform float wear : hint_range(0, 1) = 0.0;
uniform vec2 apron = vec2(0.0);      // 看台前鋪面的前進距離範圍
uniform float lap = 2200.0;
uniform vec3 sky_color : source_color = vec3(0.7, 0.8, 0.9);
uniform float night = 0.0;           // 1 = 夜賽：只有燈照得到的範圍是亮的
uniform float snow = 0.0;            // 積雪 0 到 1
uniform float stand = 26.0;          // 看台與場外的起算線（泥地賽外側有草地跑道時大於 width）
uniform float dirt_in = 0.0;         // 1 = 草地賽：內側是泥地跑道
uniform float town = 0.0;            // 場外的街區地面
uniform float fields = 0.0;          // 場外的水田與菜園
uniform float town_from = 58.0;
uniform float gust = 0.0; uniform vec2 wind_v = vec2(0.0); uniform vec2 gust_at = vec2(0.0);      // 強風時草浪往下風處移動
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }
void fragment() {
	float s = UV.x; float l = UV.y; float dist = length(VERTEX);
	vec3 n1 = texture(tex, wp.xz * 0.62).rgb; vec3 n2 = texture(tex, wp.zx * 0.0173).rgb; vec3 n3 = texture(tex, wp.xz * 0.113).rgb;
	float near = 1.0 - smoothstep(10.0, 45.0, dist);
	float blade = mix(1.0, 0.62 + 0.80 * n1.r, 0.35 + 0.65 * near);
	float on = band(l, -0.35, width + 0.35, 0.12);
	// 一般草地
	vec3 rough = mix(vec3(0.072, 0.118, 0.030), vec3(0.128, 0.158, 0.046), n2.g * 0.75 + n3.g * 0.25) * blade;
	float outer = smoothstep(stand + town_from - 3.0, stand + town_from + 3.0, l);
	if (fields > 0.0) {
		vec2 g = wp.xz / vec2(96.0, 52.0); vec2 cell = floor(g); vec2 f = abs(fract(g) - 0.5); float id = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453); float row = 0.5 + 0.5 * sin((id > 0.5 ? wp.x : wp.z) * 2.4);
		vec3 crop = id < 0.52 ? vec3(0.105, 0.190, 0.040) : id < 0.70 ? vec3(0.150, 0.205, 0.055) : id < 0.84 ? vec3(0.185, 0.140, 0.085) : vec3(0.080, 0.130, 0.040);
		crop *= mix(1.0, 0.80 + 0.35 * row, 1.0 - smoothstep(60.0, 260.0, dist)); crop = mix(crop, vec3(0.20, 0.19, 0.13), max(smoothstep(0.475, 0.485, f.x), smoothstep(0.455, 0.470, f.y)));
		rough = mix(rough, crop * (0.85 + 0.3 * n2.g), outer * fields);
	}
	if (town > 0.0) rough = mix(rough, mix(vec3(0.215, 0.208, 0.195), vec3(0.125, 0.150, 0.070), smoothstep(0.50, 0.62, n2.b * 0.5 + n3.g * 0.5)) * (0.82 + 0.36 * n3.b), outer * town);
	// 賽道草皮：10 m 一條的割草紋
	float st = smoothstep(-0.04, 0.04, sin(s * 0.314159));
	vec3 turf = mix(vec3(0.088, 0.150, 0.034), vec3(0.112, 0.182, 0.042), st) * (0.88 + 0.24 * n2.g) * blade;
	vec3 soil = mix(vec3(0.105, 0.068, 0.036), vec3(0.165, 0.112, 0.062), n1.b);
	// 內側損耗與零星蹄印：損耗越大，內側露土越多
	float w = wear * exp(-max(l, 0.0) / 4.5); float mark = n3.b * 0.55 + n2.g * 0.20 + n1.b * 0.25;
	float bare = smoothstep(0.86 - 0.62 * w, 1.02 - 0.52 * w, mark);
	turf = mix(turf, vec3(0.150, 0.150, 0.045) * blade, 0.55 * w); turf = mix(turf, soil, bare * 0.85);
	vec3 sand = mix(vec3(0.255, 0.185, 0.115), vec3(0.345, 0.255, 0.165), n1.b * 0.6 + n3.g * 0.4);
	vec3 track = mix(turf, sand, dirt_track);
	vec3 c = mix(rough, track, on);
	c = mix(c, turf * 0.96, band(l, width + 4.0, stand - 2.0, 0.15) * step(width + 6.0, stand));      // 泥地跑道外側的草地跑道
	if (gust > 0.0) {
		vec2 wd = normalize(wind_v + 0.0001); vec2 g = wp.xz - gust_at; vec2 q = vec2(dot(g, wd) * 0.030, dot(g, vec2(-wd.y, wd.x)) * 0.0095); float gw = smoothstep(0.38, 0.72, texture(tex, q).g * 0.65 + texture(tex, q * 2.7 + 0.3).g * 0.35);
		c *= mix(1.0, mix(0.80, 1.50, gw), gust * (1.0 - bare * on) * (1.0 - dirt_track * on) * mix(1.0, 0.62, on));
	}
	// 內場的練習沙道
	float inner = band(l, mix(-23.0, -31.0, dirt_in), mix(-9.0, -6.2, dirt_in), 0.25); c = mix(c, sand * 0.95, inner);
	// 看台前鋪面
	float ap = band(l, stand + 7.0, stand + 150.0, 0.1) * band(s > lap * 0.5 ? s - lap : s, apron.x, apron.y, 0.1);
	vec3 pave = vec3(0.30, 0.29, 0.27) * (0.88 + 0.16 * n3.g) * (1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.04, abs(fract(wp.x / 3.0) - 0.5))) * near);
	c = mix(c, pave, ap);
	// 終點線
	float fin = 1.0 - smoothstep(0.18, 0.24, abs(s > lap * 0.5 ? s - lap : s)); c = mix(c, vec3(0.80), fin * band(l, 0.0, width, 0.05) * (0.75 + 0.25 * n1.r));
	// 積雪：場外幾乎全白，賽道被踏過而露出草與沙，內側損耗處最明顯
	float drift = mix(n2.g * 0.55 + n3.g * 0.30, n2.g * 0.20 + n3.g * 0.55 + 0.02, on) + n1.b * 0.15 + on * 0.10 * (n1.r - 0.5);
	float keep = mix(1.0, 0.60 - 0.55 * w, on) * mix(1.0, 0.45, ap) * mix(1.0, 0.75, inner);
	float sn = smoothstep(1.05 - 1.10 * snow * keep, 1.30 - 1.10 * snow * keep, drift + 0.25 * keep) * step(0.01, snow);
	c = mix(c, vec3(0.49, 0.505, 0.535) * (0.80 + 0.22 * n2.g + 0.16 * n1.r * near), sn * mix(0.94, 0.80, on));
	c = mix(c, vec3(0.49, 0.505, 0.535), 0.22 * snow * on * (1.0 - bare) * (0.5 + 0.5 * n1.r));
	// 濕地：顏色變深，低處積水反射天空
	float porous = (1.0 - 0.35 * ap) * (1.0 - 0.8 * snow);
	c *= mix(1.0, 0.72, wet * porous);
	float pool = smoothstep(1.02 - 0.36 * wet, 1.12 - 0.30 * wet, n3.g * 0.62 + n2.g * 0.38 + 0.10 * bare + 0.12 * ap + 0.05 * on) * step(0.02, wet) * (1.0 - snow);
	float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	float shine = (0.16 * wet + 0.74 * pool) * (0.16 + 0.84 * fr) * (0.80 + 0.20 * n1.r);
	// 照明：賽道與看台前最亮，每盞燈下略亮，往外漸暗；遠山只剩輪廓
	float lamp = 0.86 + 0.14 * cos(s * 0.0785);
	float flood = band(l, -16.0, stand + 26.0, 14.0) * lamp + 0.55 * ap;
	c *= mix(1.0, clamp(flood, 0.0, 1.0) * 0.94 + mix(0.095, 0.020, smoothstep(width + 150.0, width + 400.0, l)), night);
	shine *= mix(1.0, 0.35 + 1.4 * pool * clamp(flood, 0.0, 1.0), night);
	ALBEDO = c * (1.0 - 0.38 * pool);
	EMISSION = sky_color * shine * 0.62;
}
