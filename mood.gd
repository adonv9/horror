extends RefCounted
# Light, haze and colour matched to the Blender pictures. The simple renderer
# cannot draw most of this and keeps the plainer settings it already had.

static func full() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


static func air(sky: Environment, indoors: bool) -> void:
	if not full():
		return
	sky.tonemap_mode = Environment.TONE_MAPPER_AGX
	sky.ssr_enabled = false
	sky.ssr_max_steps = 64
	sky.ssr_fade_in = .1
	sky.ssr_fade_out = 1.2
	sky.ssao_enabled = true
	sky.ssao_radius = 1.1
	sky.ssao_intensity = 3.2
	sky.ssao_power = 1.6
	sky.ssil_enabled = true
	sky.ssil_radius = 4.0
	sky.ssil_intensity = 1.1
	sky.glow_enabled = true
	sky.glow_intensity = .55
	sky.glow_bloom = .04
	sky.glow_hdr_threshold = .9
	sky.volumetric_fog_enabled = true
	sky.volumetric_fog_density = .022 if indoors else .014
	sky.volumetric_fog_albedo = Color(.80, .86, .84)
	sky.volumetric_fog_ambient_inject = .12
	sky.volumetric_fog_length = 40
	sky.volumetric_fog_sky_affect = .3
	sky.fog_density *= .45
	sky.adjustment_enabled = true
	sky.adjustment_contrast = 1.16
	sky.adjustment_saturation = .88
	sky.ambient_light_energy *= .42


# A lamp with a real pool of light under it and shadows around it.
static func lamp(light: OmniLight3D, power: float, shadows := true) -> void:
	if not full():
		return
	light.light_energy *= power
	light.omni_range *= 1.45
	light.omni_attenuation = 1.35
	light.light_size = .06
	light.light_specular = .16
	light.shadow_enabled = shadows
	light.shadow_bias = .06
	light.shadow_normal_bias = 1.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26
	light.distance_fade_shadow = 15
	light.distance_fade_length = 6
