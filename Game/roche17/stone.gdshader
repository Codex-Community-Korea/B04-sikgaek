shader_type spatial;

uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lichen : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float moisture = 0.0;
uniform float moss = 0.0;
uniform bool scanned_moss_on = false;
uniform sampler2D scanned_moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scanned_moss_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scanned_moss_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec3 stone = base;
	float mineral_roughness = 0.81;
	// Original rock stays exposed on top. On existing moss stones only, the
	// material below the worn tread is a scanned PBR surface, not a green noise mask.
	if (scanned_moss_on) {
		vec2 photograph_uv = (world_pos.xz + world_pos.y*vec2(0.34,0.27))*0.60;
		float low_rim = 1.0-smoothstep(-0.17,0.025,local_height);
		float scanned_weight = clamp(moss*(0.35+0.91*max(wall,0.73*low_rim)),0.0,0.82);
		stone = mix(base,texture(scanned_moss_albedo,photograph_uv).rgb,scanned_weight);
		mineral_roughness = mix(mineral_roughness,texture(scanned_moss_roughness,photograph_uv).r,scanned_weight);
		vec3 tangent_x = (VIEW_MATRIX*vec4(1.0,0.0,0.0,0.0)).xyz;
		vec3 tangent_z = (VIEW_MATRIX*vec4(0.0,0.0,1.0,0.0)).xyz;
		vec3 axis = abs(dot(tangent_x,NORMAL))>0.96 ? tangent_z : tangent_x;
		vec3 tangent = normalize(axis-NORMAL*dot(axis,NORMAL));
		vec3 tangent_y = normalize(cross(NORMAL,tangent));
		if (dot(tangent_y,tangent_z)<0.0) { tangent_y=-tangent_y; }
		vec3 scanned_n = texture(scanned_moss_normal,photograph_uv).rgb*2.0-1.0;
		vec3 raised = normalize(tangent*scanned_n.x+tangent_y*scanned_n.y+NORMAL*max(0.12,scanned_n.z));
		NORMAL = normalize(mix(NORMAL,raised,scanned_weight*0.58));
	}
	float film = moisture*smoothstep(0.01,0.32,0.15+patches.r-0.36*grain.g+detail.r*0.16);
	stone *= mix(vec3(1.0),vec3(0.61,0.66,0.69),film);
	ALBEDO = stone*mix(0.56,1.0,smoothstep(-0.31,-0.035,local_height));
	ROUGHNESS = mix(mineral_roughness,0.21+0.16*grain.g,film);
	SPECULAR = mix(0.27,0.67,film);
}
