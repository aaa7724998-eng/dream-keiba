// 騎師分區：0 勝負服 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶
// 13 瀏海 14 側後髮 15 髮束 16 立領 17 金屬邊 18 緞帶 19 領巾 20 胸針 21 袖口 22 長鬢髮 23 外套下擺 24 肩章 25 腰帶
// 每款髮型是獨立的網格，由 HorseVisual.set_hair() 開關
uniform bool goggles = false;      // 護目鏡：戴上或推到帽上
uniform bool side_hair = true;     // 長鬢髮
uniform float female = 0.0;        // 0 男 1 女：袖子與身形粗細、五官
uniform float jaw = 0.0;           // 下顎 0 尖窄 1 寬而長
bool hidden(int p) { return (p == 6 || p == 11) && !goggles || (p == 10 || p == 12) && goggles || p == 22 && !side_hair; }
// 飄動：HorseVisual._flow() 以彈簧算出「實際垂向減去原本垂向」，座標同蒙皮後的頂點。1 靠近髮根、2 髮尾，落後較多
uniform vec3 flow1 = vec3(0.0); uniform vec3 flow2 = vec3(0.0); uniform vec3 hem = vec3(0.0); uniform vec3 scarf = vec3(0.0);
uniform vec4 flutter = vec4(0.0);  // xyz 抖動的方向與幅度、w 時鐘（弧度，2π 一循環，所以頻率都用整數）
uniform vec3 head_c = vec3(0.0, 1.5, 0.0); uniform vec3 back_a = vec3(0.0); uniform vec3 back_b = vec3(0.0, 1.0, 0.0); uniform vec3 hip_a = vec3(0.1, 0.85, 0.0); uniform vec3 hip_b = vec3(-0.1, 0.85, 0.0); uniform vec3 back_n = vec3(0.0, 0.0, -1.0);
// s 為離固定點的公尺數。位移沿髮束積分，所以長度大致不變
vec3 flow(vec3 v, int p, vec2 uv, vec3 n, float s) {
	float k = s * s * 1.4; float w = flutter.w; vec3 o = v;
	if (p == 23) {
		float f = sin(w * 9.0 + uv.x * 7.0 - s * 30.0) + 0.6 * sin(w * 14.0 - uv.x * 11.0 - s * 22.0); vec3 d = hem * s * (0.4 + 0.6 * uv.y) + flutter.xyz * f * s * 0.45; v += d + n * length(flutter.xyz) * (0.18 + 0.42 * f) * s * uv.y;
		vec3 ab = hip_b - hip_a; vec3 c = hip_a + ab * clamp(dot(v - hip_a, ab) / dot(ab, ab), 0.0, 1.0); vec3 e = v - c; float l = length(e); return l < 0.116 ? c + e * (0.116 / max(l, 0.001)) : v;      // 披在臀部外面
	}
	float id = floor((mod(uv.x + 5.0, 102.0) - 4.15) / 1.7);
	float dif = p == 15 || p == 18 ? 0.25 : 2.4;      // 長髮成一束一起擺，短髮各擺各的
	vec3 rip = flutter.xyz * (sin(w * 8.0 + id * dif - s * 24.0) + 0.5 * sin(w * 13.0 + id * dif * 1.7 - s * 34.0)) * s;
	if (p == 19) return v + scarf * s + rip * 0.6;
	float g = p == 13 ? 0.40 : (p == 14 ? 0.60 : (p == 22 ? 0.75 : 1.0));
	v += (flow1 * (s - k) + flow2 * k + rip) * g;
	float r0 = length(o - head_c); vec3 q = v - head_c; float r1 = length(q); if (r1 < r0) v = head_c + q * (r0 / max(r1, 0.001));      // 不會比原本更靠近頭
	if (p == 15 || p == 18) {      // 長髮不穿過背部
		vec3 ab = back_b - back_a; vec3 c = back_a + ab * clamp(dot(v - back_a, ab) / dot(ab, ab), 0.0, 1.0); vec3 e = v - c; float up = dot(e, back_n); float side2 = max(dot(e, e) - up * up, 0.0); float need = sqrt(max(0.0190 - side2, 0.0)) - up; if (up > -0.10) v += back_n * max(need, 0.0) * 0.72; v.y = max(v.y, 0.03);
	}
	return v;
}
// n、t、b 為蒙皮後的法線、切線、副切線。臉的 UV 就是頭部座標，所以切線指向臉的左右、副切線指向上下，變形不受頭部轉動影響
vec3 place(vec3 v, int p, vec2 uv, vec3 n, vec3 t, vec3 b, float under_side, float len) {
	if (hidden(p)) return vec3(0.0, 1.0, 0.0);      // 收成一點，不畫
	if (len > 0.0) v = flow(v, p, uv, n, len * 0.4);
	if (p == 9) {
		vec2 q = uv * 0.1; float wide = smoothstep(0.006, -0.036, q.y) * smoothstep(-0.084, -0.050, q.y); float down = max(smoothstep(-0.030, -0.084, q.y), under_side);
		v += t * sign(q.x) * smoothstep(0.004, 0.034, abs(q.x)) * wide * jaw * 0.0050; v += (under_side > 0.5 ? n : -b) * down * jaw * 0.0070;
	}
	if (p == 1 || p == 24) v -= n * 0.0050 * female; if (p == 0 || p == 4 || p == 21) v -= n * 0.0028 * female;
	return v;
}
