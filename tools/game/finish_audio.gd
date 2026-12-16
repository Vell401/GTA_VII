extends RefCounted

## In fixed-FPS tests the simulation can finish before the real-time dummy
## mixer releases the last stopped playback. Wait only after freeing the scene.
static func drain(tree: SceneTree) -> void:
	if AudioServer.get_driver_name() != "Dummy":
		return
	for block in 10:
		OS.delay_msec(12)
		await tree.process_frame
