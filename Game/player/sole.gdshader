shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
uniform bool valid;
uniform float peril : hint_range(0.0, 1.0) = 0.0;
uniform bool will_slide = false;
uniform float side;
uniform float fade = 1.0;
uniform bool conformed = false;
varying float local_elevation;

void vertex() {
	// This is the actual triangulated rock height relative to the selected point.
	local_elevation = VERTEX.y - 0.014;
}

// The projected face normal points downslope. Keep this in unmirrored UV.
uniform vec2 downhill_uv = vec2(0.0);
float downhill_mark(vec2 q, vec2 raw){
	float len_dir=length(raw);
	vec2 axis=raw/max(len_dir,0.0001);
	vec2 transverse=vec2(-axis.y,axis.x);
	vec2 m=vec2(dot(q,axis),dot(q,transverse));
	float across=abs(m.y);
	float notch=abs(m.x+across*0.73-0.010);
	float edge=max(notch-0.0037,across-0.022);
	float aa=max(fwidth(edge)*0.63,0.0012);
	return (1.0-smoothstep(-aa,aa,edge))*smoothstep(0.078,0.25,len_dir);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(0.42,0.49);
	vec2 unmirrored = p;
	p.x *= side;
	float toe = (length((p - vec2(-0.003,-0.049)) / vec2(0.060,0.086))-1.0)*0.06;
	float heel = (length((p - vec2(0.003,0.081)) / vec2(0.049,0.054))-1.0)*0.05;
	float arch = length((p - vec2(0.019,0.029))*vec2(1.0,0.55))-0.027;
	float d = min(min(toe,heel),arch);
	float halo = exp(-dot(p,p*vec2(100.0,65.0)));
	float sole = 1.0-smoothstep(-0.024,0.034,d);
	float rim = smoothstep(-0.028,0.020,d);
	float fray = smoothstep(-0.14,0.32,sin(p.x*96.0+p.y*25.0)*sin(p.y*67.0));
	ALBEDO = mix(vec3(1.0,0.99,0.96),vec3(1.0,0.68,0.27),peril);
	if (will_slide) { ALBEDO = mix(ALBEDO,vec3(0.93,0.22,0.18),0.85); }
	// A fine angled contour stays inside the planted area. It does not cover
	// the environment or suggest that an unsupported rock shoulder is solid.
	float inside = 1.0 - smoothstep(-0.018,0.006,d);
	if (conformed) {
		float elevation = clamp(local_elevation,-0.10,0.10);
		float upper = smoothstep(0.008,0.055,elevation)*inside;
		float lower = smoothstep(0.008,0.055,-elevation)*inside;
		ALBEDO = mix(ALBEDO, vec3(1.0,1.0,0.77), upper * 0.44);
		ALBEDO = mix(ALBEDO, vec3(0.39,0.48,0.52), lower * 0.48);
		float band_distance = min(abs(elevation - 0.024),abs(elevation + 0.024));
		float aa = max(0.0015, fwidth(elevation)*0.9);
		float contour = (1.0-smoothstep(0.0010,0.0010+aa,band_distance))*inside;
		vec3 ridge = elevation>0.0 ? vec3(1.0,1.0,0.93) : vec3(0.24,0.33,0.37);
		ALBEDO = mix(ALBEDO,ridge,contour*0.57);
	}
	float slope_mark = downhill_mark(unmirrored,downhill_uv) * (1.0-smoothstep(-0.013,0.000,d));
	ALBEDO = mix(ALBEDO,vec3(0.13,0.16,0.17),slope_mark*0.55);
	ALPHA = min(1.0,0.66*sole+0.68*halo) * (1.0-0.31*max(peril,will_slide ? 0.84 : 0.0)*rim*fray) * (valid ? 1.0 : 0.0) * fade;
}
