shader_type spatial;
render_mode unshaded, shadows_disabled;

// A single batch of distant apartment blocks. Measure bays in world metres.
varying vec3 world;
varying flat float seed;
varying flat vec3 face;

float noise2(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	seed = noise2(MODEL_MATRIX[3].xz);
	face = NORMAL;
}
void fragment() {
	float x = abs(face.x) > .5 ? world.z : world.x;
	vec2 grid = vec2(x / (seed < .5 ? 2.45 : 3.25),world.y/3.05);
	vec2 pane = fract(grid);
	vec2 id = floor(grid) + seed*89.;
	float stripe = noise2(vec2(id.x,seed));
	vec3 stone = vec3(.003,.005,.0065)*(.5+seed+.24*stripe);
	// Filter narrow mullions and slab edges as they shrink below one pixel.
	vec2 pixel = max(fwidth(grid),vec2(.001));
	stone *= .65+.35*smoothstep(.06-pixel.y,.06+pixel.y,pane.y);
	vec3 colour=stone * (.63+.37*abs(face.z));
	vec2 frame = smoothstep(vec2(.16,.24)-pixel,vec2(.16,.24)+pixel,pane);
	frame *= 1.-smoothstep(vec2(.84,.74)-pixel,vec2(.84,.74)+pixel,pane);
	float bar = smoothstep(.025-pixel.x,.025+pixel.x,abs(pane.x-.5));
	if(abs(face.y)<.5) colour=mix(colour,stone*(.1+.1*noise2(id)),bar*frame.x*frame.y);
	ALBEDO=colour;
}
