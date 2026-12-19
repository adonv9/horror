shader_type spatial;

// One worn finish for the phone and pistol, matched to the arm and blade.
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.);
uniform float metal = 0.;
uniform float gloss = .5;
varying vec3 rest;

float hash(vec3 p) {
	p = fract(p*.3183099+.1);
	p *= 17.;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() { rest = VERTEX; }
void fragment() {
	vec3 base = texture(skin,UV).rgb*tint;
	float grain = noise(rest*1300.);
	float smudge = noise(rest*64.);
	float grime = smoothstep(.44,.78,noise(rest*47.+5.)*.65+noise(rest*190.)*.35);
	// Thin, broken scratches in two directions.
	float a = noise(vec3((rest.x+rest.y*.6+rest.z*.3)*900.,(rest.y-rest.x*.6)*38.,rest.z*38.));
	float b = noise(vec3((rest.y-rest.x*.4+rest.z)*800.,(rest.x+rest.z)*30.,2.));
	float scratch = smoothstep(.80,.93,max(a,b))*smoothstep(.42,.68,smudge);
	vec3 color = base*(.78+.26*grain)*(.80+.34*smudge);
	color = mix(color,vec3(.055,.040,.028),grime*.55);
	color = mix(color,base*1.9+vec3(.055),scratch*.16);
	ALBEDO = color;
	METALLIC = metal*(1.-grime*.8);
	ROUGHNESS = clamp(gloss+.26*(smudge-.5)+.30*grime-.05*scratch,.08,1.);
	SPECULAR = .5;
	NORMAL = normalize(NORMAL+(vec3(grain,noise(rest*1300.+7.),.5)-.5)*.10);
}
