extends Node3D
## An off-axis frustum looks through the mirror from the reflected eye. Its near
## plane sits at the glass so the masonry behind the glass cannot enter the view.
const SIZE := Vector2(1.82,1.08)
const MIRROR_LAYER := 1 << 14
var buffer: SubViewport
var reflection: Camera3D
var elapsed := 1.0
var last_eye := Vector3.INF


func _ready() -> void:
	buffer = SubViewport.new()
	buffer.name = "Silver"
	buffer.size = Vector2i(486,288)
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	buffer.world_3d = get_world_3d()
	buffer.audio_listener_enable_3d = false
	add_child(buffer)
	reflection = Camera3D.new()
	reflection.cull_mask &= ~MIRROR_LAYER
	reflection.keep_aspect = Camera3D.KEEP_HEIGHT
	buffer.add_child(reflection)
	var silver := ShaderMaterial.new()
	silver.shader = preload("res://locations/casa_de_la_garza/scripts/silver.gdshader")
	silver.set_shader_parameter("reflection",buffer.get_texture())
	var pane := MeshInstance3D.new()
	var surface := QuadMesh.new()
	surface.size = SIZE
	pane.mesh = surface
	pane.material_override = silver
	pane.layers = MIRROR_LAYER
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.08:
		return
	elapsed = 0.0
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var eye := to_local(camera.global_position)
	if eye.z < 0.17 or eye.z > 8.3 or absf(eye.x)>5.2 or absf(eye.y)>3.1:
		return
	if not camera.is_position_in_frustum(global_position) and eye.z > 1.0:
		return
	# The fixed frustum axes coincide with the glass. Camera head rotations at
	# the same eye position therefore need no new texture.
	if eye.is_equal_approx(last_eye):
		return
	last_eye = eye
	var mirrored_eye := to_global(Vector3(eye.x,eye.y,-eye.z))
	var normal := global_basis.z.normalized()
	reflection.look_at_from_position(mirrored_eye,mirrored_eye+normal,global_basis.y.normalized())
	var near_clip := eye.z+0.035
	var scale_at_near := near_clip/eye.z
	var center := reflection.to_local(global_position)
	reflection.set_frustum(SIZE.y*scale_at_near,Vector2(center.x,center.y)*scale_at_near,near_clip,100.0)
	buffer.render_target_update_mode = SubViewport.UPDATE_ONCE
