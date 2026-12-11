extends SceneTree
const Game = preload("res://watch.gd")
const Loadout = preload("res://balance/performance/loadout.gd")
const FRAME := 1.0/60

func _initialize() -> void:
	for scenario in ["normal","split","beam_fire","orbit","boss3","stress"]:
		var game := Game.new()
		seed(5727)
		var cards: Array
		match scenario:
			"split", "stress": cards = [69,153,104,51,182,1,150,12,618,48,5]
			"beam_fire": cards = [118,68,182,104,224,494,616,245,150,618,5]
			"orbit": cards = [172,233,51,182,245,150,12,618,5,48,1]
			"boss3": cards = [68,118,330,182,245,104,150,618,5,48,1]
			_: cards = [68,51,1]
		if not Loadout.equip(game, cards):
			push_error("Invalid loadout for %s: %s" % [scenario, cards])
			game.free()
			quit(1)
			return
		game.hp = 1000000
		game.max_hp = 1000000
		game.next_level_pick = INF
		game.spawn_left = INF
		if scenario == "boss3":
			game.dev_jump_to_boss(3)
			game.boss.hp = 10000000
		else:
			for i in (540 if scenario == "stress" else 135):
				var pos := Vector2(-280+(i%27)*21,-140+(i/27)*16)
				game.foes.append(Game.Foe.new(pos,Game.Kind.MELEE,10000000,45,6))
		var samples: Array[float] = []
		var shots_total := 0
		var hazards_total := 0
		for frame in 720:
			var start := Time.get_ticks_usec()
			game.step(FRAME,Vector2.from_angle(frame*.015))
			var milliseconds := float(Time.get_ticks_usec()-start)/1000
			assert(game.phase == Game.Phase.PLAY)
			if frame >= 120:
				samples.append(milliseconds)
				shots_total += game.shots.size()
				hazards_total += game.hazards.size()
		samples.sort()
		print("RESULT ",JSON.stringify({"case":scenario,"median_ms":samples[300],"p95_ms":samples[570],"p99_ms":samples[594],"mean_shots":shots_total/600.0,"mean_hazards":hazards_total/600.0}))
		game.free()
	quit()
