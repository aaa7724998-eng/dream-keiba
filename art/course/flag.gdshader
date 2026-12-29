shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled, shadows_disabled;
// 旗桿上的旗。UV.x = 離旗桿的比例，UV.y = 由上往下；無風時垂下，強風時拉平
uniform vec2 wind_v = vec2(0.05, 0.03); uniform float clock = 0.0;
uniform vec3 a = vec3(0.1, 0.4, 0.3); uniform vec3 b = vec3(0.8);
varying float r; varying float fold;
void vertex() {
	r = INSTANCE_CUSTOM.r; float f = length(wind_v); vec2 d = wind_v / max(f, 0.001); float ph = clock * (2.0 + 6.0 * f) + r * 40.0;
	float turn = (0.30 - 0.18 * min(f, 1.0)) * sin(ph * 0.35); d = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * d; vec2 side = vec2(-d.y, d.x);
	float gust = 0.10 * sin(ph * 0.6 + 1.0); float dr = mix(1.42, 0.06, smoothstep(0.05, 0.75, f + gust * f)); float u = UV.x; float L = 2.5;
	float wv = sin(u * 8.5 - ph * 1.6 + UV.y * 0.8) * u; fold = cos(u * 8.5 - ph * 1.6 + UV.y * 0.8) * u;
	vec2 h = d * (u * L * cos(dr)) + side * wv * (0.05 + 0.16 * min(f, 1.0));
	VERTEX = vec3(h.x, 7.55 - u * L * sin(dr) - UV.y * 1.5 * mix(1.0, 0.75, u * smoothstep(0.9, 1.4, dr)) + 0.04 * wv, h.y);
	NORMAL = normalize(vec3(side.x, 0.35, side.y) + vec3(d.x, 0.0, d.y) * fold * 0.8);
}
void fragment() {
	float odd = step(0.5, fract(r * 13.0)); vec3 p = mix(a, b, odd); vec3 q = mix(b, a, odd);
	vec3 c = mix(p, q, step(0.36, UV.y) * step(UV.y, 0.64)); ALBEDO = c * (0.86 + 0.20 * fold);
}
