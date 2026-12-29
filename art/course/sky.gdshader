shader_type sky;
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color; uniform vec3 horizon : source_color; uniform vec3 cloud_lit : source_color; uniform vec3 cloud_dark : source_color;
uniform float cover = 0.35;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_glow = 1.0;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.92, 0.75); uniform float dusk = 0.0;      // dusk：背光側地平線偏藍紫
uniform float night = 0.0; uniform float city = 0.0;      // city：地平線的城市燈光
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 low = horizon; float az = 1.0;
	if (dusk > 0.0) { az = dot(normalize(d.xz + 0.0001), normalize(sun_dir.xz)) * 0.5 + 0.5; low = mix(horizon, mix(horizon, vec3(0.36, 0.27, 0.42), 0.80), dusk * (1.0 - smoothstep(0.15, 0.95, az))); }
	vec3 c = mix(low, top, pow(h, 0.55 - 0.13 * dusk));
	float g = max(dot(d, sun_dir), 0.0); c += sun_tint * sun_glow * (pow(g, 900.0) * 1.5 + pow(g, 24.0) * mix(0.16, 0.22, dusk));
	if (night > 0.0) {
		vec2 g = vec2(atan(d.z, d.x) * 60.0, d.y * 75.0); vec2 i = floor(g); float r = hash(i); vec2 o = vec2(hash(i + 3.7), hash(i + 9.1)) * 0.6 + 0.2;
		c += night * step(0.90, r) * (1.0 - smoothstep(0.03, 0.10, length((fract(g) - o) * vec2(sqrt(max(1.0 - d.y * d.y, 0.02)), 1.0)))) * (0.25 + 6.0 * (r - 0.90)) * smoothstep(0.03, 0.25, d.y) * vec3(0.9, 0.95, 1.0);
		vec3 md = normalize(vec3(-0.45, 0.42, -0.60 * sign(sun_dir.z))); float m = dot(d, md);
		c += night * (vec3(1.0, 0.96, 0.86) * smoothstep(0.99972, 0.99980, m) * (0.80 + 0.2 * texture(tex, d.xy * 9.0).g) + vec3(0.30, 0.34, 0.42) * pow(max(m, 0.0), 260.0) * 0.5);
	}
	c += night * city * vec3(0.34, 0.19, 0.20) * exp(-h * 7.0);
	vec2 p = d.xz / (h + 0.16);
	float n = texture(tex, p * 0.055).g * 0.62 + texture(tex, p * 0.19 + 0.37).g * 0.38;
	float n2 = texture(tex, (p + sun_dir.xz * 0.35) * 0.055).g * 0.62 + texture(tex, (p + sun_dir.xz * 0.35) * 0.19 + 0.37).g * 0.38;
	float k = smoothstep(0.92 - cover * 0.95, 1.10 - cover * 0.75, n) * smoothstep(0.0, 0.14, d.y);
	vec3 cl = mix(cloud_lit, cloud_dark, clamp(0.35 + (n2 - n) * 1.6 + (n - 0.6) * 0.7, 0.0, 1.0));
	if (dusk > 0.0) cl = mix(cl, cl * vec3(0.62, 0.55, 0.78), dusk * (1.0 - smoothstep(0.1, 0.9, az)));      // 背光側的雲較暗
	COLOR = mix(c, cl, k * (1.0 - 0.40 * dusk));
}
