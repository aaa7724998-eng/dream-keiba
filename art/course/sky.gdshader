shader_type sky;
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color; uniform vec3 horizon : source_color; uniform vec3 cloud_lit : source_color; uniform vec3 cloud_dark : source_color;
uniform float cover = 0.35;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_glow = 1.0;
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(h, 0.55));
	float g = max(dot(d, sun_dir), 0.0); c += vec3(1.0, 0.92, 0.75) * sun_glow * (pow(g, 900.0) * 1.5 + pow(g, 24.0) * 0.16);
	vec2 p = d.xz / (h + 0.16);
	float n = texture(tex, p * 0.055).g * 0.62 + texture(tex, p * 0.19 + 0.37).g * 0.38;
	float n2 = texture(tex, (p + sun_dir.xz * 0.35) * 0.055).g * 0.62 + texture(tex, (p + sun_dir.xz * 0.35) * 0.19 + 0.37).g * 0.38;
	float k = smoothstep(0.92 - cover * 0.95, 1.10 - cover * 0.75, n) * smoothstep(0.0, 0.14, d.y);
	vec3 cl = mix(cloud_lit, cloud_dark, clamp(0.35 + (n2 - n) * 1.6 + (n - 0.6) * 0.7, 0.0, 1.0));
	COLOR = mix(c, cl, k);
}
