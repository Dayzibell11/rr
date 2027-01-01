shader_type sky;
// ท้องฟ้าเขตร้อน + เมฆ
uniform sampler2D clouds : source_color, repeat_enable, filter_linear_mipmap;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.70, 0.80, 0.90), vec3(0.20, 0.42, 0.78), pow(h, 0.55));
	if (EYEDIR.y > 0.015) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.12) * 0.16 + TIME * 0.0006;
		vec4 k = texture(clouds, uv);
		c = mix(c, k.rgb * 1.02, k.a * smoothstep(0.015, 0.2, EYEDIR.y) * 0.9);
	}
	if (EYEDIR.y < 0.0) c = mix(vec3(0.70, 0.80, 0.90), vec3(0.50, 0.50, 0.44), smoothstep(0.0, -0.12, EYEDIR.y));
	if (LIGHT0_ENABLED) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += vec3(1.0, 0.93, 0.8) * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.12);
	}
	COLOR = c;
}
