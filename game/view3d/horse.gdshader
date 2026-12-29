shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// 佔位馬匹與騎師共用。COLOR: r 部位編號, g 腳(1-4), b 原始高度(公尺, 上限 2), a 臉部白斑
uniform sampler2D nums : source_color, filter_linear_mipmap;
uniform vec3 pal[20];
uniform vec3 silk2 = vec3(1.0);
uniform int silkp = 0;
uniform int num = 1;
uniform int sock = 0;
uniform int face = 0;
uniform float dirt = 0.0;
uniform vec3 soil = vec3(0.10, 0.07, 0.04);
varying vec3 q;
varying flat int part;

void vertex() {
	part = int(COLOR.r * 255.0 + 0.5);
	q = vec3(COLOR.g * 255.0, COLOR.b * 2.0, COLOR.a);
}

void fragment() {
	vec3 c = pal[part];
	if (part <= 2) {
		c = mix(pal[4], c, smoothstep(0.40, 0.66, q.y) * step(0.5, q.x) + step(q.x, 0.5));
		int leg = int(q.x + 0.5) - 1;
		if (leg >= 0 && q.y < 0.36 && ((sock >> leg) & 1) == 1) c = vec3(0.75);
		if (face > 0 && q.z > 0.6) c = vec3(0.8);
	} else if (part == 16) {
		vec2 u = UV;
		if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) discard;
		vec2 k = clamp((u - vec2(0.15, 0.12)) / vec2(0.7, 0.8), 0.0, 1.0);
		int n = num - 1;
		c = texture(nums, (vec2(float(n % 6), float(n / 6)) + k) / vec2(6.0, 3.0)).rgb * 0.9;
	} else if (part == 10) {
		float m = 0.0;
		if (silkp == 1) m = step(0.5, fract(UV.y * 4.0));
		else if (silkp == 2) m = step(0.5, fract(UV.x * 6.0));
		else if (silkp == 3) m = step(length(fract(vec2(UV.x * 8.0, UV.y * 5.0)) - 0.5), 0.3);
		else if (silkp == 4) m = step(abs(UV.y - 0.5), 0.13);
		c = mix(c, silk2, m);
	}
	float d = dirt * (part >= 10 && part != 16 ? 0.55 : smoothstep(1.7, 0.3, q.y) * 0.8 + 0.15);
	c = mix(c, soil, clamp(d, 0.0, 0.85));
	ALBEDO = c;
}
