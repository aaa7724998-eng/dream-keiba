// 騎師分區：0 勝負服 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶
// 13 瀏海（兩款，UV.x 分辨）14 頭髮 15 馬尾 16 立領 17 金屬邊 18 緞帶 19 領巾 20 胸針 21 袖口 22 長鬢髮 23 外套下擺 24 肩章 25 腰帶
uniform bool goggles = false;      // 護目鏡：戴上或推到帽上
uniform bool long_hair = false;    // 馬尾與緞帶
uniform bool side_hair = true;     // 長鬢髮
uniform bool side_part = false;    // 旁分瀏海
uniform float sway = 0.0;          // 馬尾隨步伐擺動 -1 到 1
bool hidden(int p) { return (p == 6 || p == 11) && !goggles || (p == 10 || p == 12) && goggles || (p == 15 || p == 18) && !long_hair || p == 22 && !side_hair; }
vec3 place(vec3 v, int p, vec2 uv) {
	if (hidden(p) || p == 13 && (uv.x > 90.0) != side_part) return vec3(0.0, 1.0, 0.0);      // 收成一點，不畫
	if (p == 15) { v.y = max(v.y + sway * 0.07 * uv.y * uv.y, 0.03); }
	if (p == 18) v.y = max(v.y, 0.03);
	return v;
}
