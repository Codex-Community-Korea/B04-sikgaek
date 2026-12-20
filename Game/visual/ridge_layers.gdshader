shader_type sky;
uniform float storm : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_dir = vec3(0.73,0.35,-0.58);
uniform float warm : hint_range(0.0,1.0)=0.75;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float no(vec2 p){
	vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
float cloud(vec2 p){return no(p)*0.58+no(p*2.11+4.9)*0.28+no(p*4.53+7.3)*0.14;}
float crest(vec2 q,float seed,float floor_h,float height,float freq){
	float folds=no(q*freq+vec2(seed,8.7));
	float breaks=no(q*(freq*3.22)+vec2(seed*0.57,13.7));
	float teeth=1.-abs(2.*no(q*(freq*7.7)+vec2(seed,18.36))-1.);
	float valley=pow(max(dot(q,normalize(vec2(0.78,-0.62))),0.),24.);
	return floor_h+height*(0.73*folds+0.23*breaks+0.04*teeth-0.27*valley);
}
void sky(){
	vec3 d=normalize(EYEDIR); vec2 q=normalize(d.xz+vec2(0.0001));
	float y=max(d.y,0.);
	float sun=max(0., dot(d,normalize(sun_dir)));
	float tangential=max(0.,dot(q,normalize(sun_dir.xz)));
	float spill=pow(tangential,7.)*exp(-y*3.5);
	vec3 top=vec3(0.12,0.32,0.56);
	vec3 rim=mix(vec3(0.49,0.68,0.76),vec3(0.86,0.66,0.40),spill*warm);
	vec3 clear=mix(rim,top,smoothstep(0.,0.78,y));
	vec2 projection=d.xz/(0.23+y)*vec2(1.43,2.2)+vec2(6.5,13.5);
	float field=cloud(projection);
	float body=smoothstep(0.46,0.68,field)*smoothstep(0.015,0.16,y);
	float shade=clamp((field-cloud(projection+vec2(0.17,-0.13)))*3.5+0.40,0.,1.);
	vec3 cloud_lit=mix(vec3(0.46,0.53,0.60),mix(vec3(0.88,0.91,0.89),vec3(0.98,0.79,0.56),spill*warm),shade);
	vec3 sky_col=mix(clear,cloud_lit,body*0.89);
	sky_col+=vec3(0.46,0.25,0.09)*(pow(sun,13.)*0.23+pow(sun,70.)*0.28)*warm;
	// The wide glow is soft; a heavily veiled disc can't dominate the aiming view.
	sky_col=mix(sky_col,vec3(0.97,0.90,0.74),smoothstep(0.99968,0.99992,sun)*(1.-body*0.88)*warm);
	float far_y=crest(q,7.0,0.033,0.30,3.4);
	float middle_y=crest(q,14.0,-0.053,0.30,4.4);
	float near_y=crest(q,28.0,-0.132,0.24,5.25);
	float angle=atan(d.x,-d.z);
	vec2 gullies=vec2(angle*92.+d.y*16.,d.y*110.);
	float texture_mass=(no(gullies*0.25)*0.66+no(gullies)*0.34)-0.5;
	float light_folds=clamp((no(gullies*0.19+vec2(2.4,7.3))-0.39)*1.75,0.,1.);
	vec3 air=mix(vec3(0.46,0.62,0.65),vec3(0.73,0.58,0.43),spill*warm*0.82);
	float front_ground=clamp((d.y+0.31)*2.4,0.,1.);
	vec3 far_hill=mix(vec3(0.35,0.51,0.60),air,0.63);
	vec3 middle_hill=mix(vec3(0.16,0.29,0.31)+texture_mass*0.07,air,0.32+(1.-front_ground)*0.31);
	vec3 near_base=mix(vec3(0.065,0.158,0.15),vec3(0.28,0.28,0.14),light_folds*spill*warm);
	vec3 near_hill=mix(near_base+texture_mass*0.06,air,0.23+(1.-front_ground)*0.29);
	vec3 daylight=mix(sky_col,far_hill,1.-smoothstep(far_y-0.004,far_y+0.005,d.y));
	daylight=mix(daylight,middle_hill,1.-smoothstep(middle_y-0.004,middle_y+0.004,d.y));
	daylight=mix(daylight,near_hill,1.-smoothstep(near_y-0.004,near_y+0.004,d.y));
	vec3 wet_cloud=mix(vec3(0.13,0.20,0.26),vec3(0.46,0.54,0.57),shade);
	vec3 rain=mix(vec3(0.25,0.34,0.41),wet_cloud,0.46+0.54*body);
	rain=mix(rain,vec3(0.14,0.23,0.26)+texture_mass*0.04,1.-smoothstep(far_y-0.022,far_y+0.014,d.y));
	COLOR=mix(daylight,rain,storm);
}
