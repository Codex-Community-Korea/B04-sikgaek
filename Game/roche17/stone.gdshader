shader_type spatial;

uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lichen : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float moisture = 0.0;
uniform bool leaves = false;
uniform float moss = 0.0;
varying mat3 to_view;
varying vec3 world_pos;

void vertex() {
	to_view = MODELVIEW_NORMAL_MATRIX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(to_view * (texture(relief,UV,-0.7).rgb*2.0-1.0));
	NORMAL = normalize(mix(NORMAL,n,0.86));
	vec3 rock = texture(scan, UV,-0.8).rgb;
	float open_sky = smoothstep(-0.136,-0.01,world_pos.y-MODEL_MATRIX[3].y-0.09);
	vec3 stone = rock*tint;
	if (moss>0.0) {
		vec2 p = world_pos.xz + world_pos.y*vec2(0.4,0.7);
		vec3 patches = texture(lichen, p*1.32).rgb;
		float mask = smoothstep(0.06,0.38,patches.g+rock.r*0.13);
		stone = mix(stone, patches*vec3(0.59,0.56,0.30),moss*mask);
	}
	if (leaves) {
		// Scatter pointed ochre leaves with a narrow central vein.
		vec2 cell = world_pos.xz * 6.5;
		float seed = fract(sin(dot(floor(cell),vec2(41.7,79.3)))*4375.13);
		vec2 axis = vec2(cos(seed*6.28),sin(seed*6.28));
		vec2 q = fract(cell)-0.5;
		float u = dot(q,axis);
		float v = abs(dot(q,vec2(-axis.y,axis.x))+0.15*u*u);
		float edge = 0.19*(1.0-abs(u)*2.15)-v;
		float mask = smoothstep(-0.014,0.014,edge);
		vec3 leaf = mix(vec3(0.24,0.055,0.008),vec3(0.85,0.43,0.055),seed);
		stone = mix(stone,leaf*(0.7+rock.r+0.35*step(v,0.012)),mask);
	}
	ALBEDO = stone * mix(0.55,1.08,open_sky);
	ROUGHNESS = mix(0.80,0.13+0.19*rock.g,moisture);
	SPECULAR = mix(0.29,0.85,moisture);
}
