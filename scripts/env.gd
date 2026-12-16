extends Node
## Sky3D day/night + cinematic environment (GI, reflections, fog, grading).

var sky: Sky3D
var env: Environment
var quality = 2   # 0 low, 1 medium, 2 high

func setup(parent: Node, start_hour: float) -> void:
	sky = Sky3D.new(); sky.name = "Sky3D"
	parent.add_child(sky)
	sky.current_time = start_hour
	sky.minutes_per_day = 96.0
	sky.update_interval = 3.0   # sun steps every 3 s instead of every frame (moving sun = crawling shadow lines + sky re-render cost)
	sky.tod.latitude = deg_to_rad(29.65); sky.tod.longitude = deg_to_rad(-82.32); sky.tod.utc = -5.0
	sky.tod.month = 6; sky.tod.day = 15
	sky.sun_energy = 1.25
	sky.cloud_intensity = 0.7
	sky.sun.shadow_enabled = true
	sky.sun.directional_shadow_max_distance = 200.0
	sky.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sky.sun.shadow_blur = 1.0; sky.sun.shadow_normal_bias = 1.4; sky.sun.shadow_bias = 0.04
	sky.sun.directional_shadow_blend_splits = true
	sky.moon.shadow_enabled = false
	env = sky.environment
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true; env.ssao_radius = 1.6; env.ssao_intensity = 2.2; env.ssao_power = 1.6
	env.ssil_enabled = true; env.ssil_radius = 4.0; env.ssil_intensity = 0.8
	env.ssr_enabled = true; env.ssr_max_steps = 48; env.ssr_fade_in = 0.15; env.ssr_fade_out = 2.0; env.ssr_depth_tolerance = 0.4
	env.sdfgi_enabled = true; env.sdfgi_use_occlusion = true; env.sdfgi_cascades = 4; env.sdfgi_min_cell_size = 0.4; env.sdfgi_energy = 0.9; env.sdfgi_bounce_feedback = 0.4
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_strength = 0.9; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(1, 1.0); env.set_glow_level(2, 0.8); env.set_glow_level(3, 0.6); env.set_glow_level(4, 0.4); env.set_glow_level(5, 0.3)
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.0016; env.volumetric_fog_albedo = Color(0.92, 0.88, 0.82); env.volumetric_fog_anisotropy = 0.6; env.volumetric_fog_length = 260.0; env.volumetric_fog_sky_affect = 0.15
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = 1.12; env.adjustment_brightness = 1.0
	cam_attr = CameraAttributesPractical.new(); cam_attr.dof_blur_far_distance = 650.0; cam_attr.dof_blur_far_transition = 400.0; cam_attr.dof_blur_amount = 0.05
	sky.camera_attributes = cam_attr
	apply_quality(quality)

var cam_attr: CameraAttributesPractical
const QNAMES = ["LOW", "MEDIUM", "HIGH", "ULTRA"]
func apply_quality(q: int) -> void:
	# 0 low · 1 medium · 2 high · 3 ultra.  Render resolution is picked from the window's real pixel count,
	# so a Retina Mac doesn't try to shade 4+ million pixels per frame.
	quality = clampi(q, 0, 3)
	env.sdfgi_enabled = quality >= 3
	env.ssil_enabled = quality >= 3
	env.ssr_enabled = quality >= 2
	env.ssao_enabled = quality >= 1
	env.volumetric_fog_enabled = quality >= 2
	env.glow_enabled = true
	if cam_attr: cam_attr.dof_blur_far_enabled = quality >= 2
	sky.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sky.sun.directional_shadow_max_distance = [70.0, 130.0, 200.0, 280.0][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality])
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][quality], true, 0.5, 2, 50, 300)
	var vp = get_viewport()
	var px = float(vp.get_visible_rect().size.x * vp.get_visible_rect().size.y)
	var win = DisplayServer.window_get_size(); px = max(px, float(win.x * win.y))
	var target = [0.9e6, 1.6e6, 2.4e6, 8.0e6][quality]
	var sc = clampf(sqrt(target / max(px, 1.0)), 0.5, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc
	vp.fsr_sharpness = 0.35
	vp.use_taa = quality >= 3
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]   # kills shimmering on wires, lane lines and edges
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 1.0][quality]

func night_amount() -> float:
	var h = sky.current_time
	if h > 19.2 or h < 5.2: return 1.0
	if h > 17.8: return (h - 17.8) / 1.4
	if h < 6.6: return (6.6 - h) / 1.4
	return 0.0

func hour() -> float: return sky.current_time

var _amb_saved = 1.0
func enter_interior() -> void:
	env.volumetric_fog_enabled = false; env.sdfgi_enabled = false; env.ssil_enabled = false
	_amb_saved = env.ambient_light_energy; env.ambient_light_energy = 0.05
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
	sky.sun_enabled = false; sky.moon_enabled = false; sky.fog_enabled = false; sky.clouds_enabled = false
func exit_interior() -> void:
	env.background_mode = Environment.BG_SKY; env.ambient_light_energy = _amb_saved
	sky.sun_enabled = true; sky.moon_enabled = true; sky.fog_enabled = true; sky.clouds_enabled = true
	apply_quality(quality)
