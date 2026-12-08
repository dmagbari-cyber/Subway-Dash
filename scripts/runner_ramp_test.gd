extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame

	var segment := Node3D.new()
	segment.position.z = -100.0
	game.world_root.add_child(segment)
	game._add_train(segment, 0, -10.0)
	var generated_train := segment.find_child("BoardableTrain", false, false) as Area3D
	var generated_ramp := segment.find_child("TrainBoardingRamp", true, false) as StaticBody3D
	_check(generated_train != null and bool(generated_train.get_meta("boardable")), "Generated trains must be boardable")
	_check(generated_ramp != null and generated_ramp.is_in_group("train_ramps"), "Every generated train must have a boarding ramp")

	var overlap_segment := Node3D.new()
	overlap_segment.position.z = -300.0
	game.world_root.add_child(overlap_segment)
	game._add_tree_obstacle(overlap_segment, 1, 0.0)
	game._add_overhead(overlap_segment, 1, 0.0)
	game._add_jump_gate(overlap_segment, 1, 0.0)
	var overlapping_tree := overlap_segment.find_child("TreeObstacle", false, false)
	var overlapping_slide_gate := overlap_segment.find_child("SlideGate", false, false)
	var overlapping_jump_gate := overlap_segment.find_child("JumpGate", false, false)
	_check(overlapping_jump_gate != null and overlapping_jump_gate.is_in_group("jump_barriers"), "Jump gates must use the jump-clearance collision handling")
	game._add_train_ramp(overlap_segment, 1, -10.0)
	_check(overlapping_tree.is_queued_for_deletion(), "A ramp must remove trees already spawned in its footprint")
	_check(overlapping_slide_gate.is_queued_for_deletion(), "A ramp must remove slide gates already spawned in its footprint")
	_check(overlapping_jump_gate.is_queued_for_deletion(), "A ramp must remove jump gates already spawned in its footprint")
	var obstacle_count_before := overlap_segment.get_child_count()
	game._add_tree_obstacle(overlap_segment, 1, 0.0)
	game._add_overhead(overlap_segment, 1, 0.0)
	game._add_jump_gate(overlap_segment, 1, 0.0)
	_check(overlap_segment.get_child_count() == obstacle_count_before, "New trees and gates must not spawn inside a ramp footprint")

	var expected_train_z: float = -150.0
	game._add_train_ramp(segment, 1, -50.0)
	var test_ramp: StaticBody3D
	for existing_ramp in get_nodes_in_group("train_ramps"):
		if is_equal_approx(float(existing_ramp.get_meta("train_z")), expected_train_z):
			test_ramp = existing_ramp as StaticBody3D
		else:
			existing_ramp.remove_from_group("train_ramps")
	test_ramp.collision_layer = 2
	for area in game.world_root.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	var expected_top_z: float = expected_train_z + game.TRAIN_HALF_LENGTH
	var expected_bottom_z: float = expected_top_z + game.TRAIN_RAMP_LENGTH
	game.player.position = Vector3(0.0, 0.0, expected_bottom_z + 0.2)
	game.player.collision_layer = 1
	game.player.collision_mask = 2
	game.running = true
	game.start_grace_time = 0.0
	var ramp_height: float = game._get_ramp_height()
	game.player.position.y = ramp_height
	_check(is_equal_approx(game.player.position.z, expected_bottom_z + 0.2), "Ramp entry must not teleport the runner backward to its lower end")
	_check(is_equal_approx(ramp_height, game.RAMP_BASE_HEIGHT), "The runner must start at the ramp base, not on the train roof")
	_check(game.riding_ramp and not game.riding_train, "Ramp contact must start an automatic ramp ride, not a train ride")
	game._physics_process(0.05)
	_check(game.player.position.z < expected_bottom_z and game.player.position.z > expected_top_z, "The runner must start moving uphill after landing on the ramp")
	_check(game.player.position.y < game.TRAIN_DECK_HEIGHT, "Ramp contact must not teleport the runner onto the train roof")

	for i in range(2):
		game._physics_process(0.05)
	_check(game.player.position.y > game.RAMP_BASE_HEIGHT and game.player.position.y < game.TRAIN_DECK_HEIGHT, "The runner must rise along the ramp")

	var ramp_train := Area3D.new()
	ramp_train.position.z = expected_train_z
	ramp_train.collision_layer = 0
	ramp_train.collision_mask = 1
	ramp_train.set_meta("boardable", true)
	var ramp_train_shape_node := CollisionShape3D.new()
	var ramp_train_shape := BoxShape3D.new()
	ramp_train_shape.size = Vector3(2.35, 10.0, 20.0)
	ramp_train_shape_node.shape = ramp_train_shape
	ramp_train_shape_node.position.y = 1.55
	ramp_train.add_child(ramp_train_shape_node)
	game.world_root.add_child(ramp_train)
	game.running = true
	for frame in range(120):
		if game.player.position.z <= expected_top_z + 0.35:
			break
		await physics_frame
	game.running = false
	var overlaps_ramp_train := ramp_train.overlaps_body(game.player)
	game.running = true
	_check(overlaps_ramp_train, "The ramp approach must physically overlap its train")
	game._on_train_hit(game.player, ramp_train)
	_check(not game.game_over and game.riding_ramp, "Touching the train while ascending its ramp must not cause a random loss or skip the ramp")

	for i in range(25):
		if game.riding_train:
			break
		game._physics_process(0.05)
	_check(game.riding_train and not game.riding_ramp, "The runner must automatically board the train after ascending to its roof")
	_check(game.player.position.y >= game.TRAIN_DECK_HEIGHT, "The runner must be at roof height after completing the ramp")

	var adjacent_train := Area3D.new()
	adjacent_train.position = Vector3(2.6, 0.0, game.player.position.z)
	adjacent_train.collision_layer = 0
	adjacent_train.collision_mask = 1
	adjacent_train.set_meta("boardable", false)
	var adjacent_train_shape_node := CollisionShape3D.new()
	var adjacent_train_shape := BoxShape3D.new()
	adjacent_train_shape.size = Vector3(2.35, 3.1, game.TRAIN_HALF_LENGTH * 2.0)
	adjacent_train_shape_node.shape = adjacent_train_shape
	adjacent_train_shape_node.position.y = 1.55
	adjacent_train.add_child(adjacent_train_shape_node)
	game.world_root.add_child(adjacent_train)
	game.lane = 2
	game.player.position.x = 2.6
	game.running = false
	await physics_frame
	await physics_frame
	var overlaps_adjacent_train := adjacent_train.overlaps_body(game.player)
	game.running = true
	_check(overlaps_adjacent_train, "The adjacent train contact must be a real overlap")
	game._on_train_hit(game.player, adjacent_train)
	_check(game.riding_train and not game.game_over, "Switching onto an adjacent train must not cause a loss")

	if failures.is_empty():
		print("Ramp entry, automatic ascent, train handoff, and collision safety checks passed")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
