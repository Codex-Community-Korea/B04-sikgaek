shader_type spatial;
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D surface : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint : source_color;
uniform vec3 offset;
uniform float growth_bias;
uniform bool wet=false;
varying vec3 p;
varying vec3 n;
void vertex(){p=VERTEX;n=NORMAL;}
void fragment(){
 vec3 N=normalize(n);
 vec3 w=pow(abs(N),vec3(5.0));
 w/=dot(w,vec3(1.0));
 vec3 q=p*0.92+offset;
 vec2 a=q.zy,b=q.xz,c=q.xy;
 vec3 col=texture(stone,a).rgb*w.x+texture(stone,b).rgb*w.y+texture(stone,c).rgb*w.z;
 vec3 m=texture(surface,a).rgb*w.x+texture(surface,b).rgb*w.y+texture(surface,c).rgb*w.z;
 vec2 A=texture(relief,a).rg*2.0-1.0,B=texture(relief,b).rg*2.0-1.0,C=texture(relief,c).rg*2.0-1.0;
 vec3 bump=vec3(0.,-A.y,A.x)*w.x+vec3(B.x,0.,-B.y)*w.y+vec3(C.x,-C.y,0.)*w.z;
 float flow=texture(surface,vec2((p.x+p.z)*2.1,p.y*.28)+.02*m.r).r;
 float water=wet?smoothstep(.32,.75,m.r*.41+flow*.55+N.y*.27):0.;
  float grain=dot(bump,vec3(.35,.54,.41));
 vec2 fault=abs(COLOR.rg-.5+grain*.0025);
 float dist=min(fault.x+smoothstep(.17,.41,-p.z)*.02,fault.y+smoothstep(.08,.32,-p.x)*.025);
 float seam=1.-smoothstep(.0004,.0028,dist);
 float edge=1.-smoothstep(.001,.009,dist);
 float growth=growth_bias+COLOR.b+.21*(m.r-.5)+.24*grain+.08*edge;
 float patch_noise=texture(surface,a*3.7).r*w.x+texture(surface,b*3.7).r*w.y+texture(surface,c*3.7).r*w.z;
 float moss=smoothstep(.52,.78,growth+.33*(patch_noise-.55))*(.35+.65*smoothstep(.05,.46,patch_noise+.16*grain));
 float tuft=clamp(.48+.52*grain+.37*(flow-.5)+.34*(m.g-.65),.0,1.);
 vec3 green=mix(vec3(.13,.17,.045),vec3(.51,.58,.19),clamp(tuft+.35*(patch_noise-.5),0.,1.));
 green=OUTPUT_IS_SRGB?green:pow(green,vec3(2.2));
 col=mix(mix(col,vec3(OUTPUT_IS_SRGB ? .55 : .26),.46)*tint.rgb,green,moss);
 col*=1.-(.59*seam+.18*edge)*(1.-moss*.75);
 water*=1.-moss*.9;
 bump*=.76+moss*.96;

 ALBEDO=col*.96*mix(1.,.77,water)*mix(.73,1.,smoothstep(.0,.15,p.y));
 ROUGHNESS=mix(m.g,.09+.09*m.g,water);
 SPECULAR=mix(.18,.78,water);
 AO=m.b;
 NORMAL=normalize((VIEW_MATRIX*vec4(MODEL_NORMAL_MATRIX*normalize(N+bump*mix(.27,.11,water)),0.)).xyz);
}
