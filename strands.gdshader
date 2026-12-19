shader_type spatial;
render_mode cull_disabled;
// Hanging strips: hair strings and torn cloth. Every vertex of a strip sits on its
// root and is dropped along world gravity here, so it hangs properly in any pose.
// UV.x is the side (-1..1), UV.y runs root to tip.
// COLOR: r length, g random, b half width, a push away from the body.
uniform vec3 tint : source_color = vec3(.03, .025, .022);
uniform vec3 stain : source_color = vec3(.10, .012, .008);
uniform float gloss = .65;
uniform float torn = 0.0;
varying float tip;
varying float side;
varying float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	mat3 turn = transpose(mat3(MODEL_MATRIX));
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 g = normalize(turn * vec3(0.0, -1.0, 0.0));
	vec3 n = normalize(NORMAL);
	vec3 lat = n - g * dot(n, g);
	float t = UV.y;
	float len = COLOR.r;
	float r = COLOR.g * 6.283;
	float s = t * len;
	vec3 p = VERTEX + lat * COLOR.a * (1.0 - exp(-s * 16.0)) + n * .018 * sin(min(s * 20.0, 3.14));
	p += g * s;
	vec3 cross_dir = normalize(cross(g, lat + vec3(.001, .002, .0)));
	p += cross_dir * (sin(s * 24.0 + r * 5.0) * .010 + sin(TIME * 1.4 + r + s * 5.0) * .022) * t;
	p += lat * (sin(s * 17.0 + r * 3.0) * .008 + sin(TIME * 1.1 + r * 2.0) * .012) * t;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 look = normalize(eye - p);
	vec3 wide = normalize(mix(normalize(cross(g, look)), cross_dir, torn * .8));
	p += wide * UV.x * COLOR.b * (1.0 - t * mix(.85, .35, torn));
	VERTEX = p;
	NORMAL = normalize(look + wide * UV.x * .9 + lat * .3);
	tip = t; side = UV.x; seed = COLOR.g;
}
void fragment() {
	float fibre = noise(vec2(side * mix(5.0, 16.0, torn) + seed * 40.0, tip * 5.0));
	if (torn > .5) {
		float edge = abs(side) + noise(vec2(tip * 13.0 + seed * 31.0, seed * 9.0)) * .75;
		float hole = noise(vec2(side * 2.4 + seed * 17.0, tip * 7.0 + seed * 50.0));
		if (edge > 1.25 || hole > .80 || tip > .62 + .38 * noise(vec2(side * 4.0 + seed * 20.0, seed * 30.0))) discard;
	}
	vec3 c = tint * mix(.35, 1.5, fibre);
	ALBEDO = mix(c, stain * (.4 + fibre), torn * smoothstep(.25, .9, tip + fibre * .35 - .1));
	ROUGHNESS = 1.0 - gloss * mix(.6, 1.0, fibre);
	SPECULAR = .45;
}
