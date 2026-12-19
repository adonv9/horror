shader_type spatial;
render_mode cull_disabled;
// Every scanned surface: projected in metres, then rain streaks, blotches,
// a filthy foot along the wall and standing water on the floor.
uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D clouds : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 gloss_mask = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 1.0;
uniform float fade = 1.0;
uniform float dirt = 1.0;
uniform float wet = 0.0;
uniform float bumps = 1.0;
uniform float metal = 0.0;
uniform float rough = 1.0;
uniform bool fixed_to_world = true;
uniform bool unwrapped = false;
varying vec3 spot;
varying vec3 facing;
varying vec3 own;
varying vec3 own_facing;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = VERTEX;
	own_facing = NORMAL;
}

float smear(float value, float low, float high) { return clamp((value - low) / (high - low), 0.0, 1.0); }

void fragment() {
	vec3 side = normalize(facing);
	vec3 p = fixed_to_world ? spot : own;
	vec3 n = fixed_to_world ? side : normalize(own_facing);
	vec3 a = abs(n);
	vec3 w = abs(side);
	vec2 uv;
	if (a.y >= a.x && a.y >= a.z) uv = p.xz;
	else if (a.x >= a.z) uv = vec2(p.z, -p.y);
	else uv = vec2(p.x, -p.y);
	vec3 px = dFdx(p), py = dFdy(p);
	vec2 dx, dy;
	if (a.y >= a.x && a.y >= a.z) { dx = px.xz; dy = py.xz; }
	else if (a.x >= a.z) { dx = vec2(px.z, -px.y); dy = vec2(py.z, -py.y); }
	else { dx = vec2(px.x, -px.y); dy = vec2(py.x, -py.y); }
	uv *= tiles; dx *= tiles; dy *= tiles;
	if (unwrapped) { uv = UV; dx = dFdx(UV); dy = dFdy(UV); }
	vec3 colour = textureGrad(albedo, uv, dx, dy).rgb;
	colour = mix(vec3(dot(colour, vec3(.3, .6, .1))), colour, fade) * tint;
	vec3 bump = textureGrad(relief, uv, dx, dy).rgb * 2.0 - 1.0;
	bump.z = sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)));
	float shine = dot(textureGrad(gloss, uv, dx, dy), gloss_mask) * rough;

	// Along the wall and up it, whichever way it faces.
	bool level = w.y >= w.x && w.y >= w.z;
	vec2 wall = level ? spot.xz : vec2(w.x >= w.z ? spot.z : spot.x, spot.y);
	float blotch = smear(texture(clouds, wall * .069).r, .38, .82);
	float streak = level ? 0.0 : smear(texture(clouds, wall * vec2(.39, .0275) + .31).g, .47, .84);
	float foot = smear(texture(clouds, wall * .162 + .57).b, .25, .80) * clamp((2.6 - spot.y) / 2.5, 0.0, 1.0) * (level ? .55 : 1.5);
	colour *= mix(vec3(1.0), vec3(.48, .49, .46), clamp(blotch * dirt, 0.0, 1.0));
	colour *= mix(vec3(1.0), vec3(.36, .36, .34), clamp(streak * dirt, 0.0, 1.0));
	colour *= mix(vec3(1.0), vec3(.36, .37, .34), clamp(foot * dirt, 0.0, 1.0));
	shine = mix(shine, .42, streak * .6 * dirt);

	float pool = wet * step(.9, side.y) * step(spot.y, .35) * smear(texture(clouds, spot.xz * vec2(.0775, .0375)).a, .46, .58);
	// The whole floor is damp, not only the puddles.
	float damp = wet * step(.9, side.y) * step(spot.y, .35);
	shine = mix(shine, shine * .50, damp);
	colour *= mix(1.0, .45, pool);
	shine = mix(shine, .07, pool);
	// Standing water picks up the pale end of the room at a low angle.
	float graze = pow(1.0 - clamp(dot(normalize(VIEW), normalize((VIEW_MATRIX * vec4(side, 0.0)).xyz)), 0.0, 1.0), 4.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	EMISSION = vec3(.050, .060, .062) * pool * graze;
#endif
	bump.xy *= bumps * mix(1.0, .05, pool);

	ALBEDO = colour;
	ROUGHNESS = clamp(shine, .05, 1.0);
	METALLIC = metal;
	SPECULAR = mix(mix(.35, .6, damp), .9, pool);
	if (unwrapped) {
		vec3 vx = dFdx(VERTEX), vy = dFdy(VERTEX);
		vec3 t = normalize(vx * dy.y - vy * dx.y + vec3(1e-7));
		float turn = sign(dx.x * dy.y - dy.x * dx.y);
		vec3 b = normalize(cross(NORMAL, t));
		NORMAL = normalize(NORMAL + (t * turn * bump.x + b * turn * bump.y) * .9);
	} else {
		vec3 push;
		if (a.y >= a.x && a.y >= a.z) push = vec3(bump.x, 0.0, -bump.y);
		else if (a.x >= a.z) push = vec3(0.0, bump.y, bump.x);
		else push = vec3(bump.x, bump.y, 0.0);
		if (!fixed_to_world) push = normalize(mat3(MODEL_MATRIX) * push + vec3(1e-7)) * length(push);
		vec3 turned = (VIEW_MATRIX * vec4(normalize(side + push), 0.0)).xyz;
		NORMAL = FRONT_FACING ? turned : -turned;
	}
}
