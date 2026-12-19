shader_type spatial;
render_mode cull_disabled;
// What is left of the dress: rotten cloth stuck to the body, full of holes.
uniform sampler2D weave : source_color, repeat_enable;
varying vec3 rest;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { rest = COLOR.rgb * 2.0 - vec3(1.0, 0.0, 1.0); }
void fragment() {
	float rot = noise(rest * 9.0) * .48 + noise(rest * vec3(46.0, 17.0, 46.0)) * .34 + noise(rest * vec3(150.0, 60.0, 150.0)) * .18;
	// Only fray the hem. Keep the yoke continuous and dark.
	float hem = smoothstep(.91,1.04,rest.y + .056*(rot-.5));
	if (hem < .22 && rot > .40 + hem) discard;
	float soak = noise(rest * 5.0 + 3.0);
	float thread = dot(texture(weave, vec2(rest.x + rest.z, rest.y) * 5.0).rgb, vec3(.33));
	vec3 c = (.16+thread) * mix(vec3(.32,.092,.063), vec3(.10,.047,.034), noise(rest * 8.0 + 9.0));
	c = mix(c, vec3(.085, .008, .006), smoothstep(.42, .72, soak + .25 * (1.0 - smoothstep(.95, 1.3, rest.y))));
	ALBEDO = c * mix(.45, 1.0, 1.0-smoothstep(.47,.65,rot));
	ROUGHNESS = .86;
}
