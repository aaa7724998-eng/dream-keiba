// 騎師分區：0 勝負服 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶
// 13 瀏海 14 側後髮 15 髮束 16 立領 17 金屬邊 18 緞帶 19 領巾 20 胸針 21 袖口 22 長鬢髮 23 外套下擺 24 肩章 25 腰帶
// 每款髮型是獨立的網格，由 HorseVisual.set_hair() 開關
uniform bool goggles = false;      // 護目鏡：戴上或推到帽上
uniform bool side_hair = true;     // 長鬢髮
uniform float female = 0.0;        // 0 男 1 女：袖子與身形粗細、五官
uniform float jaw = 0.0;           // 下顎 0 尖窄 1 寬而長
bool hidden(int p) { return (p == 6 || p == 11) && !goggles || (p == 10 || p == 12) && goggles || p == 22 && !side_hair; }
// 飄動：HorseVisual._flow() 以彈簧算出「實際垂向減去原本垂向」，座標同蒙皮後的頂點。flow1 靠近髮根；flow2 髮尾，慢、中、快三種，每束依編號混合；hem 四片下擺各一
uniform vec3 flow1 = vec3(0.0); uniform vec3 flow2[3]; uniform vec3 hem[4]; uniform vec3 scarf = vec3(0.0); uniform mat3 head_rot = mat3(1.0);      // 頭骨的朝向
uniform vec4 flutter = vec4(0.0);  // xyz 抖動的方向與幅度、w 時鐘（弧度，2π 一循環，所以頻率都用整數）
uniform vec3 head_c = vec3(0.0, 1.5, 0.0); uniform vec3 back_a = vec3(0.0); uniform vec3 back_b = vec3(0.0, 1.0, 0.0); uniform vec3 hip_a = vec3(0.1, 0.85, 0.0); uniform vec3 hip_b = vec3(-0.1, 0.85, 0.0); uniform vec3 back_n = vec3(0.0, 0.0, -1.0);
// s 為離固定點的公尺數。位移沿髮束積分，所以長度大致不變
vec3 flow(vec3 v, int p, vec2 uv, vec3 n, float s) {
	float w = flutter.w; float gust = length(flutter.xyz); vec3 o = v;
	if (p == 23) {
		int i = uv.x < 0.0 ? (uv.x < -0.52 ? 0 : 1) : (uv.x < 0.52 ? 2 : 3); float ph = float(i) * 1.9; float f = sin(w * float(8 + i % 3) + ph - s * 26.0 + uv.x * 2.0) + 0.5 * sin(w * 15.0 - ph * 2.3 - s * 20.0);
		v += hem[i] * (i == 1 || i == 2 ? 1.0 : 0.5) * s * (0.4 + 0.6 * uv.y) + flutter.xyz * f * s * 0.40 + n * gust * (0.30 + 0.60 * f) * s * uv.y;
		vec3 ab = hip_b - hip_a; float q = dot(ab, ab); vec3 c0 = hip_a + ab * clamp(dot(o - hip_a, ab) / q, 0.0, 1.0); vec3 c = hip_a + ab * clamp(dot(v - hip_a, ab) / q, 0.0, 1.0); vec3 e = v - c; float l = length(e); float crouch = smoothstep(0.25, 0.75, back_n.y); float r = max(length(o - c0), 0.116 + (i == 1 || i == 2 ? 0.044 : 0.0) * smoothstep(0.0, 0.09, s) * crouch); return (l < r ? c + e * (r / max(l, 0.001)) : v) + n * 0.26 * s * uv.y * (1.0 - crouch);      // 站直時尾端微微外張。披在臀部外面，不比原本更貼近；俯身時臀部較突出，撐開一點
	}
	if (p == 19) return v + scarf * s + flutter.xyz * (sin(w * 8.0 - s * 24.0) + 0.5 * sin(w * 13.0 - s * 34.0)) * s * 0.6;
	int style = int(floor((uv.x + 5.0) / 102.0)); int id = int(floor((mod(uv.x + 5.0, 102.0) - 4.15) / 1.7)); float ph = float(id) * 2.4; float h = fract(float(id) * 0.618 + float(style) * 0.37);      // 每束的編號與亂數
	bool tail = p == 15 || p == 18; bool braid = tail && style == 2 && id < 9; if (braid || p == 18) { h = 0.4; ph = 0.0; }      // 辮子編在一起，整條動
	vec3 tip = h < 0.5 ? mix(flow2[0], flow2[1], h * 2.0) : mix(flow2[1], flow2[2], h * 2.0 - 1.0); float k = s * s * 1.4;
	float g = (p == 13 ? 0.40 : (p == 14 ? 0.62 : (p == 22 ? 0.78 : 1.0))) * (tail ? 1.0 : mix(0.75, 1.25, fract(h * 7.3)));
	vec3 rip = flutter.xyz * (sin(w * float(7 + id % 3) + ph - s * 9.0) + 0.35 * sin(w * 13.0 + ph * 1.7 - s * 14.0)) * s * (tail ? 0.75 : 1.0); v += (flow1 * (s - k) + tip * k + rip) * g;
	float open = min(gust * 3.5 + length(flow2[2] - flow2[0]) * 0.9, 1.0);      // 風大或正在甩動時散開
	if (tail && !braid && p == 15) {      // 每束只往自己那一側離開束心，所以不會互相穿過
		float th = style == 0 ? float(id - 35) * 1.0472 + 0.3 : (style == 1 ? float(id % 4) * 1.5708 + 0.4 : float(id - 9) * 3.1416); vec3 dir = normalize(tip - head_rot[1]); vec3 x = normalize(head_rot[0] - dir * dot(dir, head_rot[0])); vec3 z = cross(x, dir);
		v += (x * cos(th) + z * sin(th) * 0.75) * s * s * (0.12 + open * (0.75 + 0.35 * sin(w * float(3 + id % 3) + ph)));
	} else if (!tail) {      // 短髮：相鄰的束一高一低翹起，左右錯開不到半束寬
		vec3 r = o - head_c; r = normalize(r - head_rot[1] * dot(r, head_rot[1])); float amp = p == 13 ? 0.35 : 1.0;
		v += (r * (h * 0.55 + 0.12 * sin(w * float(4 + id % 4) + ph)) + cross(head_rot[1], r) * 0.16 * sin(ph + w * float(2 + id % 3))) * s * open * amp;
	}
	float r0 = length(o - head_c); vec3 q = v - head_c; float r1 = length(q); if (r1 < r0) v = head_c + q * (r0 / max(r1, 0.001));      // 不會比原本更靠近頭
	if (tail) {      // 長髮不穿過背部
		vec3 ab = back_b - back_a; vec3 c = back_a + ab * clamp(dot(v - back_a, ab) / dot(ab, ab), 0.0, 1.0); vec3 e = v - c; float up = dot(e, back_n); float side2 = max(dot(e, e) - up * up, 0.0); float need = sqrt(max(0.0190 - side2, 0.0)) - up; v += back_n * (need + sqrt(need * need + 0.0009)) * 0.5 * 0.80 * smoothstep(-0.14, -0.04, up) * smoothstep(0.02, 0.12, s); v.y = max(v.y, 0.03);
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
