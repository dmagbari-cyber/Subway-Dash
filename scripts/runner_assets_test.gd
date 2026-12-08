extends SceneTree

const ASSET_PATHS := [
	"res://assets/community/sam_runner.glb",
	"res://assets/community/train.glb",
	"res://assets/community/hurdle.glb",
	"res://assets/community/slide_gate.glb",
]

func _initialize() -> void:
	for path in ASSET_PATHS:
		var scene := load(path) as PackedScene
		assert(scene != null, "Community model failed to import: %s" % path)
		var instance := scene.instantiate()
		root.add_child(instance)
		assert(not instance.find_children("*", "MeshInstance3D", true, false).is_empty(), "Community model has no visible meshes: %s" % path)
		if path == "res://assets/community/sam_runner.glb":
			var animation_nodes := instance.find_children("*", "AnimationPlayer", true, false)
			assert(not animation_nodes.is_empty(), "Animated runner is missing its AnimationPlayer")
			var animation_player := animation_nodes[0] as AnimationPlayer
			assert(animation_player.has_animation("Run"), "Runner is missing its run animation")
			animation_player.play("Run")
			await process_frame
			assert(animation_player.is_playing(), "Animated runner failed to play its run animation")
		await process_frame
		var combined_bounds := _combined_aabb(instance)
		if path == "res://assets/community/sam_runner.glb":
			assert(combined_bounds.size.y >= 1.7 and combined_bounds.size.y <= 2.1, "Runner is not at expected human scale: %s" % combined_bounds.size)
		print("MODEL ", path, " root=", instance.name)
		print("  COMBINED ", combined_bounds)
		_inspect(instance)
		instance.queue_free()
	await process_frame
	quit(0)

func _inspect(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		print("  MESH ", node.name, " scale=", mesh_instance.scale, " aabb=", mesh_instance.get_aabb(), " world_aabb=", mesh_instance.global_transform * mesh_instance.get_aabb())
	if node is AnimationPlayer:
		print("  ANIMATIONS ", (node as AnimationPlayer).get_animation_list())
	for child in node.get_children():
		_inspect(child)

func _combined_aabb(model: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	for candidate in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		var transform_to_root := mesh_instance.transform
		var ancestor := mesh_instance.get_parent() as Node3D
		while ancestor != null and ancestor != model:
			transform_to_root = ancestor.transform * transform_to_root
			ancestor = ancestor.get_parent() as Node3D
		var mesh_bounds := transform_to_root * mesh_instance.get_aabb()
		if first:
			combined = mesh_bounds
			first = false
		else:
			combined = combined.merge(mesh_bounds)
	return combined
