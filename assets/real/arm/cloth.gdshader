shader_type spatial;
// Cloth for the hands: projected from the resting pose, so it never slides when
// fingers bend, and drawn through the hands' own narrower lens.
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 14.0;
uniform float depth = 1.0;
uniform float flatten = 0.0;
uniform float lens = 50.0;
uniform bool use_uv = false;
varying vec3 spot;
varying vec3 facing;
void vertex() {
	spot = CUSTOM0.xyz;
	facing = CUSTOM1.xyz;
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(lens * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = 0.35;
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 color; vec3 bump; float r;
	if (use_uv) {
		vec2 at = UV * tiles;
		color = texture(diff, at).rgb; r = texture(rough, at).r;
		bump = texture(nor, at).xyz * 2.0 - 1.0;
	} else {
		vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z;
		vec2 a = spot.zy * tiles, b = spot.xz * tiles, c = spot.xy * tiles;
		color = texture(diff, a).rgb * w.x + texture(diff, b).rgb * w.y + texture(diff, c).rgb * w.z;
		r = texture(rough, a).r * w.x + texture(rough, b).r * w.y + texture(rough, c).r * w.z;
		vec3 na = texture(nor, a).xyz * 2.0 - 1.0, nb = texture(nor, b).xyz * 2.0 - 1.0, nc = texture(nor, c).xyz * 2.0 - 1.0;
		vec3 lean = vec3(0.0, na.y, na.x) * w.x + vec3(nb.x, 0.0, nb.y) * w.y + vec3(nc.x, nc.y, 0.0) * w.z;
		vec3 t = normalize(cross(vec3(0.31, 0.27, 0.91), n)), s = cross(n, t);
		bump = vec3(dot(lean, t), dot(lean, s), 1.0);
	}
	bump.xy *= depth;
	NORMAL = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z);
	float grey = dot(color, vec3(.33));
	ALBEDO = mix(color, vec3(grey), flatten) * tint * COLOR.r;
	ROUGHNESS = clamp(r * 1.25 + .12, .62, 1.0);
	SPECULAR = .18;
}
