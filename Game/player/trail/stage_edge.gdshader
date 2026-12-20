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
	if (mode == 1 || mode == 3) {
		float impact = mode == 3 ? contact : 0.0;
		float fog = 1.0-smoothstep(0.013,0.117,near_side+motion);
		float bevel = abs(y-0.414)*0.23;
		float brace_y = 1.0-smoothstep(0.045,0.112,abs(y-0.414));
		float a = stroke(near_side-bevel,0.034,0.006);
		float b = 0.76*stroke(near_side-bevel,0.061,0.006);
		float brace = brace_y*(a+b);
		float rim = (1.0-smoothstep(0.0045,0.015,near_side))*body*0.66;
		float rim_shadow = brace_y*stroke(near_side-bevel,0.039,0.013);
		ink = max(rim, max(brace*0.92,rim_shadow*0.47)) + fog*body*(0.28+0.25*impact);
		tint = mix(vec3(0.32,0.11,0.12),vec3(1.0,0.43,0.33),clamp(max(rim*1.55,brace)+fog*0.39+impact*0.25,0.0,1.0));
		if (mode == 3) {
			// Single brief contact accent, same source edge. Never a full-frame flash.
			float notch = (1.0-smoothstep(0.018,0.067,abs(y-0.414))) *
				stroke(near_side-bevel,0.091,0.006);
			ink += notch*0.52*impact;
			tint = mix(tint,vec3(1.0,0.82,0.68),clamp(notch*impact,0.0,0.62));
		}
	} else if (mode == 2) {
		float stripe_scope = (1.0-smoothstep(0.06,0.135,near_side)) * smoothstep(0.018,0.045,near_side);
		float r = y-near_side*1.26-0.021*drift;
		float hatch = stroke(r,0.32,0.002) + 0.82*stroke(r,0.40,0.002) + 0.64*stroke(r,0.48,0.002);
		ink = stripe_scope*hatch*0.58 + (1.0-smoothstep(0.005,0.091,near_side))*body*(0.11+0.07*contact);
		tint = vec3(0.72,0.87,0.94);
	}
	COLOR = vec4(tint, min(0.90, ink)*opacity);
}