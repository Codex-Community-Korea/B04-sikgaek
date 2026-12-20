shader_type canvas_item;
render_mode unshaded;

// Local x starts at the incoming edge. No writes over the middle third.
uniform int mode = 0;
uniform float side = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform float contact : hint_range(0.0, 1.0) = 0.0;
uniform vec2 target_uv = vec2(-1.0);
uniform float aspect = 1.77778;

float band(float distance_to_line, float radius) {
	return 1.0 - smoothstep(0.0, radius, abs(distance_to_line));
}

void fragment() {
	float x = (side < 0.0 ? UV.x : 1.0-UV.x) * 3.0;
	float y = UV.y;
	float mask = (1.0-smoothstep(0.54,1.0,x))
		* smoothstep(0.13,0.34,y) * (1.0-smoothstep(0.59,0.82,y));
	// The marker can approach either edge when the mouse moves.
	mask *= smoothstep(0.105,0.19,length((UV-target_uv)*vec2(aspect,1.0)));
	float haze = exp(-x*2.9);
	float ink = 0.0;
	vec3 tint;
	if (mode == 2) {
		// Long broken streamlines travel towards the brace side, against pressure.
		float flow = 0.0;
		for (int i=0; i<5; i++) {
			float n = float(i);
			float curve = y - (0.23 + 0.075*n + x*0.21 + 0.019*sin(5.0*x+n));
			float head = fract(x*0.91 + phase*(0.92+n*0.04) + n*0.38);
			float tail = smoothstep(0.0,0.07,head)*(1.0-smoothstep(0.07,0.66,head));
			flow += band(curve,0.012+0.005*contact)*(0.14+0.86*tail);
		}
		ink = 0.37*haze + flow*(0.66+0.14*contact);
		tint = mix(vec3(0.30,0.54,0.68),vec3(0.83,0.94,1.0),min(1.0,flow*1.5));
	} else {
		// Two advancing wave fronts move away from the animal's entry side.
		float arc = x + 3.9*(y-0.445)*(y-0.445);
		float wave = fract(arc*1.56 - phase);
		float crest = band(wave-0.54,0.105);
		float wake = band(wave-0.39,0.25);
		ink = haze*(0.52+contact*0.23) + (0.36*crest+0.16*wake)*(1.0-0.45*x);
		tint = mix(vec3(0.96,0.28,0.23),vec3(1.0,0.59,0.47),crest);
	}
	COLOR = vec4(tint,clamp(ink,0.0,0.78)*mask*opacity);
}
