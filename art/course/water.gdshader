shader_type spatial;
render_mode unshaded, cull_disabled;
// 海面與水池。sky 系列參數與天空相同，由 CourseVisual 一併設定
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color; uniform vec3 horizon : source_color; uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); uniform float sun_glow = 1.0;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.85); uniform float dusk = 0.0;
uniform vec3 deep : source_color = vec3(0.10, 0.30, 0.38);
uniform float wave = 1.0; uniform float clock = 0.0; uniform float night = 0.0; uniform float snow = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = wp - CAMERA_POSITION_WORLD; float dist = length(v); v /= dist;
	vec2 a = texture(tex, wp.xz * 0.021 + vec2(clock * 0.010, clock * 0.006)).rg - 0.5; vec2 b = texture(tex, wp.zx * 0.0067 - vec2(clock * 0.004, 0.0)).gb - 0.5; vec2 c = texture(tex, wp.xz * 0.11 - vec2(clock * 0.03, clock * 0.02)).rb - 0.5;
	vec2 w = (a * 0.55 + b * 0.5 + c * 0.35 * (1.0 - smoothstep(60.0, 300.0, dist))) * wave * mix(0.42, 0.16, smoothstep(100.0, 900.0, dist));
	vec3 n = normalize(vec3(w.x, 1.0, w.y)); vec3 r = reflect(v, n); r.y = abs(r.y);
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	vec3 col = mix(deep * mix(0.75, 0.14, night) * (0.35 + 0.65 * horizon.b), mix(horizon, top, pow(r.y, 0.6)), clamp(fr, 0.0, 1.0) * 0.85);
	col += sun_tint * (1.0 + 0.6 * dusk) * sun_glow * pow(max(dot(r, normalize(vec3(sun_dir.x, 0.5, sun_dir.z))), 0.0), 90.0) * 0.6;
	// 夜間岸上燈火的倒影：沿視線方向拉長的光柱
	float az = atan(v.z, v.x) * 95.0 + w.x * 2.2; float h = texture(tex, vec2(floor(az) * 0.137, 0.31)).b; float s = 1.0 - smoothstep(0.05, 0.5, abs(fract(az) - 0.5));
	col += night * s * smoothstep(0.52, 0.80, h) * mix(vec3(1.0, 0.72, 0.38), vec3(0.45, 0.75, 1.0), step(0.5, fract(h * 37.0))) * (0.25 + 0.9 * abs(c.x + a.x)) * 0.55;
	ALBEDO = mix(col, horizon, smoothstep(700.0, 2300.0, dist) * 0.9);
}
