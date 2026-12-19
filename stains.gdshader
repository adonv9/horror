shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fabric : source_color, hint_default_white;
uniform bool cloth;
varying vec3 rest;
void vertex(){rest=VERTEX;}
void fragment(){
	vec3 p=rest*39.0;
	float weave=sin(p.x*3.1+p.y*.83)*sin(p.y*1.7+p.z*2.7);
	float flake=sin(p.z+p.y*.43+sin(p.x*1.3))*sin(p.x*1.1+sin(p.y*.54)+p.z*.33);
	float wet=smoothstep(-.6,.68,flake+.22*weave);
	vec3 dye=mix(vec3(.021,.002,.003),vec3(.212,.01,.006),wet);
	vec3 grain=texture(fabric,UV).rgb;
	ALBEDO=dye*(.58+.22*weave+grain*.56)*(cloth?.71:1.);
	ROUGHNESS=mix(.89,.46,wet);
	SPECULAR=.26;
}
