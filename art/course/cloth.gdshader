shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled, shadows_disabled;
// 應援布條（hang = 1）與手搖旗（hang = 0）。COLOR = 底色，INSTANCE_CUSTOM.rgb = 副色，a = 馬號
uniform sampler2D number_tex : source_color, filter_linear_mipmap; uniform float clock = 0.0; uniform float hang = 1.0; uniform float wave = 0.3; uniform float blow = 0.0; uniform float wet = 0.0; uniform float shade = 1.0;
varying vec4 c2; varying vec3 c1;
void vertex() {
	c1 = COLOR.rgb; c2 = INSTANCE_CUSTOM; float r = c2.a * 1.7 + MODEL_MATRIX[3].x * 0.7;
	if (hang > 0.5) VERTEX.z += sin(UV.x * 9.0 + clock * 1.6 + r) * 0.05 * UV.y * wave * (1.0 + 2.0 * blow) + abs(sin(clock * 5.0 + UV.x * 14.0 + r)) * 0.10 * UV.y * blow;
	else { float a = sin(clock * 4.2 + r) * wave; VERTEX.z += sin(UV.x * 5.0 - clock * 7.0 + r) * (0.07 + 0.08 * blow) * UV.x; mat2 m = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); VERTEX.xy = m * VERTEX.xy; }
}
void fragment() {
	vec2 u = UV; vec3 c;
	if (hang < 0.5 && u.x < 0.0) c = vec3(0.6);
	else {
		if (!FRONT_FACING) u.x = 1.0 - u.x;
		float ar = hang > 0.5 ? 5.0 : 1.4; vec2 e = min(u, 1.0 - u) * vec2(ar, 1.0); c = min(e.x, e.y) < 0.09 ? c2.rgb : c1;
		vec2 q = hang > 0.5 ? (u - vec2(0.03, 0.16)) / vec2(0.17, 0.68) : (u - vec2(0.18, 0.16)) / vec2(0.64, 0.68);
		if (hang > 0.5 && u.x < 0.22 && min(e.x, e.y) >= 0.09) c = vec3(0.88);
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) { float n = floor(c2.a + 0.5) - 1.0; float k = textureLod(number_tex, (vec2(mod(n, 6.0), floor(n / 6.0 + 0.01)) + vec2(0.04, 0.12) + q * vec2(0.92, 0.78)) / vec2(6.0, 3.0), 0.0).r; c = hang > 0.5 ? c * k : mix(c2.rgb, c, k); }
	}
	ALBEDO = c * shade * (1.0 - 0.2 * wet);
}
