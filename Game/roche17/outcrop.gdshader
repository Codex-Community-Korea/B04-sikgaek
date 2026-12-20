shader_type spatial;

uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
varying mat3 to_view;
varying vec3 local_pos;
varying float height;

void vertex() {
	to_view = MODELVIEW_NORMAL_MATRIX;
	local_pos = VERTEX;
	height = (MODEL_MATRIX * vec4(VERTEX,0.0)).y;
}

void fragment() {
	// The scan stores object-space normals and matching UVs on all six faces.
	vec3 n = normalize(to_view * (texture(relief,UV).rgb*2.0-1.0));
	NORMAL = normalize(mix(NORMAL,n,0.67));
	vec3 rock = texture(granite,UV).rgb;
	float luma = dot(rock,vec3(0.30,0.57,0.13));
	vec2 p = local_pos.xz + vec2(0.46,0.81)*local_pos.y;
	float mineral = texture(grain,p*1.6).g;
	vec3 stone = mix(rock,vec3(luma),0.42)*vec3(0.90,0.86,0.80);
	stone *= 0.92+0.44*mineral;
	stone /= 1.0+0.54*stone;
	ALBEDO = (stone+vec3(0.075,0.071,0.065))*mix(0.58,1.0,smoothstep(-0.17,0.32,height));
	ROUGHNESS = 0.83;
	SPECULAR = 0.24;
}
