shader_type sky;

uniform sampler2D mountains : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D woodland : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	// The reference is a portrait photograph, not an equirectangular panorama.
	// Keep the original skyline level and blend into forest beyond the clearing.
	float elevation = asin(clamp(EYEDIR.y,-1.0,1.0));
	float bearing = atan(EYEDIR.x,-EYEDIR.z);
	float x = bearing * 0.56;
	vec2 uv = vec2(0.5+x,0.548-elevation*0.328);
	vec3 ridge = texture(mountains,clamp(uv,0.001,0.999)).rgb;
	float edge = smoothstep(0.34,0.5,abs(x));
	float wrap = 0.5+0.5*sin(3.0*bearing);
	vec2 trees = vec2(0.04+0.92*wrap,0.42-elevation*0.34);
	vec3 forest = texture(woodland,clamp(trees,0.001,0.999)).rgb;
	float canopy = edge*(1.0-smoothstep(0.58,1.14,elevation));
	vec3 sky_blue = vec3(0.056,0.244,0.59);
	ridge = mix(ridge,sky_blue,smoothstep(0.9,1.52,elevation));
	COLOR = mix(ridge,forest*0.66+vec3(0.018,0.029,0.04),canopy);
}
