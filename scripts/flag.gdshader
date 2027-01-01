shader_type spatial;
render_mode cull_disabled;
// ธงชาติไทยโบกตามลม
void vertex() {
	float k = UV.x;
	VERTEX.z += sin(k * 7.0 - TIME * 4.0) * 0.45 * k;
	VERTEX.y += sin(k * 5.0 - TIME * 3.0) * 0.12 * k - k * k * 0.35;
	NORMAL = normalize(vec3(-cos(k * 7.0 - TIME * 4.0) * 0.55 * k, 0.0, 1.0));
}
void fragment() {
	float y = abs(UV.y - 0.5) * 6.0;
	ALBEDO = y < 1.0 ? vec3(0.03, 0.03, 0.11) : (y < 2.0 ? vec3(0.9) : vec3(0.42, 0.012, 0.03));
	ROUGHNESS = 0.9;
}
