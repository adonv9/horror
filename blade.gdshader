shader_type spatial;

// Worn steel: brushed along the blade, pitted, with old grime near the grip.

varying vec3 rest;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	rest = VERTEX;
	float f = sign(PROJECTION_MATRIX[1][1]) / tan(radians(25.));
	PROJECTION_MATRIX[0][0] *= f / PROJECTION_MATRIX[1][1];
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = .35;
}
void fragment() {
	vec3 tint = vec3(.42,.46,.49);
	float etch = abs(rest.x-.005);
	float stamp = step(etch,.002)*step(.081,rest.y)*step(rest.y,.088);
	tint *= 1.-.52*stamp*step(.5,fract(rest.y*520.));
	tint += vec3(.28)*(1.-smoothstep(.00045,.0011,abs(rest.z)));
	float brushed = noise(rest.xy*vec2(1500.,70.));
	float pits = smoothstep(.66,.86,noise(rest.xy*420.)*.6+noise(rest.xy*980.)*.4);
	float stain = smoothstep(.42,.78,noise(rest.xy*vec2(46.,30.)+3.))*(1.-smoothstep(.05,.20,rest.y));
	vec3 steel = mix(vec3(dot(tint,vec3(.33))),tint,.45)*(.46+.16*brushed);
	steel = mix(steel,vec3(.13,.085,.055),pits*.45);
	ALBEDO = mix(steel,vec3(.095,.024,.015),stain*.66);
	METALLIC = .48*(1.-pits)*(1.-stain);
	ROUGHNESS = clamp(.52+.21*brushed+.4*pits+.25*stain,0.,1.);
	SPECULAR = .29;
}
