shader_type spatial;
render_mode specular_disabled, cull_disabled, shadows_disabled;
#include "crowd.gdshaderinc"
// 看台與遠處觀眾：每人一張面向鏡頭的小卡（2 個三角面）。圖卡由近處的模型烘出，拉近換成模型時長相不變
uniform sampler2D sheet_a : filter_linear_mipmap, repeat_disable; uniform sampler2D sheet_b : filter_linear_mipmap, repeat_disable;
const vec2 SHEET = vec2(2016.0, 1680.0);      // 上 10 列為站姿 48 x 96，下 10 列為坐姿 48 x 72，每像素 2.5 cm
varying flat vec4 pose; varying flat vec3 cloth; varying flat vec3 skin; varying flat vec3 hair; varying flat vec3 low; varying flat vec3 acc; varying flat vec4 id; varying flat vec2 spot; varying flat float tall; varying vec2 q;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec4 c = INSTANCE_CUSTOM; Pose p = crowd_pose(o, c); vec2 d = normalize(CAMERA_POSITION_WORLD.xz - o.xz); vec3 right = vec3(d.y, 0.0, -d.x); int look = look_of(c);
	vec2 f = normalize(focus.xz - o.xz + vec2(0.001)); float a = acos(clamp(dot(f, d), -1.0, 1.0)); float turn = dot(f, vec2(right.x, right.z)); float calm = step(p.up, 0.01) * step(p.arm + p.phone + p.shock, 0.01) * step(react, 0.4); if (calm > 0.5 && fract(c.g * 41.0) < 0.22) { a = abs(a - 1.0); if (fract(c.g * 97.0) < 0.5) turn = -turn; }      // 平靜時有些人轉頭和旁邊的人說話
	float view = floor(a / 1.0472 + 0.5);
	float ps = p.arm > 0.5 ? 1.0 : (p.phone > 0.5 ? 2.0 : (p.shock > 0.5 ? 3.0 : 0.0)); float n = float(look) * 16.0 + ps * 4.0 + view; bool sit = flag_of(c) > 0.5 && p.up < 0.35; tall = sit ? 1.8 : 2.4; float row = floor(n / 42.0 + 0.001); spot = vec2((n - row * 42.0) * 48.0, sit ? 960.0 + row * 72.0 : row * 96.0); float gone = SEAT[look / 2];
	q = vec2((UV.x - 0.5) * 1.2, (1.0 - UV.y) * 2.4); bool brolly = has_brolly(c); if (brolly) q.x *= 1.0;
	pose = vec4(ps, ps == 1.0 ? p.sway : 0.0, turn < 0.0 ? -1.0 : 1.0, sit ? -p.hop : flag_of(c) * (1.0 - smoothstep(0.35, 1.0, p.up)) * gone - p.hop);
	cloth = COLOR.rgb; skin = skin_of(c.g); hair = hair_of(look, c.r); low = bottom_of(look, cloth, c.g); acc = accent_of(c.r); id = vec4(c.r, brolly ? 1.0 : 0.0, WEAR[look / 2].z - (sit ? gone : 0.0), c.a);
	VERTEX = right * q.x + vec3(0.0, q.y, 0.0); NORMAL = normalize(vec3(d.x, 0.9, d.y));
}
void fragment() {
	vec2 p = q; p.y += pose.w; vec3 c; vec2 u = p - vec2(0.0, id.z + 0.14); vec2 e = u / vec2(0.58, 0.26);
	if (id.y > 0.5 && u.y > 0.0 && dot(e, e) < 1.0) c = brolly_of(id.x) * (0.80 + 0.8 * u.y + 0.12 * step(0.5, fract((p.x + 0.58) * 2.6)));
	else {
		if (p.y > tall - 0.02 || p.y < 0.0) discard;
		p.x = p.x * pose.z + 0.06 * pose.y * smoothstep(0.75, 1.15, p.y / id.z) * pose.z; vec2 s = vec2(p.x + 0.6, tall - p.y) * 40.0;
		vec2 uv = (spot + clamp(s, vec2(0.6), vec2(48.0, tall * 40.0) - 0.6)) / SHEET; vec2 dx = dFdx(q) * vec2(30.0, -30.0) / SHEET; vec2 dy = dFdy(q) * vec2(30.0, -30.0) / SHEET;
		vec4 a = textureGrad(sheet_a, uv, dx, dy); if (a.a < 0.42) discard; vec4 b = textureGrad(sheet_b, uv, dx, dy);
		c = (cloth * a.r + skin * a.g + hair * a.b + low * b.r + acc * b.g + vec3(0.85) * b.a + vec3(0.03) * max(a.a - a.r - a.g - a.b - b.r - b.g - b.a, 0.0)) * b.b / (a.a * a.a) * 1.22;
		if (night > 0.0 && pose.x == 2.0 && length((p - vec2(0.0, id.z * 0.86)) / vec2(0.04, 0.08)) < 1.0) EMISSION = vec3(0.55, 0.70, 0.95) * night;     // 手機螢幕
	}
	ALBEDO = c * mix(1.0, 0.70, id.w) * (0.82 + 0.18 * smoothstep(0.0, 0.5, q.y)); ROUGHNESS = 1.0; AO = 0.60; AO_LIGHT_AFFECT = 0.0;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * 0.50; }
