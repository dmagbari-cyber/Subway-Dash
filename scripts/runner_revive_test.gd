extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame

	_check(game.overlay.visible and game.quit_button.visible, "The opening menu should show the redesigned title and exit option")
	_check(not game.revive_button.visible, "The revive option should only appear after a crash")
	game._on_play_pressed()
	game.coins = 99
	game._finish_run("test crash")
	_check(game.revive_button.visible and game.revive_button.disabled, "A revive must be locked below 100 coins")
	_check(game.revive_button.text.contains("99 / 100"), "The locked revive should show coin progress")

	game._on_play_pressed()
	_check(game.coins == 99, "Unspent coins should carry into a fresh run")
	game.coins += 25
	game.distance = 120.0
	game._finish_run("test crash")
	_check(not game.revive_button.disabled, "A runner with 100 coins should be able to revive")
	var nearby_hazards := _add_revive_test_hazards(game)
	game._on_revive_pressed()
	_check(game.running and not game.game_over, "Revive should continue the existing run")
	_check(game.coins == 24, "Revive should deduct 100 coins from the balance")
	_check(is_equal_approx(game.distance, 120.0), "Revive should continue at the same run distance")
	_check(is_equal_approx(Engine.time_scale, game.REVIVE_SLOWMO_SCALE), "Revive should start slow motion")
	_check(is_equal_approx(game.start_grace_time, 0.0), "Revive should not grant invincibility")
	await process_frame
	for hazard_name in ["train", "tree", "barrier", "gate", "ramp"]:
		_check(not is_instance_valid(nearby_hazards[hazard_name]), "Nearby %s should be removed on revive" % hazard_name)
	_check(is_instance_valid(nearby_hazards["far_tree"]), "Hazards beyond the cleared stretch should remain dangerous")
	nearby_hazards["nearby_parent"].queue_free()
	nearby_hazards["far_parent"].queue_free()
	await process_frame
	game._process(4.5)
	_check(is_equal_approx(Engine.time_scale, 1.0), "Slow motion should return to normal after ten real seconds")
	_check(is_equal_approx(game.start_grace_time, 0.0), "Revive should remain vulnerable after the clear")

	game._finish_run("second test crash")
	_check(game.revive_button.disabled and game.revive_button.text == "REVIVE USED THIS RUN", "Only one revive should be available per run")
	game._on_play_pressed()
	_check(game.coins == 0 and not game.revived_this_run, "Restart should clear coins and restore the revive for the new run")

	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("Menu, paid revive, hazard clearing, no invincibility, slow-motion timing, and restart checks passed")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _add_revive_test_hazards(game: Node) -> Dictionary:
	var nearby := Node3D.new()
	nearby.position.z = -80.0
	game.world_root.add_child(nearby)
	game._add_train(nearby, 0, 0.0)
	game._add_tree_obstacle(nearby, 2, -8.0)
	game._add_barrier(nearby, 1, -12.0)
	game._add_overhead(nearby, 1, -16.0)

	var far := Node3D.new()
	var clear_distance: float = game.speed * game.REVIVE_SLOWMO_SCALE * game.REVIVE_SLOWMO_SECONDS + game.TRAIN_HALF_LENGTH + 1.0
	far.position.z = game.player.global_position.z - clear_distance - 20.0
	game.world_root.add_child(far)
	game._add_tree_obstacle(far, 2, 0.0)
	return {
		"nearby_parent": nearby,
		"far_parent": far,
		"train": nearby.get_node("BoardableTrain"),
		"tree": nearby.get_node("TreeObstacle"),
		"barrier": nearby.get_node("JumpBarrier"),
		"gate": nearby.get_node("SlideGate"),
		"ramp": nearby.get_node("TrainBoardingRamp"),
		"far_tree": far.get_node("TreeObstacle"),
	}


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
