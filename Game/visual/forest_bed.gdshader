shader_type spatial;
render_mode cull_disabled;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p_ws;
varying float verge;
void vertex() {
	p_ws=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	verge=COLOR.r;
}
void fragment(){
	vec2 p=p_ws.xz;
	vec3 detail=texture(forest_tex,p*0.83).rgb;
	vec3 coarse=texture(forest_tex,vec2(0.81*p.x-0.59*p.y,0.59*p.x+0.81*p.y)*0.19).rgb;
	float variation=clamp(coarse.g*1.65+0.11*sin(p.x*0.87+p.y*0.31)+0.08*sin(p.y*0.54),0.0,1.0);
	vec3 track=detail*vec3(0.69,0.61,0.53);
	vec3 litter=detail*mix(vec3(0.74,0.61,0.47),vec3(0.47,0.62,0.32),smoothstep(0.19,0.57,variation));
	ALBEDO=mix(track,litter,verge)*0.85;
	ROUGHNESS=0.94;
	SPECULAR=0.13;
}
