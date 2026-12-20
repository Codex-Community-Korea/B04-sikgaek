shader_type spatial;

uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lichen : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float moisture = 0.0;
uniform float moss = 0.0;
uniform float detail : hint_range(0.0,1.0) = 0.55;
varying mat3 to_view;
varying vec3 world_pos;

void vertex() {
	to_view = MODELVIEW_NORMAL_MATRIX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(to_view * (texture(relief,UV,0.35).rgb*2.0-1.0));
	NORMAL = normalize(mix(NORMAL,n,detail));
	vec3 rock = texture(scan, UV,0.25).rgb;
	float open_sky = smoothstep(-0.136,-0.01,world_pos.y-world_pos.z*0.31);
	vec3 stone = rock*tint;
	if (moss>0.0) {
		vec2 p = world_pos.xz + world_pos.y*vec2(0.4,0.7);
		vec3 patches = texture(lichen, p*1.32).rgb;
		float mask = smoothstep(0.06,0.38,patches.g+rock.r*0.13);
		stone = mix(stone, patches*vec3(0.59,0.56,0.30),moss*mask);
	}
	// Broad patches of dampness break up reflections independently of scan color.
	float damp = texture(lichen,world_pos.xz*0.55).g;
	float wet = moisture * mix(0.52,1.0,smoothstep(0.04,0.32,damp));
	ALBEDO = stone * mix(0.52,1.06,open_sky) * (1.0-0.20*wet);
	ROUGHNESS = mix(0.88,0.24,wet);
	SPECULAR = mix(0.26,0.68,wet);
}
