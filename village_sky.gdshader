shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap,repeat_enable;
float hash(float n){return fract(sin(n*43.27)*2753.38);}
float ridge(float n){
	float f=fract(n);
	return mix(hash(floor(n)),hash(floor(n)+1.),smoothstep(0.,1.,f));
}
void sky(){
	float x=SKY_COORDS.x;
	float y=EYEDIR.y;
	vec3 mist=texture(clouds,SKY_COORDS).rgb;
	float cloud=clamp(dot(mist,vec3(.3,.55,.15))*1.6,0.,1.);
	COLOR=mix(vec3(.016,.029,.041),vec3(.065,.098,.119),cloud)*(.42+.58*exp(-3.*max(0.,y)));
	for(int i=0;i<2;i++){
		float u=x+float(i)*.47;
		float h=.29-float(i)*.115+.068*sin(u*TAU*5.)+.044*cos(u*TAU*11.);
		h+=.046*ridge(u*51.)+.015*ridge(u*240.)+.007*ridge(u*1200.);
		float trees=.009*ridge(u*3110.)+.005*ridge(u*5800.);
		float haze=clamp((h-y)*4.,0.,1.);
		vec3 rock=mix(vec3(.009,.018,.024),vec3(.002,.006,.007),float(i));
		rock+=vec3(.004,.009,.011)*haze*(.45+.55*ridge(u*164.+y*4.));
		COLOR=mix(COLOR,rock,1.-smoothstep(h+trees-.001,h+trees+.001,y));
	}
	COLOR *= .54;
}
