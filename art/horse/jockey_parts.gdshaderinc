// 騎師分區：0 勝負服 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶
// 13 瀏海 14 側後髮 15 髮束 16 立領 17 金屬邊 18 緞帶 19 領巾 20 胸針 21 袖口 22 長鬢髮 23 外套下擺 24 肩章 25 腰帶
// 每款髮型是獨立的網格，由 HorseVisual.set_hair() 開關
uniform bool goggles = false;      // 護目鏡：戴上或推到帽上
uniform bool side_hair = true;     // 長鬢髮
uniform float sway = 0.0;          // 髮束隨步伐擺動 -1 到 1
uniform float female = 0.0;        // 0 男 1 女：袖子與身形粗細、五官
uniform float jaw = 0.0;           // 下顎 0 尖窄 1 寬而長
bool hidden(int p) { return (p == 6 || p == 11) && !goggles || (p == 10 || p == 12) && goggles || p == 22 && !side_hair; }
// n、t、b 為蒙皮後的法線、切線、副切線。臉的 UV 就是頭部座標，所以切線指向臉的左右、副切線指向上下，變形不受頭部轉動影響
vec3 place(vec3 v, int p, vec2 uv, vec3 n, vec3 t, vec3 b, float under_side) {
	if (hidden(p)) return vec3(0.0, 1.0, 0.0);      // 收成一點，不畫
	if (p == 15) { v.y = max(v.y + sway * 0.07 * uv.y * uv.y, 0.03); }
	if (p == 18) v.y = max(v.y, 0.03);
	if (p == 9) {
		vec2 q = uv * 0.1; float wide = smoothstep(0.006, -0.036, q.y) * smoothstep(-0.084, -0.050, q.y); float down = max(smoothstep(-0.030, -0.084, q.y), under_side);
		v += t * sign(q.x) * smoothstep(0.004, 0.034, abs(q.x)) * wide * jaw * 0.0050; v += (under_side > 0.5 ? n : -b) * down * jaw * 0.0070;
	}
	if (p == 1 || p == 24) v -= n * 0.0050 * female; if (p == 0 || p == 4 || p == 21) v -= n * 0.0028 * female;
	return v;
}
