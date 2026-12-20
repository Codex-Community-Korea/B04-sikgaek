shader_type sky;

uniform float storm : hint_range(0.0, 1.0) = 0.0;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float value(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),f.x),f.y);}
float ridge(vec3 d,float phase,float base,float tall,float scale){
	// Circular sampling avoids the atan seam and keeps the horizon fixed in world space.
	vec2 x=d.xz/max(length(d.xz),0.001);
	float wave=value(x*scale+vec2(phase,12.8))*0.8;
	float grain=value(x*(scale*3.07)+vec2(phase,17.2))*0.15;
	float spine=(1.0-abs(2.0*value(x*(scale*6.3)+vec2(17.4,phase))-1.0))*0.05;
	float valley = exp(-pow(x.x*4.5,2.0))*smoothstep(0.3,0.8,-x.y);
	return base+tall*(wave+grain+spine-valley*0.27);
}
void sky(){
	vec3 d=normalize(EYEDIR);
	float y=max(d.y,0.0);
	vec3 blue=mix(vec3(0.74,0.83,0.85),vec3(0.27,0.54,0.77),smoothstep(0.0,0.85,y));
	vec2 p=d.xz/(0.2+y)*1.45+vec2(4.1,1.9);
	float n=value(p)*0.58+value(p*2.04)*0.28+value(p*4.15)*0.14;
	vec3 color=mix(blue,vec3(0.91,0.93,0.91),smoothstep(0.48,0.7,n)*smoothstep(0.02,0.20,y)*0.71);
	float far_y=ridge(d,7.0,0.043,0.29,3.1);
	float mid_y=ridge(d,14.0,-0.04,0.27,4.15);
	float near_y=ridge(d,28.0,-0.105,0.21,5.0);
	vec3 haze=vec3(0.66,0.73,0.74);
	vec2 slope_uv=vec2(atan(d.x,-d.z)*87.0,d.y*150.0);
	float grain=(value(slope_uv)*0.60+value(slope_uv*2.05)*0.40)-0.50;
	vec3 far_col=mix(vec3(0.48,0.60,0.66),haze,0.54*(1.0-smoothstep(0.00,0.21,d.y)));
	vec3 mid_col=mix(vec3(0.30,0.41,0.43)+grain*0.036,haze,0.48*(1.0-smoothstep(-0.11,0.14,d.y)));
	vec3 near_col=mix(vec3(0.22,0.31,0.28)+grain*0.07,haze,0.43*(1.0-smoothstep(-0.20,0.12,d.y)));
	color=mix(color,far_col,1.0-smoothstep(far_y-0.006,far_y+0.006,d.y));
	color=mix(color,mid_col,1.0-smoothstep(mid_y-0.006,mid_y+0.006,d.y));
	color=mix(color,near_col,1.0-smoothstep(near_y-0.008,near_y+0.008,d.y));
	vec3 rain_color = mix(vec3(0.27,0.34,0.42),vec3(0.48,0.57,0.61), smoothstep(0.04,0.79,y)) * (0.57+0.43*clamp(dot(color,vec3(0.2126,0.7152,0.0722)),0.0,1.0));
	COLOR=mix(color,rain_color,storm*0.88);
}
