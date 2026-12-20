shader_type canvas_item;
render_mode unshaded;

uniform int mode = 0;
uniform int species = 0;
uniform float side = 0.0;
uniform float opacity : hint_range(0.0,1.0) = 0.0;
uniform float accent : hint_range(0.0,1.0) = 0.0;
uniform float sweep : hint_range(0.0,1.0) = 0.0;
uniform float contact : hint_range(0.0,1.0) = 0.0;

float stroke(float value, float center, float width, float feather) {
	return 1.0 - smoothstep(width, width + feather, abs(value-center));
}

float interval(float y, float top, float bottom, float feather) {
	return smoothstep(top-feather,top,y)*(1.0-smoothstep(bottom,bottom+feather,y));
}

void fragment() {
	float x = side < 0.0 ? UV.x : 1.0-UV.x;
	float y = UV.y;
	float ink = 0.0;
	vec3 tint = vec3(0.86,0.48,0.32);
	if ((mode == 1 || mode == 3) && species <= 0) {
		// Animal: a compact, almost solid coral pennant on the source side.
		// The darker bezel behind it keeps the silhouette legible on sunlit soil.
		float armor = 1.0-smoothstep(0.046,0.137,x);
		float haze = armor*interval(y,0.25,0.49,0.23);
		float wing = abs(y-0.415)*0.40;
		float wing_y = interval(y,0.333,0.496,0.018);
		float bevel = stroke(x+wing,0.110,0.009,0.010) * wing_y;
		float pinstripe = stroke(x+wing,0.082,0.0065,0.007) * wing_y;
		float line = max(bevel,pinstripe*0.78);
		float bezel = stroke(x+wing,0.101,0.030,0.007) * wing_y;
		float edge_rim = (1.0-smoothstep(0.009,0.028,x)) * interval(y,0.266,0.583,0.090);
		float block = max(line,edge_rim*0.94);
		ink = max(bezel*0.61,block) + haze*(0.24+accent*0.19);
		tint = mix(vec3(0.155,0.055,0.075),vec3(1.0,0.37,0.32),clamp(block*1.2 + haze*0.36+accent*0.19,0.0,1.0));
		if (mode == 3) {
			// Only real shoulder contact switches to the warm angled accent.
			float third = stroke(x + wing,0.127,0.006,0.006)*interval(y,0.369,0.459,0.023);
			float touch = max(block*0.59,third*0.92)*contact;
			tint = mix(tint,vec3(1.0,0.82,0.51),clamp(touch*1.3,0.0,0.78));
			ink += third*contact*0.72;
		}
	} else if ((mode == 1 || mode == 3) && species == 2) {
		// The edge rock only: low, small amber S mark rather than a big general alarm.
		float curvature = sin((y-0.585)*36.0)*0.010;
		float local = stroke(x + curvature,0.055,0.0045,0.0055) * interval(y,0.555,0.657,0.023);
		float backing = stroke(x + curvature,0.056,0.0130,0.010) * interval(y,0.547,0.673,0.032);
		float grounded = (1.0-smoothstep(0.014,0.112,x)) * interval(y,0.545,0.671,0.056);
		ink = max(local*0.93,backing*0.58)+grounded*(0.20+accent*0.12);
		tint = mix(vec3(0.14,0.095,0.030),vec3(1.0,0.80,0.40),clamp(max(local*1.1,grounded*0.44)+accent*0.13,0.0,1.0));
	} else if ((mode == 1 || mode == 3) && species == 1) {
		// Broad shape from the living source, not a box over the middle of the trail.
		float frame = (1.0-smoothstep(0.017,0.138,x))*interval(y,0.238,0.580,0.11);
		float range = (1.0-smoothstep(0.111,0.147,x))*smoothstep(0.000,0.018,x);
		float lean = x*0.42;
		float paired = max(stroke(y+lean,0.371,0.013,0.019),stroke(y-lean,0.474,0.012,0.018))*range;
		float trim = stroke(x,0.024,0.005,0.012)*interval(y,0.266,0.573,0.074);
		ink = max(paired*0.96,trim*0.84)+frame*(0.27+accent*0.14);
		tint = mix(vec3(0.27,0.09,0.06),vec3(1.0,0.49,0.26),clamp(max(paired*1.25,trim)+frame*0.41,0.0,1.0));
		if (mode == 3) {
			tint = mix(tint,vec3(1.0,0.84,0.60),contact*paired*0.67);
			ink += contact*paired*0.37;
		}
	} else if (mode == 2) {
		// Wind: elongated, translucent needles in an inward sweep, not a warning frame.
		float fringe = 1.0-smoothstep(0.009,0.095,x);
		float shear = y - x*1.28 - sweep*0.075;
		float longest = stroke(shear,0.305,0.0034,0.010)*(1.0-smoothstep(0.112,0.157,x))*smoothstep(0.004,0.021,x);
		float middle = stroke(shear,0.411,0.0028,0.009)*(1.0-smoothstep(0.079,0.123,x))*smoothstep(0.003,0.012,x);
		float short_tip = stroke(shear,0.506,0.0022,0.007)*(1.0-smoothstep(0.056,0.108,x));
		float blades = max(longest,max(middle*0.83,short_tip*0.64));
		float core = max(stroke(shear,0.305,0.0018,0.005)*longest,stroke(shear,0.411,0.0015,0.004)*middle);
		ink = blades*(0.76+contact*0.14) + fringe*interval(y,0.24,0.58,0.17)*(0.13+0.10*contact);
		tint = mix(vec3(0.49,0.72,0.83),vec3(0.86,0.98,1.0),core*0.76+contact*0.20);
	}
	COLOR = vec4(tint,min(0.92,ink)*opacity);
}