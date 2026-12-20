shader_type canvas_item;

uniform int mode = 0;
uniform float side = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float drift : hint_range(0.0, 1.0) = 0.0;
uniform float contact : hint_range(0.0, 1.0) = 0.0;

float stroke(float value, float center, float width) {
	return 1.0 - smoothstep(width, width + 0.009, abs(value-center));
}

void fragment() {
	float near_side = UV.x;
	if (side > 0.0) {
		near_side = 1.0-UV.x;
	}
	float y = UV.y;
	float body = smoothstep(0.13,0.27,y) * (1.0-smoothstep(0.57,0.76,y));
	float motion = sin(y * 17.0 + 1.1*drift)*0.006;
	float ink = 0.0;
	vec3 tint = vec3(0.89,0.52,0.26);
	if (mode == 1) {
		float fog = 1.0-smoothstep(0.012,0.107,near_side+motion);
		float bevel = abs(y-0.391)*0.20;
		float broken_brace = (1.0-smoothstep(0.04,0.11,abs(y-0.391))) *
			(stroke(near_side-bevel,0.044,0.003) + 0.62*stroke(near_side-bevel,0.065,0.003));
		ink = fog*body*(0.29+0.13*contact) + broken_brace*(0.44+0.12*contact);
		tint = mix(vec3(0.84,0.57,0.30),vec3(0.86,0.36,0.29),contact);
	} else if (mode == 2) {
		float stripe_scope = (1.0-smoothstep(0.06,0.135,near_side)) * smoothstep(0.018,0.045,near_side);
		float r = y-near_side*1.26-0.021*drift;
		float hatch = stroke(r,0.32,0.002) + 0.82*stroke(r,0.40,0.002) + 0.64*stroke(r,0.48,0.002);
		ink = stripe_scope*hatch*0.58 + (1.0-smoothstep(0.005,0.091,near_side))*body*(0.11+0.07*contact);
		tint = vec3(0.72,0.87,0.94);
	}
	COLOR = vec4(tint, min(0.72, ink)*opacity);
}