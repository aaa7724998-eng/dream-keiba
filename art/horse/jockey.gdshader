shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 分區：0 身 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡 7 手套 8 鞭。UV = (繞身角度 -1..1, 高度 0..1)
uniform vec3 silk : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 silk2 : source_color = vec3(0.95);
uniform vec3 cap : source_color = vec3(0.95);
uniform vec3 skin : source_color = vec3(0.78, 0.55, 0.42);
uniform int pattern = 0;          // 0 素 1 橫條 2 直條 3 圓點 4 一字 5 斜紋 6 菱格
uniform bool sleeve_stripe = false;
uniform bool whip = true;          // 落馬時鞭子脫手
uniform float dirt : hint_range(0, 1) = 0.0;
varying flat int part;
void vertex() { part = int(COLOR.r * 25.5 + 0.5); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float splat(vec2 p) {
	// 濺點：每格一滴，大小不一
	vec2 i = floor(p); vec2 o = vec2(hash(i), hash(i + 7.3)) * 0.5 + 0.25; float r = 0.12 + 0.30 * hash(i + 3.1);
	return 1.0 - smoothstep(r * 0.75, r, length(fract(p) - o));
}
void fragment() {
	vec3 c; float r = 0.6; float s = 0.3; vec2 u = UV;
	if (part == 0) {
		float m = 0.0;
		if (pattern == 1) m = step(0.5, fract(u.y * 3.5));
		else if (pattern == 2) m = step(0.5, fract(u.x * 5.0 + 0.25));
		else if (pattern == 3) { vec2 g = vec2(u.x * 6.0, u.y * 6.0); g.x += 0.5 * mod(floor(g.y), 2.0); m = step(length(fract(g) - 0.5), 0.27); }
		else if (pattern == 4) m = step(abs(u.y - 0.55), 0.13);
		else if (pattern == 5) m = step(0.5, fract(u.x * 2.0 + u.y * 2.0));
		else if (pattern == 6) { vec2 g = abs(fract(vec2(u.x * 4.0, u.y * 2.5)) - 0.5); m = step(g.x + g.y, 0.4); }
		c = mix(silk, silk2, m); r = 0.42; s = 0.45;
		if (u.y > 1.0) { c = skin; r = 0.6; s = 0.3; }
		if (u.y < 0.02) { c = vec3(0.82, 0.82, 0.80); r = 0.7; s = 0.3; }
	} else if (part == 1) { c = mix(silk, silk2, sleeve_stripe ? step(0.5, fract(u.y * 4.0)) : 0.0); r = 0.42; s = 0.45; }
	else if (part == 2) {
		c = vec3(0.82, 0.82, 0.80); r = 0.7;
		if (u.y < -1.20) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	}
	else if (part == 3) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	else if (part == 4) c = skin;
	else if (part == 5) { c = cap; r = 0.35; s = 0.5; }
	else if (part == 6) { c = vec3(0.02, 0.03, 0.04); r = 0.1; s = 0.8; }
	else if (part == 7) { c = vec3(0.75); r = 0.8; }
	else { if (!whip) discard; c = vec3(0.03); }
	if (dirt > 0.0) {
		vec2 q = UV * vec2(1.4, 1.0); float k = step(hash(floor(q * 13.0) + float(part)), dirt * 0.28) * splat(q * 13.0);
		k = max(k, step(hash(floor(q * 29.0) + 2.0), dirt * 0.28) * splat(q * 29.0)); c = mix(c, vec3(0.16, 0.10, 0.055), k * 0.8);
	}
	ALBEDO = c * mix(0.45, 1.0, COLOR.a); ROUGHNESS = r; SPECULAR = s;
	EMISSION = c * 0.18 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
