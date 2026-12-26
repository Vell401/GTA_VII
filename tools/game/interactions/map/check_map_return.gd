extends SceneTree

## Replace the editor plan before its first draw. Also exercise the live
## district leaving the tree during a trip and coming back unchanged.
const Document := preload("res://tools/city_editor/document.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
var checks := 0
var errors: Array[String] = []


## Deferred argument conversion fails before the callback can run. Capture
## the engine error too, since it does not affect the process exit code.
class QueueErrors extends Logger:
	var messages: Array[String] = []

	func _log_error(_function: String, file: String, _line: int, code: String, rationale: String,
			_notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		if file.ends_with("message_queue.cpp"):
			messages.append(code + " " + rationale)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _shop(plan: Document, host: Lighting) -> Node3D:
	var index := plan.add_object("paper_nautilus", Vector3.ZERO)
	var shop := plan.node_for("object", index)
	if DisplayServer.get_name() == "headless" and "_windows" in host:
		# The dummy renderer skips the facade registration normally made
		# by the catalog. Use the same entry callback when available.
		var script: Script = host.get("_windows").get_script()
		var on_entry := Callable(script, &"_entered").bind(shop)
		shop.tree_entered.connect(on_entry)
		on_entry.call()
	return shop


func _run() -> void:
	var log := QueueErrors.new()
	OS.add_logger(log)
	var host := Lighting.new()
	root.add_child(host)
	host.set_evening(true)
	var stage := Node3D.new()
	root.add_child(stage)
	var plan := Document.new()
	_check(plan.bind_stage(stage) == OK, "Bind the editable preview")
	var original := _shop(plan, host)
	_check(plan.new_empty() == OK and not is_instance_valid(original), "Replace the plan on the first frame")
	await process_frame
	var shop := _shop(plan, host)
	root.remove_child(stage)
	await process_frame
	_check(not shop.is_inside_tree() and not shop.has_node("OccupiedWindows"),
			"An inactive district stays unloaded")
	root.add_child(stage)
	await process_frame
	_check(shop.is_inside_tree() and plan.node_for("object", 0) == shop, "The same storefront returns")
	var lit := shop.get_node_or_null("OccupiedWindows")
	if "_windows" in host:
		_check(lit and lit.is_visible_in_tree() and lit.get_child_count() == 1, "Restore the lit facade once")
	root.remove_child(stage)
	root.add_child(stage)
	await process_frame
	_check(shop.is_inside_tree() and shop.get_node_or_null("OccupiedWindows") == lit,
			"A second trip reuses the storefront")
	plan.bind_stage(null)
	stage.free()
	host.free()
	OS.remove_logger(log)
	_check(log.messages.is_empty(), "No deferred call errors " + str(log.messages))
	print("MAP_RETURN_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
