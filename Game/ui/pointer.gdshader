shader_type canvas_item;
uniform int row = 0;
varying vec4 fade;
void vertex(){fade=COLOR;}
void fragment(){
	vec2 px=UV*vec2(1672.,941.);
	vec2 pos=px;
	if(px.x>566. && px.x<614.){
		if(abs(px.y-401.)<24.) pos.x+=315.;
		if(abs(px.y-401.-float(row)*71.)<24.) pos=vec2(px.x,px.y-float(row)*71.);
	}
	COLOR=texture(TEXTURE,pos/vec2(1672.,941.))*fade;
}

