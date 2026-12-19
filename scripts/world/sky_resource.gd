extends RefCounted

## GLES3 finishes allocating the radiance textures on the first draw.
## Even a scene closed during setup needs its Sky to survive that draw.
static func create() -> Sky:
	var sky := Sky.new()
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_keep_until_drawn(sky)
	return sky


## The suspended call retains only the resource. Scene teardown stays synchronous.
static func _keep_until_drawn(_sky: Sky) -> void:
	await RenderingServer.frame_post_draw
