extends Node3D

const LANES := [-2.6, 0.0, 2.6]
const REVIVE_COST := 100
const REVIVE_SLOWMO_SCALE := 0.45
const REVIVE_SLOWMO_SECONDS := 10.0
const SEGMENT_LENGTH := 36.0
const SEGMENT_COUNT := 8
const START_SPEED := 16.0
const SPEED_INCREASE_INTERVAL := 15.0
const SPEED_INCREASE_AMOUNT := 0.5
const JUMP_AIRTIME := 1.2
const FALL_GRAVITY_MULTIPLIER := 2.0
const TRAIN_HALF_LENGTH := 4.75
const TRAIN_RAMP_LENGTH := 12.0
const TRAIN_DECK_HEIGHT := 3.0
const RAMP_BASE_HEIGHT := 0.08
const SWIPE_DISTANCE_RATIO := 0.06
const SWIPE_MIN_DISTANCE := 36.0
const SWIPE_MAX_DISTANCE := 90.0
const CHALLENGE_PATTERN_CHANCE := 0.55
const TRAIN_ROW_CHANCE := 0.58
const SECOND_TRAIN_CHANCE := 0.12
const RUNNER_MODEL_PATH := "res://assets/community/sam_runner.glb"
const RUNNER_VISUAL_BASE_Y := -0.002
const CITY_BUILDINGS := ["building-a.glb", "building-d.glb", "building-g.glb", "building-j.glb", "building-m.glb", "building-skyscraper-a.glb", "building-skyscraper-c.glb", "building-skyscraper-e.glb"]
const CITY_BACKDROPS := ["low-detail-building-a.glb", "low-detail-building-b.glb", "low-detail-building-c.glb", "low-detail-building-d.glb", "low-detail-building-e.glb", "low-detail-building-f.glb", "low-detail-building-g.glb", "low-detail-building-h.glb", "low-detail-building-i.glb", "low-detail-building-j.glb", "low-detail-building-k.glb", "low-detail-building-l.glb", "low-detail-building-m.glb", "low-detail-building-n.glb"]

var player: CharacterBody3D
var player_shape: CollisionShape3D
var player_skin: Node3D
var camera: Camera3D
var world_root: Node3D
var segments: Array[Node3D] = []
var next_segment_z := 0.0
var rng := RandomNumberGenerator.new()
var lane := 1
var speed := START_SPEED
var distance := 0.0
var score := 0
var coins := 0
var run_coins := 0
var speed_elapsed := 0.0
var revived_this_run := false
var running := false
var game_over := false
var death_reason := ""
var sliding := false
var slide_time := 0.0
var run_cycle := 0.0
var pending_barriers: Dictionary = {}
var touch_start_positions: Dictionary = {}
var jump_velocity := 0.0
var jump_buffer_time := 0.0
var coyote_time := 0.0
var riding_train := false
var riding_ramp := false
var ramp_train_z := 0.0
var ride_train_end_z := 0.0
var train_jump_grace_time := 0.0
var start_grace_time := 0.0
var revive_slowmo_remaining := 0.0
var hud: CanvasLayer
var top_panel: PanelContainer
var score_label: Label
var coin_label: Label
var speed_label: Label
var overlay: ColorRect
var overlay_card: PanelContainer
var overlay_kicker: Label
var overlay_title: Label
var overlay_message: Label
var swipe_hint: Label
var jump_button: Button
var play_button: Button
var revive_button: Button
var quit_button: Button
var revive_status_panel: PanelContainer
var revive_status_label: Label
var coin_material: StandardMaterial3D
var music_player: AudioStreamPlayer
var coin_sound_player: AudioStreamPlayer
var materials: Dictionary = {}


func _ready() -> void:
	_rng_seed()
	_create_materials()
	_create_world()
	_create_player()
	_create_camera()
	_create_hud()
	_create_audio()
	for i in range(SEGMENT_COUNT):
		_add_segment(next_segment_z)
		next_segment_z -= SEGMENT_LENGTH
	_show_overlay("SUBWAY DASH", "Keep moving. The city won't wait.\n\nDODGE TRAINS & TREES  •  JUMP LOW BARRIERS  •  COLLECT COINS  •  FIND A RAMP\n\nSWIPE LEFT / RIGHT TO CHANGE LANES  •  UP TO JUMP  •  DOWN TO SLIDE\nKeyboard: A / D  •  W / SPACE  •  S / ↓", "START RUN", true, false, "CITY SPRINT  //  ENDLESS RUNNER")


func _create_audio() -> void:
	var music_stream := load("res://assets/sounds/runner_loop.wav") as AudioStreamWAV
	music_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music_stream.loop_begin = 0
	music_stream.loop_end = music_stream.data.size() / 2
	music_player = AudioStreamPlayer.new()
	music_player.name = "RunMusic"
	music_player.stream = music_stream
	music_player.volume_db = -9.0
	add_child(music_player)

	coin_sound_player = AudioStreamPlayer.new()
	coin_sound_player.name = "CoinPickupSound"
	coin_sound_player.stream = load("res://assets/sounds/coin_pickup.ogg")
	coin_sound_player.volume_db = -4.0
	coin_sound_player.max_polyphony = 12
	add_child(coin_sound_player)


func _rng_seed() -> void:
	rng.randomize()


func _create_materials() -> void:
	materials["track_a"] = _mat(Color("373534"), 0.9)
	materials["track_b"] = _mat(Color("403d3a"), 0.9)
	materials["rail"] = _mat(Color("79736a"), 0.62)
	materials["sleeper"] = _mat(Color("d9c6a2"), 0.75)
	materials["stripe"] = _mat(Color("f5e6c9"), 0.72)
	materials["gold"] = _mat(Color("f5bd55"), 0.5, 0.12)
	materials["barrier"] = _mat(Color("d85f40"), 0.55, 0.03)
	materials["barrier_dark"] = _mat(Color("463b32"), 0.72)
	materials["overhead"] = _mat(Color("df8848"), 0.58, 0.02)
	materials["tree_trunk"] = _mat(Color("735038"), 0.82)
	materials["tree_leaves"] = _mat(Color("397b4f"), 0.78)
	materials["train_body"] = _mat(Color("187ea8"), 0.38, 0.05)
	materials["train_trim"] = _mat(Color("f4b841"), 0.45, 0.08)
	materials["train_window"] = _mat(Color("c9f2ff"), 0.3, 0.16)
	materials["train_dark"] = _mat(Color("26323a"), 0.62)
	materials["train_ramp"] = _mat(Color("b58a59"), 0.72)
	materials["white"] = _mat(Color("fff2d8"), 0.6)
	materials["skin"] = _mat(Color("e7ad7b"), 0.72)
	materials["jacket"] = _mat(Color("2870a9"), 0.58)
	materials["pants"] = _mat(Color("303941"), 0.68)
	materials["hair"] = _mat(Color("33251e"), 0.75)
	materials["window"] = _mat(Color("86a7b8"), 0.42, 0.02)
	materials["window_warm"] = _mat(Color("f1b86c"), 0.42, 0.05)
	materials["lamp"] = _mat(Color("ffd28b"), 0.45, 0.16)
	materials["sign"] = _mat(Color("e7834d"), 0.52, 0.04)
	coin_material = materials["gold"]


func _mat(color: Color, roughness := 0.35, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material


func _create_world() -> void:
	world_root = Node3D.new()
	world_root.name = "EndlessCity"
	add_child(world_root)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("426d96")
	sky_material.sky_horizon_color = Color("f28a5b")
	sky_material.ground_bottom_color = Color("655b61")
	sky_material.ground_horizon_color = Color("d97855")
	sky_material.sun_angle_max = 18.0
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e7c6a0")
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -25.0, 0.0)
	sun.light_color = Color("ffbdab")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)


func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Runner"
	player.position = Vector3(0.0, 0.0, -6.0)
	player.floor_snap_length = 0.5
	player.floor_max_angle = deg_to_rad(48.0)
	player.collision_layer = 1
	player.collision_mask = 1
	add_child(player)
	player_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.0
	player_shape.shape = capsule
	player_shape.position.y = 1.0
	player.add_child(player_shape)
	var runner_scene := load(RUNNER_MODEL_PATH) as PackedScene
	player_skin = runner_scene.instantiate() as Node3D
	player_skin.name = "RunnerVisual"
	player_skin.scale = Vector3.ONE
	player_skin.position.y = RUNNER_VISUAL_BASE_Y
	var animation_nodes := player_skin.find_children("*", "AnimationPlayer", true, false)
	if not animation_nodes.is_empty():
		var runner_animations := animation_nodes[0] as AnimationPlayer
		if runner_animations.has_animation("Run"):
			runner_animations.play("Run")
	player.add_child(player_skin)


func _add_capsule_mesh(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)


func _create_camera() -> void:
	camera = Camera3D.new()
	camera.name = "RunnerCamera"
	camera.position = Vector3(0.0, 5.3, 10.5)
	camera.fov = 72.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, -5.0), Vector3.UP)
	# Make the active viewport explicit after the camera enters the scene tree.
	camera.make_current()


func _create_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	top_panel = PanelContainer.new()
	top_panel.position = Vector2(24, 20)
	top_panel.custom_minimum_size = Vector2(270, 106)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_theme_stylebox_override("panel", _panel_style(Color("14253a"), Color("58d9c9"), 16, 2))
	root.add_child(top_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 1)
	top_panel.add_child(stats)
	score_label = _label("SCORE  00000", 24, Color("ffffff"))
	coin_label = _label("◆  0 COINS", 18, Color("f5bd55"))
	speed_label = _label("SPEED  16", 14, Color("9bc8df"))
	stats.add_child(score_label)
	stats.add_child(coin_label)
	stats.add_child(speed_label)

	overlay = ColorRect.new()
	overlay.color = Color(0.035, 0.075, 0.13, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	overlay_card = PanelContainer.new()
	overlay_card.anchor_left = 0.5
	overlay_card.anchor_top = 0.5
	overlay_card.anchor_right = 0.5
	overlay_card.anchor_bottom = 0.5
	overlay_card.offset_left = -350
	overlay_card.offset_top = -250
	overlay_card.offset_right = 350
	overlay_card.offset_bottom = 250
	overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("14253a"), Color("f5bd55"), 24, 2))
	overlay.add_child(overlay_card)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 12)
	overlay_card.add_child(center)

	overlay_kicker = _label("CITY SPRINT  //  ENDLESS RUNNER", 13, Color("58d9c9"))
	overlay_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(overlay_kicker)
	overlay_title = _label("SUBWAY DASH", 46, Color("f5bd55"))
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(overlay_title)
	overlay_message = _label("", 16, Color("e7eff5"))
	overlay_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_message.custom_minimum_size = Vector2(560, 110)
	center.add_child(overlay_message)

	play_button = Button.new()
	_configure_menu_button(play_button, "START RUN", Color("f5bd55"), Color("ffd580"), Color("dfa33e"), Color("35251c"), Vector2(300, 58), 21)
	play_button.pressed.connect(_on_play_pressed)
	center.add_child(play_button)
	revive_button = Button.new()
	_configure_menu_button(revive_button, "SECOND CHANCE  •  NEED 100+", Color("42c8b3"), Color("68e0ce"), Color("2ca38f"), Color("102b31"), Vector2(300, 54), 18)
	revive_button.pressed.connect(_on_revive_pressed)
	revive_button.visible = false
	center.add_child(revive_button)
	quit_button = Button.new()
	_configure_menu_button(quit_button, "EXIT GAME", Color("33485a"), Color("405c70"), Color("263846"), Color("e7eff5"), Vector2(220, 44), 15)
	quit_button.pressed.connect(_on_quit_pressed)
	quit_button.visible = false
	center.add_child(quit_button)

	revive_status_panel = PanelContainer.new()
	revive_status_panel.anchor_left = 0.5
	revive_status_panel.anchor_right = 0.5
	revive_status_panel.offset_left = -220
	revive_status_panel.offset_top = 22
	revive_status_panel.offset_right = 220
	revive_status_panel.offset_bottom = 68
	revive_status_panel.add_theme_stylebox_override("panel", _panel_style(Color("14253a"), Color("58d9c9"), 16, 2))
	revive_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(revive_status_panel)
	revive_status_label = _label("SECOND CHANCE!", 16, Color("58d9c9"))
	revive_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	revive_status_panel.add_child(revive_status_label)
	revive_status_panel.visible = false

	swipe_hint = _label("SWIPE  ← →  LANE   •   ↑  JUMP   •   ↓  SLIDE", 14, Color("ffffff"))
	swipe_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	swipe_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	swipe_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(swipe_hint)
	swipe_hint.visible = false

	jump_button = Button.new()
	_configure_menu_button(jump_button, "JUMP  ↑", Color("42c8b3"), Color("68e0ce"), Color("2ca38f"), Color("102b31"), Vector2(132, 72), 18)
	jump_button.focus_mode = Control.FOCUS_NONE
	jump_button.pressed.connect(_on_jump_button_pressed)
	root.add_child(jump_button)
	jump_button.visible = false
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()


func _layout_hud() -> void:
	if not is_instance_valid(overlay_card):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var margin := clampf(minf(viewport_size.x, viewport_size.y) * 0.045, 12.0, 28.0)
	top_panel.position = Vector2(margin, margin)
	top_panel.custom_minimum_size = Vector2(minf(270.0, viewport_size.x - margin * 2.0), 106.0)

	var card_width := minf(700.0, viewport_size.x - margin * 2.0)
	var card_height := minf(500.0, viewport_size.y - margin * 2.0)
	overlay_card.offset_left = -card_width * 0.5
	overlay_card.offset_top = -card_height * 0.5
	overlay_card.offset_right = card_width * 0.5
	overlay_card.offset_bottom = card_height * 0.5
	overlay_title.add_theme_font_size_override("font_size", clampi(int(card_width * 0.065), 26, 46))
	overlay_message.add_theme_font_size_override("font_size", clampi(int(card_width * 0.025), 13, 16))
	overlay_message.custom_minimum_size = Vector2(maxf(180.0, card_width - 88.0), minf(130.0, card_height * 0.26))
	var button_width := minf(300.0, maxf(190.0, card_width - 88.0))
	var button_font_size := clampi(int(card_width * 0.035), 14, 21)
	for button in [play_button, revive_button]:
		button.custom_minimum_size = Vector2(button_width, 58.0)
		button.add_theme_font_size_override("font_size", button_font_size)
	quit_button.custom_minimum_size = Vector2(minf(220.0, button_width), 44.0)
	quit_button.add_theme_font_size_override("font_size", clampi(button_font_size - 4, 12, 17))

	var status_width := minf(440.0, viewport_size.x - margin * 2.0)
	revive_status_panel.offset_left = -status_width * 0.5
	revive_status_panel.offset_right = status_width * 0.5
	swipe_hint.anchor_left = 0.0
	swipe_hint.anchor_top = 1.0
	swipe_hint.anchor_right = 1.0
	swipe_hint.anchor_bottom = 1.0
	swipe_hint.offset_left = margin
	swipe_hint.offset_top = -48.0
	swipe_hint.offset_right = -margin
	swipe_hint.offset_bottom = -12.0
	swipe_hint.add_theme_font_size_override("font_size", clampi(int(viewport_size.x * 0.02), 11, 15))

	var jump_size := Vector2(clampf(viewport_size.x * 0.22, 108.0, 150.0), clampf(viewport_size.y * 0.07, 64.0, 84.0))
	jump_button.anchor_left = 1.0
	jump_button.anchor_top = 1.0
	jump_button.anchor_right = 1.0
	jump_button.anchor_bottom = 1.0
	jump_button.offset_left = -margin - jump_size.x
	jump_button.offset_top = -margin - jump_size.y - 52.0
	jump_button.offset_right = -margin
	jump_button.offset_bottom = -margin - 52.0
	jump_button.custom_minimum_size = jump_size
	jump_button.add_theme_font_size_override("font_size", clampi(int(jump_size.x * 0.14), 15, 20))


func _configure_menu_button(button: Button, button_text: String, color: Color, hover_color: Color, pressed_color: Color, text_color: Color, minimum: Vector2, font_size: int) -> void:
	button.text = button_text
	button.custom_minimum_size = minimum
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_color_hover", text_color)
	button.add_theme_color_override("font_color_pressed", text_color)
	button.add_theme_color_override("font_color_disabled", Color("a8b4c0"))
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(hover_color))
	button.add_theme_stylebox_override("pressed", _button_style(pressed_color))
	button.add_theme_stylebox_override("disabled", _button_style(Color("344454")))


func _panel_style(color: Color, border_color: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	style.shadow_size = 20
	style.shadow_offset = Vector2(0, 7)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	return style



func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.1, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(13)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _show_overlay(title: String, message: String, button_text: String, show_quit := false, show_revive := false, kicker := "") -> void:
	overlay_kicker.text = kicker
	overlay_title.text = title
	overlay_message.text = message
	play_button.text = button_text
	quit_button.text = "EXIT GAME"
	quit_button.visible = show_quit
	revive_button.visible = show_revive
	revive_button.disabled = coins < REVIVE_COST or revived_this_run
	if revived_this_run:
		revive_button.text = "REVIVE USED THIS RUN"
	elif coins >= REVIVE_COST:
		revive_button.text = "SECOND CHANCE  •  NEED 100+"
	else:
		revive_button.text = "NEED 100 COINS  ·  %d / 100" % coins
	overlay.visible = true
	swipe_hint.visible = false
	jump_button.visible = false


func _on_play_pressed() -> void:
	Engine.time_scale = 1.0
	_reset_run()
	running = true
	game_over = false
	start_grace_time = 2.0
	music_player.play()
	overlay.visible = false
	swipe_hint.visible = true
	jump_button.visible = true


func _on_revive_pressed() -> void:
	if not game_over or coins < REVIVE_COST or revived_this_run:
		return

	revived_this_run = true
	coins -= REVIVE_COST
	score = int(distance) + run_coins * 10
	death_reason = ""
	game_over = false
	running = true
	start_grace_time = 0.0
	revive_slowmo_remaining = REVIVE_SLOWMO_SECONDS
	Engine.time_scale = REVIVE_SLOWMO_SCALE
	pending_barriers.clear()
	player.position = Vector3(LANES[lane], 0.0, player.position.z)
	player.velocity = Vector3.ZERO
	_clear_revive_hazards()
	jump_velocity = 0.0
	jump_buffer_time = 0.0
	coyote_time = 0.0
	riding_train = false
	riding_ramp = false
	ramp_train_z = 0.0
	ride_train_end_z = 0.0
	train_jump_grace_time = 0.0
	sliding = false
	slide_time = 0.0
	var capsule := player_shape.shape as CapsuleShape3D
	capsule.height = 2.0
	player_shape.position.y = 1.0
	player_skin.rotation.x = 0.0
	player_skin.position.y = RUNNER_VISUAL_BASE_Y
	music_player.play()
	revive_status_label.text = "TRACK CLEAR!  •  SLOW-MO 10.0s"
	revive_status_panel.visible = true
	overlay.visible = false
	swipe_hint.visible = true
	jump_button.visible = true
	_update_hud()


func _clear_revive_hazards() -> void:
	var time_to_speed_up := maxf(0.0, SPEED_INCREASE_INTERVAL - speed_elapsed)
	var first_speed_period := minf(REVIVE_SLOWMO_SECONDS, time_to_speed_up)
	var clear_distance := speed * REVIVE_SLOWMO_SCALE * first_speed_period
	if first_speed_period < REVIVE_SLOWMO_SECONDS:
		clear_distance += (speed + SPEED_INCREASE_AMOUNT) * REVIVE_SLOWMO_SCALE * (REVIVE_SLOWMO_SECONDS - first_speed_period)
	clear_distance += TRAIN_HALF_LENGTH + 1.0
	var hazard_groups := ["train_obstacles", "jump_barriers", "tree_obstacles", "slide_gates", "train_ramps"]
	var hazards_to_remove: Array[Node] = []
	for group_name in hazard_groups:
		for hazard in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(hazard):
				continue
			var distance_ahead: float = player.global_position.z - hazard.global_position.z
			if distance_ahead >= -6.0 and distance_ahead <= clear_distance:
				hazards_to_remove.append(hazard)
	for hazard in hazards_to_remove:
		if hazard.is_in_group("jump_barriers"):
			pending_barriers.erase(hazard)
		hazard.queue_free()


func _reset_run() -> void:
	Engine.time_scale = 1.0
	revive_slowmo_remaining = 0.0
	revive_status_panel.visible = false
	start_grace_time = 0.0
	for segment in segments:
		world_root.remove_child(segment)
		segment.queue_free()
	segments.clear()
	pending_barriers.clear()
	touch_start_positions.clear()
	if revived_this_run:
		coins = 0
	death_reason = ""
	lane = 1
	speed = START_SPEED
	speed_elapsed = 0.0
	distance = 0.0
	score = 0
	run_coins = 0
	revived_this_run = false
	player.position = Vector3(0.0, 0.0, -6.0)
	player.velocity = Vector3.ZERO
	jump_velocity = 0.0
	jump_buffer_time = 0.0
	coyote_time = 0.0
	riding_train = false
	riding_ramp = false
	ramp_train_z = 0.0
	ride_train_end_z = 0.0
	train_jump_grace_time = 0.0
	_set_sliding(false)
	next_segment_z = 0.0
	for i in range(SEGMENT_COUNT):
		_add_segment(next_segment_z)
		next_segment_z -= SEGMENT_LENGTH


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.canceled:
			touch_start_positions.erase(event.index)
		elif event.pressed:
			if running:
				touch_start_positions[event.index] = event.position
		elif running and touch_start_positions.has(event.index):
			var start_position: Vector2 = touch_start_positions[event.index]
			touch_start_positions.erase(event.index)
			_handle_swipe(start_position, event.position)
		else:
			touch_start_positions.erase(event.index)
		return
	if event is InputEventScreenDrag:
		return
	if not running:
		return
	if event.is_action_pressed("lane_left"):
		_perform_runner_action(&"lane_left")
	elif event.is_action_pressed("lane_right"):
		_perform_runner_action(&"lane_right")
	elif event.is_action_pressed("jump"):
		_perform_runner_action(&"jump")
	elif event.is_action_pressed("slide"):
		_perform_runner_action(&"slide")


func _handle_swipe(start_position: Vector2, end_position: Vector2) -> void:
	var swipe := end_position - start_position
	var viewport_size := get_viewport().get_visible_rect().size
	var threshold := clampf(minf(viewport_size.x, viewport_size.y) * SWIPE_DISTANCE_RATIO, SWIPE_MIN_DISTANCE, SWIPE_MAX_DISTANCE)
	if swipe.length() < threshold:
		return
	if absf(swipe.x) > absf(swipe.y):
		_perform_runner_action(&"lane_left" if swipe.x < 0.0 else &"lane_right")
	else:
		_perform_runner_action(&"jump" if swipe.y < 0.0 else &"slide")


func _perform_runner_action(action: StringName) -> void:
	if action == &"lane_left":
		lane = maxi(0, lane - 1)
	elif action == &"lane_right":
		lane = mini(2, lane + 1)
	elif action == &"jump":
		if sliding and _overlaps_slide_gate():
			return
		jump_buffer_time = 0.15
		_set_sliding(false)
		if riding_train:
			var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
			riding_train = false
			train_jump_grace_time = 0.65
			player.velocity.y = gravity * JUMP_AIRTIME * 0.5
			jump_velocity = 0.0
	elif action == &"slide":
		_set_sliding(true)


func _on_jump_button_pressed() -> void:
	if running:
		_perform_runner_action(&"jump")


func _advance_speed_clock(real_delta: float) -> void:
	speed_elapsed += real_delta
	while speed_elapsed >= SPEED_INCREASE_INTERVAL:
		speed_elapsed -= SPEED_INCREASE_INTERVAL
		speed += SPEED_INCREASE_AMOUNT


func _physics_process(delta: float) -> void:
	if not running:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_advance_speed_clock(real_delta)
	train_jump_grace_time = maxf(0.0, train_jump_grace_time - delta)
	jump_buffer_time = maxf(0.0, jump_buffer_time - delta)
	distance += speed * delta
	score = int(distance) + run_coins * 10
	player.velocity.z = -speed
	player.position.x = LANES[lane]
	player.velocity.x = 0.0
	if riding_train and player.position.z <= ride_train_end_z:
		riding_train = false
	var ramp_height := _get_ramp_height()
	if ramp_height >= 0.0:
		player.position.y = ramp_height
		player.velocity.y = 0.0
		coyote_time = 0.12
	elif riding_train:
		player.position.y = TRAIN_DECK_HEIGHT + 0.05
		player.velocity.y = 0.0
	else:
		if player.is_on_floor():
			coyote_time = 0.12
		else:
			coyote_time = maxf(0.0, coyote_time - delta)
		if jump_buffer_time > 0.0 and coyote_time > 0.0:
			var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
			player.velocity.y = gravity * JUMP_AIRTIME * 0.5
			jump_buffer_time = 0.0
			coyote_time = 0.0
		elif player.is_on_floor():
			player.velocity.y = 0.0
		else:
			var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
			var fall_multiplier := FALL_GRAVITY_MULTIPLIER if player.velocity.y <= 0.0 else 1.0
			player.velocity.y -= gravity * fall_multiplier * delta
	player.move_and_slide()
	_resolve_pending_barriers()
	if sliding:
		slide_time -= delta
		if slide_time <= 0.0:
			_set_sliding(false)
	_update_camera(delta)
	_update_segments()
	_update_hud()
	_check_fall()


func _resolve_pending_barriers() -> void:
	for obstacle in pending_barriers.keys():
		if not is_instance_valid(obstacle):
			pending_barriers.erase(obstacle)
			continue
		var shape_nodes: Array = obstacle.find_children("*", "CollisionShape3D", true, false)
		var shape_node := shape_nodes[0] as CollisionShape3D if not shape_nodes.is_empty() else null
		var box := shape_node.shape as BoxShape3D if shape_node != null else null
		if box == null:
			pending_barriers.erase(obstacle)
			continue
		var capsule := player_shape.shape as CapsuleShape3D
		var player_bottom := player.global_position.y + player_shape.position.y - capsule.height * 0.5
		if player_bottom >= shape_node.global_position.y + box.size.y * 0.5:
			pending_barriers[obstacle] = true
		if obstacle.overlaps_body(player):
			continue
		var lane_escaped := absf(player.global_position.x - shape_node.global_position.x) > box.size.x * 0.5 + capsule.radius
		var passed_barrier := player.global_position.z < shape_node.global_position.z - box.size.z * 0.5 - capsule.radius
		if lane_escaped or passed_barrier:
			var cleared_barrier: bool = pending_barriers[obstacle]
			pending_barriers.erase(obstacle)
			if passed_barrier and not lane_escaped and not cleared_barrier:
				_finish_run("You hit a barrier. Jump or switch lanes next time.")
				return


func _get_ramp_height() -> float:
	for ramp in get_tree().get_nodes_in_group("train_ramps"):
		if not is_instance_valid(ramp):
			continue
		var ramp_lane: int = ramp.get_meta("lane")
		if absf(player.position.x - LANES[ramp_lane]) > 1.2:
			continue
		var train_z: float = ramp.get_meta("train_z")
		var ramp_top_z := train_z + TRAIN_HALF_LENGTH
		var ramp_bottom_z := ramp_top_z + TRAIN_RAMP_LENGTH

		if riding_ramp and is_equal_approx(train_z, ramp_train_z):
			if player.position.z < ramp_top_z:
				riding_ramp = false
				riding_train = true
				ride_train_end_z = train_z - TRAIN_HALF_LENGTH
				return TRAIN_DECK_HEIGHT + 0.05
			if player.position.z <= ramp_bottom_z + 0.5:
				var ramp_progress := (ramp_bottom_z - player.position.z) / TRAIN_RAMP_LENGTH
				return lerpf(RAMP_BASE_HEIGHT, TRAIN_DECK_HEIGHT, clampf(ramp_progress, 0.0, 1.0))
			riding_ramp = false

		if player.position.z > ramp_bottom_z + 0.5 or player.position.z < ramp_top_z:
			continue
		var ramp_progress := (ramp_bottom_z - player.position.z) / TRAIN_RAMP_LENGTH
		var surface_height := lerpf(RAMP_BASE_HEIGHT, TRAIN_DECK_HEIGHT, clampf(ramp_progress, 0.0, 1.0))
		# Only walk onto a ramp from its surface; never snap a jumping/falling runner onto it.
		if player.velocity.y > 0.1 or absf(player.position.y - surface_height) > 0.22:
			continue
		riding_ramp = true
		ramp_train_z = train_z
		return surface_height

	riding_ramp = false
	return -1.0


func _process(delta: float) -> void:
	if not running:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	start_grace_time = maxf(0.0, start_grace_time - real_delta)
	if revive_slowmo_remaining > 0.0:
		revive_slowmo_remaining = maxf(0.0, revive_slowmo_remaining - real_delta)
		if revive_slowmo_remaining <= 0.0:
			Engine.time_scale = 1.0
			revive_status_panel.visible = false
		else:
			revive_status_label.text = "TRACK CLEAR!  •  SLOW-MO %.1fs" % revive_slowmo_remaining
	for segment in segments:
		for item in segment.get_children():
			if item.is_in_group("coins"):
				item.rotate_y(delta * 2.8)
				item.position.y = 1.15 + sin(Time.get_ticks_msec() * 0.004 + item.position.z) * 0.12
	run_cycle += delta * (8.0 + speed * 0.35)
	if not sliding and player.is_on_floor() and not riding_train and not riding_ramp:
		player_skin.position.y = RUNNER_VISUAL_BASE_Y + sin(run_cycle * 2.0) * 0.045
		player_skin.rotation.x = sin(run_cycle) * deg_to_rad(2.5)
	elif not sliding:
		player_skin.position.y = RUNNER_VISUAL_BASE_Y
		player_skin.rotation.x = 0.0
	player_skin.rotation.z = lerpf(player_skin.rotation.z, -player.velocity.x * 0.035, minf(delta * 7.0, 1.0))


func _update_camera(delta: float) -> void:
	var target := Vector3(0.0, 5.3, player.position.z + 10.5)
	camera.position = camera.position.lerp(target, minf(delta * 4.5, 1.0))
	camera.look_at(Vector3(0.0, 1.1, player.position.z - 5.0), Vector3.UP)


func _update_hud() -> void:
	score_label.text = "SCORE  %05d" % score
	coin_label.text = "◆  %d COINS" % coins
	speed_label.text = "SPEED  %d" % int(speed)


func _check_fall() -> void:
	if player.position.y < -4.0 and running and start_grace_time <= 0.0:
		_finish_run("You fell off the track.")


func _add_segment(start_z: float) -> void:
	var segment := Node3D.new()
	segment.name = "TrackSegment"
	segment.position.z = start_z
	world_root.add_child(segment)
	segments.append(segment)
	_add_box(segment, Vector3(0, -0.32, -SEGMENT_LENGTH * 0.5), Vector3(10.8, 0.55, SEGMENT_LENGTH), materials["track_a"] if segments.size() % 2 == 0 else materials["track_b"], true)
	for side in [-1.0, 1.0]:
		_add_box(segment, Vector3(side * 5.25, 0.015, -SEGMENT_LENGTH * 0.5), Vector3(0.24, 0.11, SEGMENT_LENGTH), materials["rail"])
	for x in [-1.3, 1.3]:
		for i in range(6):
			var z := -float(i) * 6.0 - 2.0
			_add_box(segment, Vector3(x, -0.015, z), Vector3(0.11, 0.035, 2.6), materials["stripe"])
	_add_city_side(segment, -1.0)
	_add_city_side(segment, 1.0)
	_add_segment_props(segment)


func _add_city_side(segment: Node3D, side: float) -> void:
	var building_scene := load("res://assets/kenney_city_commercial/" + CITY_BUILDINGS[rng.randi_range(0, CITY_BUILDINGS.size() - 1)]) as PackedScene
	var building := building_scene.instantiate() as Node3D
	building.position = Vector3(side * rng.randf_range(8.5, 10.0), 0.0, -SEGMENT_LENGTH * 0.5)
	building.rotation.y = -side * PI * 0.5
	building.scale = Vector3.ONE * rng.randf_range(1.2, 1.65)
	segment.add_child(building)

	# A second, offset facade fills the long gaps between hero buildings and frames the tracks.
	var backdrop_scene := load("res://assets/kenney_city_commercial/" + CITY_BACKDROPS[rng.randi_range(0, CITY_BACKDROPS.size() - 1)]) as PackedScene
	var backdrop := backdrop_scene.instantiate() as Node3D
	backdrop.position = Vector3(side * rng.randf_range(12.0, 15.0), 0.0, -rng.randf_range(7.0, 27.0))
	backdrop.rotation.y = -side * PI * 0.5
	backdrop.scale = Vector3.ONE * rng.randf_range(1.3, 1.9)
	segment.add_child(backdrop)


func _add_segment_props(segment: Node3D) -> void:
	var street_light_scene := load("res://assets/kenney_city_roads/light-square.glb") as PackedScene
	for side in [-1.0, 1.0]:
		var lamp_z := -rng.randf_range(8.0, 28.0)
		var street_light := street_light_scene.instantiate() as Node3D
		street_light.position = Vector3(side * 5.7, 0.0, lamp_z)
		street_light.rotation.y = -side * PI * 0.5
		segment.add_child(street_light)
	if rng.randf() < 0.35:
		var street_sign_scene := load("res://assets/kenney_city_roads/road-sign-street.glb") as PackedScene
		var street_sign := street_sign_scene.instantiate() as Node3D
		var sign_side := -1.0 if rng.randf() < 0.5 else 1.0
		street_sign.position = Vector3(sign_side * 6.0, 0.0, -rng.randf_range(6.0, 30.0))
		street_sign.rotation.y = -sign_side * PI * 0.5
		segment.add_child(street_sign)
	if segment.position.z >= -72.1:
		_add_coin_line(segment, 1, -20.0)
		return
	# Keep one obstacle row per segment so ramps have a clear approach lane.
	var obstacle_lane := rng.randi_range(0, 2)
	if segment.position.z >= -252.1:
		obstacle_lane = 0 if rng.randf() < 0.5 else 2
	var z := -rng.randf_range(8.0, 9.5)
	var projected_speed := _projected_speed_at(segment, z)
	if projected_speed >= 18.0 and rng.randf() < CHALLENGE_PATTERN_CHANCE:
		_add_high_speed_challenge(segment, projected_speed)
		return
	if rng.randf() < TRAIN_ROW_CHANCE:
		_add_train(segment, obstacle_lane, z)
		if rng.randf() < SECOND_TRAIN_CHANCE:
			var batch_lane := (obstacle_lane + 1) % 3
			if segment.position.z >= -252.1:
				batch_lane = 2 if obstacle_lane == 0 else 0
			_add_train(segment, batch_lane, z - rng.randf_range(0.2, 1.0))
	else:
		var obstacle_roll := rng.randf()
		if obstacle_roll < 0.22:
			_add_tree_obstacle(segment, obstacle_lane, z)
		elif obstacle_roll < 0.42:
			_add_overhead(segment, obstacle_lane, z)
		elif obstacle_roll < 0.80:
			_add_jump_gate(segment, obstacle_lane, z)
		else:
			_add_barrier(segment, obstacle_lane, z)
	if rng.randf() < 0.76:
		_add_coin_line(segment, (obstacle_lane + 1) % 3, z - 2.8)
	if rng.randf() < 0.7:
		_add_coin_line(segment, rng.randi_range(0, 2), -rng.randf_range(17.0, 30.0))


func _projected_speed_at(segment: Node3D, obstacle_z: float) -> float:
	var obstacle_world_z := segment.global_position.z + obstacle_z
	var distance_to_obstacle := maxf(0.0, player.global_position.z - obstacle_world_z)
	var time_to_obstacle := distance_to_obstacle / maxf(speed, 1.0)
	return speed + floori((speed_elapsed + time_to_obstacle) / SPEED_INCREASE_INTERVAL) * SPEED_INCREASE_AMOUNT


func _add_high_speed_challenge(segment: Node3D, projected_speed: float) -> void:
	var row_count := 2
	if projected_speed >= 29.0:
		row_count = 4
	elif projected_speed >= 26.5:
		row_count = 3
	var previous_safe_lane := -1
	for row_index in range(row_count):
		var safe_lane := rng.randi_range(0, 2)
		if safe_lane == previous_safe_lane:
			safe_lane = (safe_lane + rng.randi_range(1, 2)) % 3
		previous_safe_lane = safe_lane
		var row_z := -(4.0 + float(row_index) * 28.0 / float(row_count - 1))
		var blocked_lanes: Array[int] = []
		for obstacle_lane in range(3):
			if obstacle_lane != safe_lane:
				blocked_lanes.append(obstacle_lane)
		if rng.randf() < 0.5:
			_add_tree_obstacle(segment, blocked_lanes[0], row_z)
			_add_overhead(segment, blocked_lanes[1], row_z)
		else:
			_add_overhead(segment, blocked_lanes[0], row_z)
			_add_tree_obstacle(segment, blocked_lanes[1], row_z)
		_add_coin_line(segment, safe_lane, row_z + 2.8)


func _add_train(parent: Node3D, train_lane: int, z: float) -> void:
	var train := Area3D.new()
	train.name = "BoardableTrain"
	train.add_to_group("train_obstacles")
	train.set_meta("boardable", true)
	train.set_meta("lane", train_lane)
	train.position = Vector3(LANES[train_lane], 0.0, z)
	train.collision_layer = 0
	train.collision_mask = 1
	parent.add_child(train)

	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.35, 3.1, TRAIN_HALF_LENGTH * 2.0)
	shape_node.shape = shape
	shape_node.position.y = 1.55
	train.add_child(shape_node)

	var train_scene := load("res://assets/community/train.glb") as PackedScene
	var train_visual := train_scene.instantiate() as Node3D
	train_visual.name = "TrainVisual"
	train_visual.scale = Vector3.ONE * 0.08
	train.add_child(train_visual)

	_add_train_ramp(parent, train_lane, z)
	train.body_entered.connect(_on_train_hit.bind(train))


func _add_train_ramp(parent: Node3D, train_lane: int, z: float) -> void:
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "TrainBoardingRamp"
	ramp_body.add_to_group("train_ramps")
	ramp_body.set_meta("lane", train_lane)
	ramp_body.set_meta("train_z", parent.to_global(Vector3(0.0, 0.0, z)).z)
	ramp_body.position = Vector3(LANES[train_lane], 1.55, z + 10.75)
	ramp_body.rotation.x = atan(1.0 / 4.0)
	ramp_body.collision_layer = 1
	ramp_body.collision_mask = 0
	parent.add_child(ramp_body)

	var ramp_shape_node := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(1.85, 0.18, 12.0)
	ramp_shape_node.shape = ramp_shape
	ramp_body.add_child(ramp_shape_node)
	_add_box(ramp_body, Vector3.ZERO, ramp_shape.size, materials["train_ramp"])
	for side in [-0.82, 0.82]:
		_add_box(ramp_body, Vector3(side, 0.13, 0.0), Vector3(0.12, 0.12, 12.0), materials["train_trim"])
	_clear_ramp_lane_obstacles(ramp_body)


func _clear_ramp_lane_obstacles(ramp: StaticBody3D) -> void:
	var train_z: float = ramp.get_meta("train_z")
	var ramp_start_z := train_z + TRAIN_HALF_LENGTH - 1.5
	var ramp_end_z := train_z + TRAIN_HALF_LENGTH + TRAIN_RAMP_LENGTH + 1.5
	var ramp_lane: int = ramp.get_meta("lane")
	for group_name in ["tree_obstacles", "slide_gates", "jump_barriers"]:
		for obstacle in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(obstacle):
				continue
			if absf(obstacle.global_position.x - LANES[ramp_lane]) > 1.2:
				continue
			if obstacle.global_position.z >= ramp_start_z and obstacle.global_position.z <= ramp_end_z:
				if pending_barriers.has(obstacle):
					pending_barriers.erase(obstacle)
				obstacle.queue_free()


func _is_on_train_ramp(parent: Node3D, obstacle_lane: int, z: float) -> bool:
	var obstacle_world_z := parent.to_global(Vector3(LANES[obstacle_lane], 0.0, z)).z
	for ramp in get_tree().get_nodes_in_group("train_ramps"):
		if not is_instance_valid(ramp) or int(ramp.get_meta("lane")) != obstacle_lane:
			continue
		var train_z: float = ramp.get_meta("train_z")
		var ramp_start_z := train_z + TRAIN_HALF_LENGTH
		var ramp_end_z := ramp_start_z + TRAIN_RAMP_LENGTH
		if obstacle_world_z >= ramp_start_z - 1.5 and obstacle_world_z <= ramp_end_z + 1.5:
			return true
	return false


func _add_barrier(parent: Node3D, obstacle_lane: int, z: float) -> void:
	if _is_on_train_ramp(parent, obstacle_lane, z):
		return
	var area := Area3D.new()
	area.name = "JumpBarrier"
	area.add_to_group("jump_barriers")
	area.position = Vector3(LANES[obstacle_lane], 0.0, z)
	area.collision_layer = 0
	area.collision_mask = 1
	parent.add_child(area)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.65, 1.35, 0.85)
	shape_node.shape = shape
	shape_node.position.y = 0.68
	area.add_child(shape_node)
	var barrier_scene := load("res://assets/kenney_city_roads/construction-barrier.glb") as PackedScene
	var barrier_model := barrier_scene.instantiate() as Node3D
	area.add_child(barrier_model)
	area.body_entered.connect(_on_obstacle_hit.bind(area))


func _add_jump_gate(parent: Node3D, obstacle_lane: int, z: float) -> void:
	if _is_on_train_ramp(parent, obstacle_lane, z):
		return
	var area := Area3D.new()
	area.name = "JumpGate"
	area.add_to_group("jump_barriers")
	area.position = Vector3(LANES[obstacle_lane], 0.0, z)
	area.collision_layer = 0
	area.collision_mask = 1
	parent.add_child(area)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.0, 0.8)
	shape_node.shape = shape
	shape_node.position.y = 0.5
	area.add_child(shape_node)
	var hurdle_scene := load("res://assets/community/hurdle.glb") as PackedScene
	var hurdle_visual := hurdle_scene.instantiate() as Node3D
	hurdle_visual.name = "JumpGateVisual"
	hurdle_visual.scale = Vector3.ONE * 0.00000215
	hurdle_visual.position = Vector3(1.997, 0.856, -2.072)
	area.add_child(hurdle_visual)
	area.body_entered.connect(_on_obstacle_hit.bind(area))


func _add_tree_obstacle(parent: Node3D, obstacle_lane: int, z: float) -> void:
	if _is_on_train_ramp(parent, obstacle_lane, z):
		return
	var area := Area3D.new()
	area.name = "TreeObstacle"
	area.add_to_group("tree_obstacles")
	area.position = Vector3(LANES[obstacle_lane], 0.0, z)
	area.collision_layer = 0
	area.collision_mask = 1
	parent.add_child(area)

	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.95, 4.2, 1.15)
	shape_node.shape = shape
	shape_node.position.y = 2.1
	area.add_child(shape_node)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.24
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 2.0
	trunk_mesh.radial_segments = 7
	var trunk := MeshInstance3D.new()
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.0
	trunk.material_override = materials["tree_trunk"]
	area.add_child(trunk)
	for tier in range(3):
		var canopy_mesh := CylinderMesh.new()
		canopy_mesh.top_radius = 0.0
		canopy_mesh.bottom_radius = 0.95 - float(tier) * 0.2
		canopy_mesh.height = 1.6
		canopy_mesh.radial_segments = 7
		var canopy := MeshInstance3D.new()
		canopy.mesh = canopy_mesh
		canopy.position.y = 1.65 + float(tier) * 0.85
		canopy.material_override = materials["tree_leaves"]
		area.add_child(canopy)
	area.body_entered.connect(_on_obstacle_hit.bind(area))


func _add_overhead(parent: Node3D, obstacle_lane: int, z: float) -> void:
	if _is_on_train_ramp(parent, obstacle_lane, z):
		return
	var area := Area3D.new()
	area.name = "SlideGate"
	area.add_to_group("slide_gates")
	area.position = Vector3(LANES[obstacle_lane], 0.0, z)
	area.collision_layer = 0
	area.collision_mask = 1
	parent.add_child(area)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 2.2, 0.9)
	shape_node.shape = shape
	shape_node.position.y = 2.25
	area.add_child(shape_node)
	var gate_scene := load("res://assets/community/slide_gate.glb") as PackedScene
	var gate_visual := gate_scene.instantiate() as Node3D
	gate_visual.name = "SlideGateVisual"
	gate_visual.scale = Vector3.ONE * 3.0
	gate_visual.position = Vector3(0.078, 1.821, -0.086)
	area.add_child(gate_visual)
	area.body_entered.connect(_on_obstacle_hit.bind(area))


func _add_coin_line(parent: Node3D, coin_lane: int, z: float) -> void:
	for i in range(5):
		var area := Area3D.new()
		area.name = "Coin"
		area.add_to_group("coins")
		area.position = Vector3(LANES[coin_lane], 1.15, z - i * 1.5)
		area.collision_layer = 0
		area.collision_mask = 1
		parent.add_child(area)
		var shape_node := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.55
		shape_node.shape = shape
		area.add_child(shape_node)
		var coin_mesh := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.22
		mesh.outer_radius = 0.38
		mesh.rings = 8
		mesh.ring_segments = 16
		coin_mesh.mesh = mesh
		coin_mesh.material_override = coin_material
		coin_mesh.rotation.x = deg_to_rad(90)
		area.add_child(coin_mesh)
		area.body_entered.connect(_on_coin_collected.bind(area))


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, collider := false) -> void:
	if collider:
		var body := StaticBody3D.new()
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0
		parent.add_child(body)
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
		var mesh_instance := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		body.add_child(mesh_instance)
	else:
		var mesh_instance := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh_instance.mesh = mesh
		mesh_instance.position = pos
		mesh_instance.material_override = material
		parent.add_child(mesh_instance)


func _add_sphere(parent: Node3D, pos: Vector3, radius: float, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)


func _set_sliding(value: bool) -> void:
	if not value and _overlaps_slide_gate():
		slide_time = 0.12
		return
	sliding = value
	slide_time = 0.85 if value else 0.0
	if not is_instance_valid(player_shape):
		return
	var capsule := player_shape.shape as CapsuleShape3D
	capsule.height = 1.0 if value else 2.0
	player_shape.position.y = 0.5 if value else 1.0
	player_skin.rotation.x = deg_to_rad(-55.0) if value else 0.0
	player_skin.position.y = RUNNER_VISUAL_BASE_Y + (0.1 if value else 0.0)


func _overlaps_slide_gate() -> bool:
	if not is_instance_valid(player):
		return false
	for gate in get_tree().get_nodes_in_group("slide_gates"):
		if is_instance_valid(gate) and gate.overlaps_body(player):
			return true
	return false


func _update_segments() -> void:
	if player.position.z < next_segment_z + SEGMENT_LENGTH * (SEGMENT_COUNT - 2):
		_add_segment(next_segment_z)
		next_segment_z -= SEGMENT_LENGTH
	while segments.size() > SEGMENT_COUNT:
		var old: Node3D = segments.pop_front() as Node3D
		old.queue_free()


func _on_train_hit(body: Node3D, train: Area3D) -> void:
	if body != player or not running or start_grace_time > 0.0 or not train.overlaps_body(player):
		return
	if riding_train and player.position.y >= TRAIN_DECK_HEIGHT - 0.4:
		ride_train_end_z = minf(ride_train_end_z, train.global_position.z - TRAIN_HALF_LENGTH)
		player.position.y = TRAIN_DECK_HEIGHT + 0.05
		player.velocity.y = 0.0
		return
	if riding_ramp and train.get_meta("boardable", false) and absf(train.global_position.z - ramp_train_z) <= 1.0:
		return
	if train_jump_grace_time > 0.0:
		return
	_finish_run("You were hit by a train.")


func _on_obstacle_hit(body: Node3D, obstacle: Area3D) -> void:
	if body != player or not running or start_grace_time > 0.0 or not obstacle.overlaps_body(player):
		return
	if obstacle.is_in_group("jump_barriers"):
		pending_barriers[obstacle] = false
		return
	if obstacle.is_in_group("tree_obstacles"):
		_finish_run("You hit a tree. Trees can't be jumped over—switch lanes.")
		return
	_finish_run("You hit a low gate. Slide beneath it or switch lanes next time.")


func _on_coin_collected(body: Node3D, coin: Area3D) -> void:
	if body != player or not running or not is_instance_valid(coin):
		return
	coins += 1
	run_coins += 1
	coin_sound_player.play()
	coin.queue_free()


func _finish_run(reason: String = "Run ended.") -> void:
	if game_over:
		return
	running = false
	game_over = true
	Engine.time_scale = 1.0
	revive_slowmo_remaining = 0.0
	start_grace_time = 0.0
	revive_status_panel.visible = false
	music_player.stop()
	death_reason = reason
	var revive_hint := "A revive costs %d coins; unspent balance carries into your next run." % REVIVE_COST
	if revived_this_run:
		revive_hint = "Your one revive was used; any remaining coins are lost when you start a new run."
	elif coins < REVIVE_COST:
		revive_hint = "Collect %d more coins to unlock a revive." % (REVIVE_COST - coins)
	var message := "CAUSE: %s\n\nSCORE  %d     •     DISTANCE  %d m     •     RUN COINS  %d     •     BANK  %d\n\n%s" % [death_reason, score, int(distance), run_coins, coins, revive_hint]
	_show_overlay("WIPEOUT!", message, "RUN IT BACK", true, true, "THE CITY GOT YOU  //  ONE MORE SHOT?")


func _on_quit_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		_setup_input()


func _setup_input() -> void:
	_add_action("lane_left", [KEY_LEFT, KEY_A])
	_add_action("lane_right", [KEY_RIGHT, KEY_D])
	_add_action("jump", [KEY_SPACE, KEY_UP, KEY_W])
	_add_action("slide", [KEY_DOWN, KEY_S, KEY_SHIFT])


func _add_action(action: StringName, keys: Array[int]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
