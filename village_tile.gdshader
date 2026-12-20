shader_type spatial;
uniform sampler2D grain : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool roof=false;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz;
	vec2 tile=p/vec2(.26,.133);
	if(roof){
		tile=vec2((p.x+p.y)*5.5,world.y*7.8);
	}else{
		tile.x+=.5*mod(floor(tile.y),2.);
	}
	float v=fract(sin(dot(mod(floor(tile),128.),vec2(12.32,41.72)))*1642.);
	vec2 uv=fract(tile);
	vec2 edge=min(uv,1.-uv);
	float d=min(edge.x*1.9,edge.y);
	float blur=max(fwidth(p.x),fwidth(p.y));
	float joint=mix(smoothstep(.01,.064,d),.88,smoothstep(.004,.046,blur));
	vec3 grit=texture(grain,p*.57).rgb;
	float wear=texture(stains,p*.116).r;
	if(roof){
		float flute=.74+.26*cos(uv.x*TAU);
		ALBEDO=vec3(.59,.155,.066)*(.54+v*.39)*flute*(.55+grit.r)*(.55+.45*joint);
	}else{
		ALBEDO=(.075+grit)*vec3(.83,.81,.76)*(.67+.43*v)*(.25+.75*joint)*(.46+.9*wear);
	}
	ROUGHNESS=.57+.35*wear;
	SPECULAR=.26;
}
