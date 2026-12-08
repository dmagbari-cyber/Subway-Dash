extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame

	_check(is_equal_approx(game.START_SPEED, 16.0), "The opening pace should start at 16")
	game.speed = game.START_SPEED
	game.speed_elapsed = 0.0
	game._advance_speed_clock(14.9)
	_check(is_equal_approx(game.speed, 16.0), "Speed should remain unchanged before fifteen seconds")
	game._advance_speed_clock(0.1)
	_check(is_equal_approx(game.speed, 16.5), "Speed should increase by one half after fifteen seconds")
	game._advance_speed_clock(30.0)
	_check(is_equal_approx(game.speed, 17.5), "Speed should continue increasing gradually every fifteen seconds")
	_check(game.FALL_GRAVITY_MULTIPLIER <= 2.5, "Downward falls should stay gentle after a missed ramp")
	_check(game.SECOND_TRAIN_CHANCE < 0.2, "Multiple trains in one segment should remain uncommon")
	_test_challenge_rows(game, 25.0, 2)
	_test_challenge_rows(game, 27.0, 3)
	_test_challenge_rows(game, 29.0, 4)
	_test_tree_and_gate_rules(game)
	_test_ramp_clearance(game)
	_test_barrier_escape_logic(game)
	_check(not game.music_player.playing, "Background music should be silent on the title and game-over screens")
	_check(game.coin_sound_player.stream != null, "Coin pickups should have a sound effect")
	game._on_play_pressed()
	_check(game.running and game.music_player.playing, "Background music should play during an active run")
	game._finish_run("test")
	_check(not game.music_player.playing, "Background music should stop when the run ends")

	if failures.is_empty():
		print("Speed scaling, fair high-speed routes, and barrier escape checks passed")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_challenge_rows(game: Node, test_speed: float, expected_rows: int) -> void:
	var segment := Node3D.new()
	segment.position.z = -400.0 - test_speed
	game.world_root.add_child(segment)
	game.rng.seed = int(test_speed * 100.0)
	game._add_high_speed_challenge(segment, test_speed)

	var hazards: Array[Area3D] = []
	for candidate in segment.find_children("*", "Area3D", true, false):
		if candidate.is_in_group("tree_obstacles") or candidate.is_in_group("slide_gates"):
			hazards.append(candidate as Area3D)
	_check(hazards.size() == expected_rows * 2, "Each challenge row must block exactly two lanes")

	var row_counts: Dictionary = {}
	var row_tree_counts: Dictionary = {}
	var row_gate_counts: Dictionary = {}
	var row_lane_sets: Dictionary = {}
	for hazard in hazards:
		var row_key := str(hazard.position.z)
		row_counts[row_key] = int(row_counts.get(row_key, 0)) + 1
		if hazard.is_in_group("tree_obstacles"):
			row_tree_counts[row_key] = int(row_tree_counts.get(row_key, 0)) + 1
		else:
			row_gate_counts[row_key] = int(row_gate_counts.get(row_key, 0)) + 1
		var lane_index := int(round((hazard.position.x + 2.6) / 2.6))
		var lanes: Dictionary = row_lane_sets.get(row_key, {})
		lanes[lane_index] = true
		row_lane_sets[row_key] = lanes
	_check(row_counts.size() == expected_rows, "High-speed patterns must contain the expected number of rows")
	for row_key in row_counts:
		_check(int(row_counts[row_key]) == 2, "Every high-speed row must leave one lane open")
		_check(int(row_tree_counts.get(row_key, 0)) == 1, "Every high-speed row must contain one solid tree")
		_check(int(row_gate_counts.get(row_key, 0)) == 1, "Every high-speed row must contain one slide-under gate")
	var distinct_safe_lanes: Dictionary = {}
	for lanes in row_lane_sets.values():
		for lane_index in range(3):
			if not lanes.has(lane_index):
				distinct_safe_lanes[lane_index] = true
	_check(distinct_safe_lanes.size() > 1, "The open lane must change across a challenge sequence")


func _test_tree_and_gate_rules(game: Node) -> void:
	var segment := Node3D.new()
	game.world_root.add_child(segment)
	game._add_tree_obstacle(segment, 0, -20.0)
	game._add_overhead(segment, 1, -20.0)
	var tree := segment.find_child("TreeObstacle", true, false) as Area3D
	var gate := segment.find_child("SlideGate", true, false) as Area3D
	var tree_shape_nodes: Array = tree.find_children("*", "CollisionShape3D", true, false)
	var gate_shape_nodes: Array = gate.find_children("*", "CollisionShape3D", true, false)
	var tree_shape_node := tree_shape_nodes[0] as CollisionShape3D
	var gate_shape_node := gate_shape_nodes[0] as CollisionShape3D
	var tree_shape := tree_shape_node.shape as BoxShape3D
	var gate_shape := gate_shape_node.shape as BoxShape3D
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var maximum_jump_height: float = gravity * game.JUMP_AIRTIME * game.JUMP_AIRTIME / 8.0
	var tree_top := tree_shape_node.position.y + tree_shape.size.y * 0.5
	var gate_bottom := gate_shape_node.position.y - gate_shape.size.y * 0.5
	var gate_top := gate_shape_node.position.y + gate_shape.size.y * 0.5
	_check(tree_top > maximum_jump_height, "Trees must be too tall to jump over")
	_check(gate_bottom > 1.0, "The gate must leave clearance for a slide")
	_check(gate_top > maximum_jump_height, "The gate must not be jumpable")


func _test_ramp_clearance(game: Node) -> void:
	var segment := Node3D.new()
	segment.position.z = -400.0
	game.world_root.add_child(segment)
	game._add_train(segment, 1, -20.0)
	var gate_z := -9.25
	_check(game._is_on_train_ramp(segment, 1, gate_z), "The train ramp footprint should be detected in its lane")
	game._add_overhead(segment, 1, gate_z)
	_check(segment.find_child("SlideGate", true, false) == null, "Slide gates must not spawn over a train ramp")


func _test_barrier_escape_logic(game: Node) -> void:
	var segment := Node3D.new()
	segment.position.z = -300.0
	game.world_root.add_child(segment)
	game._add_barrier(segment, 1, -20.0)
	var barrier := segment.find_child("JumpBarrier", true, false) as Area3D
	var barrier_shape_node := barrier.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var barrier_shape := barrier_shape_node.shape as BoxShape3D
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var maximum_jump_height: float = gravity * game.JUMP_AIRTIME * game.JUMP_AIRTIME / 8.0
	var barrier_top := barrier_shape_node.position.y + barrier_shape.size.y * 0.5
	_check(barrier_top > 1.0, "The low barrier must block a standing or sliding runner")
	_check(maximum_jump_height > barrier_top, "The low barrier must be clearable with a jump")
	barrier.monitoring = false
	game.pending_barriers[barrier] = false
	game.player.position = Vector3(2.6, 0.0, -6.0)
	game.running = true
	game.game_over = false
	game._resolve_pending_barriers()
	_check(not game.game_over, "Moving out of a barrier lane before passing it must not cause a delayed death")

	var passed_segment := Node3D.new()
	game.world_root.add_child(passed_segment)
	game._add_barrier(passed_segment, 1, 0.0)
	var passed_barrier := passed_segment.find_child("JumpBarrier", true, false) as Area3D
	passed_barrier.monitoring = false
	game.pending_barriers[passed_barrier] = false
	game.player.position = Vector3(0.0, 0.0, -6.0)
	game._resolve_pending_barriers()
	_check(game.game_over, "Failing to clear a barrier while passing through its lane must still end the run")
	_check(game.death_reason.to_lower().contains("barrier"), "The run-over message must identify the hazard that caused the death")

	var cleared_segment := Node3D.new()
	game.world_root.add_child(cleared_segment)
	game._add_barrier(cleared_segment, 1, 0.0)
	var cleared_barrier := cleared_segment.find_child("JumpBarrier", true, false) as Area3D
	cleared_barrier.monitoring = false
	game.pending_barriers[cleared_barrier] = false
	game.player.position = Vector3(0.0, 1.4, -6.0)
	game.game_over = false
	game._resolve_pending_barriers()
	_check(not game.game_over, "Jumping over a barrier must clear its pending hit")
	_check(not game.pending_barriers.has(cleared_barrier), "A cleared, passed barrier must leave no pending hit")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
