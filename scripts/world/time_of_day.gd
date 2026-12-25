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
	RenderingServer.global_shader_parameter_set("city_twilight", dusk)
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("sun_vector", sun)
	sky.set_shader_parameter("twilight", dusk)
	sky.set_shader_parameter("night", night)
	# Keep the shaded side of an arcade blue even as the sun warms the horizon.
	var sky_fill := (.56 if forward_plus else .40) - .025 * low_sun
	var daylight := (1.98 if forward_plus else .69) * (1.0 + .53 * low_sun + .05 * noon)
	var exposure := .90 if forward_plus else .83
	environment.ambient_light_color = Color("#ceddfa").lerp(Color("#abbde4"), dusk)
	environment.ambient_light_sky_contribution = lerpf(.45, .32, dusk)
	environment.ambient_light_energy = lerpf(sky_fill, .32, dusk) - .07 * night
	environment.tonemap_exposure = lerpf(exposure, .98, dusk)
	environment.glow_intensity = lerpf(.28 + .095 * low_sun, .54, dusk)
	environment.glow_hdr_threshold = lerpf(1.50 - .31 * low_sun, .85, dusk)
	# Below the horizon the directional light becomes a soft cool fill from above.
	var source := Vector3(sun.x, absf(sun.y), sun.z)
	light.look_at_from_position(source * 120.0, Vector3.ZERO)
	var warm := Color("#ffa155").lerp(Color("#ffe2b5"), smoothstep(.04, .56, sun.y))
	light.light_color = warm.lerp(Color("#fff1da"), noon).lerp(Color("#9cb1e4"), dusk)
	var moonlight := (.13 if forward_plus else .105) * (1.0 - .38 * night)
	# Direct light stays strong on vertical surfaces until the sun enters
	# the marine layer. Horizontal surfaces already lose light by incidence.
	light.light_energy = lerpf(moonlight, daylight, smoothstep(.0, .28, sun.y))
	light.light_specular = lerpf(.73 if forward_plus else .48, .14, dusk)
	light.shadow_opacity = smoothstep(.05, .16, sun.y)
	light.shadow_enabled = dusk < .5
