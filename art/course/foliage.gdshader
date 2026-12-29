shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 樹與樹籬。頂點色 rgb = 顏色與明暗，a = 隨風擺動量；INSTANCE_CUSTOM.r = 每棵的亂數
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float wind = 0.3;
uniform float clock = 0.0;
varying vec3 op; varying float rnd;
void vertex() {
	rnd = INSTANCE_CUSTOM.r; op = VERTEX;
	VERTEX.xz += COLOR.a * wind * 0.16 * vec2(sin(clock * 1.7 + rnd * 40.0 + VERTEX.y * 0.5), cos(clock * 1.3 + rnd * 23.0));
}
void fragment() {
	vec3 a = texture(tex, (op.xy + op.zz * vec2(0.7, 0.3)) * 0.22).rgb;
	float leaf = step(0.02, COLOR.a);
	vec3 c = COLOR.rgb * mix(1.0, 0.55 + 0.9 * a.b, leaf); c *= mix(vec3(1.0), mix(vec3(0.86, 0.95, 0.8), vec3(1.22, 1.08, 0.9), rnd), leaf);
	ALBEDO = c * (1.0 - 0.30 * wet); ROUGHNESS = 1.0;
}
