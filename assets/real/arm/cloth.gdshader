shader_type spatial;
// The sleeves use knit textures. Bare hands use vertex shading.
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

void vertex() {
	spot = CUSTOM0.xyz;

	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(lens * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = 0.35;
}
void fragment() {
	if (use_uv) {
		vec2 at = UV * tiles;
		vec3 color = texture(diff, at).rgb;
		vec3 bump = texture(nor, at).xyz * 2.0 - 1.0;
		NORMAL = normalize((TANGENT * bump.x + BINORMAL * bump.y) * depth + NORMAL * bump.z);
		ALBEDO = mix(color, vec3(dot(color,vec3(.33))), flatten) * tint * COLOR.r;
		ROUGHNESS = clamp(texture(rough,at).r * 1.25 + .12,.62,1.);
		SPECULAR = .18;
	} else {
		// Bare skin uses the smooth mesh normals and a faint fingertip flush.
		float flush = smoothstep(.075,.145,-spot.z);
		ALBEDO = tint * mix(vec3(.92),vec3(.94,.86,.84),flush) * mix(.40,1.,COLOR.r);
		ROUGHNESS = .83;
		SPECULAR = .09;
	}
}
