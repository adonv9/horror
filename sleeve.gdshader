shader_type spatial;
render_mode cull_disabled;

// Shared by every first-person arm. Only the knife arm bends toward the elbow.
uniform bool bend = true;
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
// Creases run around the arm and drift, so they read as bunched cloth.
float folds(vec3 p) {
	float warp = noise(p*vec3(19.,19.,11.))*2.+noise(p*41.)*.7;
	float crease = 1.-abs(sin(p.z*54.+warp*2.6+p.x*17.));
	return crease*crease*(.45+.55*noise(p*23.+4.));
}

// Keep the grip rigid. Below the cuff, guide each sleeve ring toward
// an elbow that follows the hand, always below the frame and away from the lens.
void vertex() {
	rest = VERTEX;
	float z = VERTEX.z;
	float cloth = smoothstep(.088,.13,z);
	VERTEX += NORMAL*(folds(rest)*.012-.005)*cloth;
	if (bend && z > .076) {
		vec3 wrist = (MODELVIEW_MATRIX * vec4(-.009,.002,.083,1.)).xyz;
		vec3 elbow = vec3(wrist.x*.60+.19,-.52,wrist.z*.55-.07);
		vec3 aim = normalize(elbow - wrist);
		elbow = wrist+aim*min(distance(elbow,wrist),.42);
		vec3 side = normalize(cross(vec3(0.,1.,0.),aim));
		vec3 up = normalize(cross(aim,side));
		float t = clamp((z - .083)/.345,0.,1.);
		float shift = smoothstep(.076,.144,z);
		float y = .002 - .12*smoothstep(.087,.292,z) - .025*smoothstep(.28,.44,z);
		float x = -.009 - .164*(z-.083);
		vec2 offset = (VERTEX.xy-vec2(x,y))*mix(1.,.80,shift);
		vec3 point = mix(wrist,elbow,t) + side*offset.x + up*offset.y;
		mat4 local = inverse(MODELVIEW_MATRIX);
		VERTEX = mix(VERTEX,(local*vec4(point,1.)).xyz,shift);
		NORMAL = normalize(mix(NORMAL,mat3(local)*mat3(side,up,aim)*NORMAL,shift));
	}
}
void fragment() {
	vec3 base = COLOR.rgb;
	float cloth = smoothstep(-.02,.03,base.b-base.r);
	float fold = folds(rest);
	float weave = sin((rest.x+rest.y)*2100.)*sin(rest.z*2100.);
	float fine = noise(rest*620.);
	float blotch = noise(rest*74.);
	float grime = smoothstep(.48,.82,noise(rest*38.+9.)*.7+noise(rest*130.)*.3);
	// The weave fades out before it gets small enough to shimmer.
	float near = 1.-smoothstep(.0006,.0016,length(fwidth(rest)));

	vec3 skin = base*mix(vec3(.82,.70,.66),vec3(1.08,.98,.92),blotch);
	skin = mix(vec3(dot(skin,vec3(.33))),skin,.66);
	skin *= .90+.07*fine;
	skin = mix(skin,vec3(.085,.064,.050),grime*.50);
	vec3 fabric = vec3(.150,.158,.138)*(.46+.85*fold+.10*weave*near);
	fabric *= .78+.40*noise(rest*52.);
	fabric = mix(fabric,vec3(.072,.056,.040),grime*.60);
	ALBEDO = mix(skin,fabric,cloth);
	ROUGHNESS = mix(.56+.22*fine,.96,cloth);
	SPECULAR = mix(.36,.12,cloth);
	BACKLIGHT = mix(vec3(.045,.014,.010),vec3(0.),cloth);

	float height = mix(fine*.00010+blotch*.0007,fold*.0105+weave*near*.00012,cloth);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy,NORMAL);
	vec3 r2 = cross(NORMAL,dx);
	float det = dot(dx,r1);
	vec3 slope = sign(det)*(dFdx(height)*r1+dFdy(height)*r2);
	NORMAL = normalize(abs(det)*NORMAL-slope);
}
