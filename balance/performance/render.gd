extends SceneTree
const Game = preload("res://watch.gd")
const Loadout = preload("res://balance/performance/loadout.gd")
var samples: Array[float] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game := current_scene as Game
	game.set_physics_process(false)
	seed(5727)
	if not Loadout.equip(game, [118,68,182,245,104,150,618,5,48,1,330]):
		push_error("Invalid blood beam / piercing laser benchmark loadout")
		quit(1)
		return
	game.phase = Game.Phase.PLAY
	game.spawn_left = INF
	game.next_level_pick = INF
	game.hp = 1000000
	game.max_hp = 1000000
	for i in 132:
		game.foes.append(Game.Foe.new(Vector2(-280+(i%27)*21,-140+(i/27)*35),Game.Kind.MELEE,10000000,45,6))
	for mode in ["battle", "inventory"]:
		samples.clear()
		game.menu_open = mode == "inventory"
		var calls := 0.0
		var over_budget := 0
		var over_two_frames := 0
		for frame in 420:
			var start := Time.get_ticks_usec()
			if not game.menu_open: game.step(1.0/60,Vector2.from_angle(frame*.015))
			await process_frame
			if frame >= 120:
				samples.append(float(Time.get_ticks_usec()-start)/1000)
				if samples[-1] > 1000.0 / 60: over_budget += 1
				if samples[-1] > 2000.0 / 60: over_two_frames += 1
				calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		samples.sort()
		print("RESULT ", JSON.stringify({
			"case": mode, "weapons": game.weapon_cooldowns.keys(), "samples": samples.size(),
			"over_16_67_ms": over_budget, "over_33_33_ms": over_two_frames,
			"frame_median_ms": samples[150], "frame_p95_ms": samples[285],
			"frame_p99_ms": samples[297], "draw_calls_mean": calls / samples.size()
		}))
	quit()
