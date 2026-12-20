shader_type spatial;
render_mode cull_disabled;

// World-space gusts keep neighbouring sprays and their cast shadows in phase.
void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(pos.x * 0.81 + pos.z * 0.46 + TIME * 1.56);
	float flutter = sin(TIME * 3.1 + pos.y * 4.6 + pos.z);
	VERTEX.x += (wind * 0.034 + flutter * 0.009) * smoothstep(-0.55, 0.44, VERTEX.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.87;
	SPECULAR = 0.19;
	BACKLIGHT = COLOR.rgb * vec3(0.54, 0.65, 0.26);
}
