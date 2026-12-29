shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;
// UV.x：0 衣服、1 皮膚、2 手臂、3 旗面、4 旗桿；UV.y：手臂末端或旗面離桿的比例
uniform float energy = 0.1;
uniform float clock = 0.0;
varying flat float part;
void vertex() {
	part = UV.x;
	float ph = INSTANCE_CUSTOM.x * 6.283;
	float on = smoothstep(INSTANCE_CUSTOM.y - 0.08, INSTANCE_CUSTOM.y + 0.08, energy);
	float beat = clock * (5.0 + INSTANCE_CUSTOM.z * 2.5) + ph;
	if (UV.x < 2.5) {
		VERTEX.y += on * 0.16 * max(0.0, sin(beat));
		VERTEX.x += 0.03 * sin(clock * 0.9 + ph);
		if (UV.x > 1.5) {
			VERTEX.y += UV.y * mix(-0.45, 0.42 + 0.12 * sin(beat * 1.3), on);
			VERTEX.x += UV.y * on * 0.12 * sin(beat);
		}
	} else {
		float w = clock * (2.0 + 5.0 * energy) + ph;
		VERTEX.x += VERTEX.y * 0.16 * sin(w) * (0.25 + energy);
		VERTEX.z += UV.y * 0.22 * sin(w * 1.7 - UV.y * 4.0);
	}
}
void fragment() {
	vec3 skin = vec3(0.60, 0.38, 0.26);
	ALBEDO = part > 3.5 ? vec3(0.7) : (part > 0.5 && part < 2.5 ? skin : COLOR.rgb);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.7 + vec3(0.0, 0.0, 0.7));
}
