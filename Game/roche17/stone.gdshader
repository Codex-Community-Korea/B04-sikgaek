shader_type spatial;

uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lichen : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float moisture = 0.0;
uniform float moss = 0.0;
varying vec3 world_pos;
varying float local_height;
varying vec3 face_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	local_height = VERTEX.y;
	face_normal = NORMAL;
}

void fragment() {
	vec3 rock = texture(scan,UV).rgb;
	vec3 detail = texture(relief,UV).rgb - textureLod(relief,UV,5.0).rgb;
	NORMAL = normalize(NORMAL + vec3(detail.xy,0.0)*0.44);
	vec2 p = world_pos.xz + world_pos.y*vec2(0.41,0.67);
	vec3 grain = texture(lichen,p*1.9).rgb;
	vec3 patches = texture(lichen,p*0.49).rgb;
	float value = dot(rock,vec3(0.29,0.59,0.12));
	// Blend the vertical faces with world-scale mineral grain.
	float wall = 1.0-smoothstep(0.32,0.84,face_normal.y);
	vec2 cliff = vec2(world_pos.x+world_pos.z,world_pos.y);
	vec3 seams = texture(lichen,cliff*0.86).rgb;
	float layer = dot(seams,vec3(0.31,0.58,0.11));
	vec3 base = mix(rock,vec3(value),0.33)*tint;
	base = mix(base,tint*(0.08+0.74*layer),wall*0.82);
	base *= 0.88+0.54*grain.g;
	float growth = smoothstep(0.035,0.29,patches.g*0.74+grain.g*0.46+detail.g*0.25);
	vec3 sage = vec3(0.84,0.91,0.58)*(value*0.44+grain.g*0.35+0.045);
	vec3 stone = mix(base,sage,moss*(0.22+0.78*growth));
	float film = moisture*smoothstep(0.01,0.32,0.15+patches.r-0.36*grain.g+detail.r*0.16);
	stone *= mix(vec3(1.0),vec3(0.61,0.66,0.69),film);
	ALBEDO = stone*mix(0.56,1.0,smoothstep(-0.31,-0.035,local_height));
	ROUGHNESS = mix(0.81,0.21+0.16*grain.g,film);
	SPECULAR = mix(0.27,0.67,film);
}
