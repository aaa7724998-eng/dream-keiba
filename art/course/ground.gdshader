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
	// 內場的練習沙道
	float inner = band(l, -23.0, -9.0, 0.25); c = mix(c, sand * 0.95, inner);
	// 看台前鋪面
	float ap = band(l, width + 7.0, width + 150.0, 0.1) * band(s > lap * 0.5 ? s - lap : s, apron.x, apron.y, 0.1);
	vec3 pave = vec3(0.30, 0.29, 0.27) * (0.88 + 0.16 * n3.g) * (1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.04, abs(fract(wp.x / 3.0) - 0.5))) * near);
	c = mix(c, pave, ap);
	// 終點線
	float fin = 1.0 - smoothstep(0.18, 0.24, abs(s > lap * 0.5 ? s - lap : s)); c = mix(c, vec3(0.80), fin * band(l, 0.0, width, 0.05) * (0.75 + 0.25 * n1.r));
	// 濕地：顏色變深，低處積水反射天空
	float porous = 1.0 - 0.35 * ap;
	c *= mix(1.0, 0.72, wet * porous);
	float pool = smoothstep(1.02 - 0.36 * wet, 1.12 - 0.30 * wet, n3.g * 0.62 + n2.g * 0.38 + 0.10 * bare + 0.12 * ap + 0.05 * on) * step(0.02, wet);
	float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	float shine = (0.16 * wet + 0.74 * pool) * (0.16 + 0.84 * fr) * (0.80 + 0.20 * n1.r);
	ALBEDO = c * (1.0 - 0.38 * pool);
	EMISSION = sky_color * shine * 0.62;
}
