shader_type spatial;

uniform sampler2D texture_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 limestone : source_color;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz + at.y * vec2(0.43, 0.67);
	float vein = texture(texture_stone, p*0.52).g;
	float grit = texture(texture_stone, p*2.45).r;
	float edge = min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y));
	ALBEDO = limestone * (0.64 + vein*0.46 + grit*0.37) * mix(0.75,1.0,smoothstep(0.,0.013,edge));
	ROUGHNESS = 0.87;
	SPECULAR = 0.21;
}
