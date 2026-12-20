shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform bool valid;
uniform float side;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(0.42,0.49);
	p.x *= side;
	float toe = (length((p - vec2(-0.003,-0.049)) / vec2(0.060,0.086))-1.0)*0.06;
	float heel = (length((p - vec2(0.003,0.081)) / vec2(0.049,0.054))-1.0)*0.05;
	float arch = length((p - vec2(0.019,0.029))*vec2(1.0,0.55))-0.027;
	float d = min(min(toe,heel),arch);
	float halo = exp(-dot(p,p*vec2(100.0,65.0)));
	float sole = 1.0-smoothstep(-0.024,0.034,d);
	ALBEDO = vec3(1.0);
	ALPHA = min(1.0,0.62*sole+0.72*halo) * (valid ? 1.0 : 0.16) * fade;
}
