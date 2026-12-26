extends RefCounted

const MINUTES_PER_DAY := 24 * 60
const DAY_MINUTES := 16 * 60
const EVENING_MINUTES := 19 * 60 + 30
const AFTERNOON := preload("res://scripts/world/surface_materials.gd").SUN


static func format_time(minutes: int) -> String:
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


static func sun_direction(minutes: int) -> Vector3:
	# Tilt the east-west arc through the south-western 16:00 sun. The same vector
	# drives the visible disc, highlights in the sky and shadows on the ground.
	var axis := Vector3(0, -AFTERNOON.z, AFTERNOON.y).normalized()
	var angle := TAU * (minutes - DAY_MINUTES) / MINUTES_PER_DAY
	return AFTERNOON.normalized().rotated(axis, angle)


static func twilight(minutes: int) -> float:
	return 1.0 - smoothstep(-.125, .22, sun_direction(minutes).y)


static func is_evening(minutes: int) -> bool:
	return twilight(minutes) >= .5


static func apply(minutes: int, environment: Environment, light: DirectionalLight3D, forward_plus: bool) -> void:
	var sun := sun_direction(minutes)
	var dusk := twilight(minutes)
	var night := smoothstep(.13, .76, -sun.y)
	var noon := smoothstep(.52, .76, sun.y)
	var low_sun := 1.0 - smoothstep(.23, .66, sun.y)
	# A brief band of clear, warm light on the facades before the sun
	# enters the marine layer. Use solar height on both sides of noon.
	var golden := (1.0 - smoothstep(.285, .56, sun.y)) * (1.0 - smoothstep(.23, .66, dusk))
	RenderingServer.global_shader_parameter_set("city_twilight", dusk)
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("sun_vector", sun)
	sky.set_shader_parameter("twilight", dusk)
	sky.set_shader_parameter("night", night)
	# Keep the shaded side of an arcade blue even as the sun warms the horizon.
	# The paved squares and pale roofs face the midday sun. Back off the
	# exposure there, then restore it for light grazing the shop fronts.
	var sky_fill := (.52 if forward_plus else .40) + .008 * low_sun - .026 * noon
	var shade := 1.0 - (.122 if forward_plus else .073) * golden
	var daylight := (1.82 if forward_plus else .66) * (1.0 + .77 * low_sun - .10 * noon)
	var exposure := (.87 if forward_plus else .82) + .066 * low_sun - .079 * noon
	environment.ambient_light_color = Color("#cfdfff").lerp(Color("#abbde4"), dusk).lerp(Color("#efddcf"), .19 * golden)
	environment.ambient_light_sky_contribution = lerpf(.45 + .07 * low_sun, .32, dusk) + .017 * golden
	environment.ambient_light_energy = lerpf(sky_fill, .32, dusk) * shade - .07 * night
	environment.tonemap_exposure = lerpf(exposure, .98, dusk) * (1.0 + .026 * golden)
	environment.adjustment_contrast = lerpf(1.07, 1.055, dusk) + .029 * golden
	environment.adjustment_saturation = lerpf(1.102 - .038 * noon, 1.056, dusk) + .008 * golden
	environment.glow_intensity = lerpf(.27 + .17 * low_sun, .54, dusk) + .045 * golden
	environment.glow_hdr_threshold = lerpf(1.57 - .40 * low_sun, .85, dusk) - .155 * golden
	# About one percent extinction per city block. Only geometry picks up
	# this tint. The sky and its environment reflections already have a
	# marine horizon, and adding a second layer would erase the sunset.
	environment.fog_enabled = true
	environment.fog_density = .000091 * (1.0 - .24 * golden)
	environment.fog_sky_affect = 0.0
	environment.fog_sun_scatter = lerpf(.11, .0, dusk)
	environment.fog_aerial_perspective = .08
	var sea_air := Color("#98baf3").lerp(Color("#efcaab"), .30 * low_sun)
	environment.fog_light_color = sea_air.lerp(Color("#5b6981"), dusk)
	environment.fog_light_energy = lerpf(.52, .19, dusk) - .125 * night
	# Below the horizon the directional light becomes a soft cool fill from above.
	var source := Vector3(sun.x, absf(sun.y), sun.z)
	light.look_at_from_position(source * 120.0, Vector3.ZERO)
	var warm := Color("#ffad5c").lerp(Color("#ffdfae"), smoothstep(.09, .57, sun.y))
	warm = warm.lerp(Color("#ffa344"), .36 * golden)
	light.light_color = warm.lerp(Color("#ffefdb"), noon).lerp(Color("#9cb1e4"), dusk)
	var moonlight := (.13 if forward_plus else .105) * (1.0 - .38 * night)
	# Direct light stays strong on vertical surfaces until the sun enters
	# the marine layer. Horizontal surfaces already lose light by incidence.
	light.light_energy = lerpf(moonlight, daylight, smoothstep(.0, .28, sun.y)) * (1.0 + .124 * golden)
	# Keep lacquer and glass readable when the sun is nearly parallel to a street.
	var sheen := .80 + .15 * low_sun if forward_plus else .48
	light.light_specular = lerpf(sheen, .14, dusk) * (1.0 - .08 * golden)
	light.shadow_opacity = smoothstep(.05, .16, sun.y)
	light.shadow_enabled = dusk < .5
