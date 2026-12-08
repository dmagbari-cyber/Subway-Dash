extends SceneTree

func _initialize() -> void:
	call_deferred("_run_simulations")

func _run_simulations() -> void:
	for attempt in range(3):
		var game: Node = (load("res://main.tscn") as PackedScene).instantiate()
		root.add_child(game)
		await process_frame
		game._on_play_pressed()
		var jump_gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
		var jump_apex: float = pow(jump_gravity * game.JUMP_AIRTIME * 0.5, 2.0) / (2.0 * jump_gravity)
		assert(jump_apex > 1.35, "Jump height must still clear low barriers")
		assert(jump_apex < game.TRAIN_DECK_HEIGHT, "Jump height must stay below the train deck")
		assert(game.jump_button.visible, "The jump button must be visible during a run")
		game.jump_button.emit_signal("pressed")
		assert(game.jump_buffer_time > 0.0, "Tapping the jump button must queue a jump")
		game.riding_train = true
		var jump_off_event := InputEventKey.new()
		jump_off_event.physical_keycode = KEY_SPACE
		jump_off_event.pressed = true
		game._unhandled_input(jump_off_event)
		assert(not game.riding_train and game.train_jump_grace_time > 0.0, "Jumping off a train must detach safely")
		game._reset_run()
		game.running = true
		game.start_grace_time = 2.0
		var death_frame := -1
		for frame in range(1200):
			if attempt > 0 and frame in [60, 120, 180, 240, 300, 360, 420, 480]:
				var jump_event := InputEventKey.new()
				jump_event.physical_keycode = KEY_SPACE
				jump_event.pressed = true
				game._unhandled_input(jump_event)
			await physics_frame
			if game.game_over:
				death_frame = frame
				assert(not game.death_reason.is_empty(), "Every run-ending event must identify its cause")
				print("attempt=%d died_at=%.2fs pos=%s riding=%s cause=%s" % [attempt, frame / 60.0, game.player.position, game.riding_train, game.death_reason])
				break
		if death_frame == -1:
			print("attempt=%d survived=20s pos=%s y_floor=%s" % [attempt, game.player.position, game.player.is_on_floor()])
		game.queue_free()
		await process_frame
	quit(0)
