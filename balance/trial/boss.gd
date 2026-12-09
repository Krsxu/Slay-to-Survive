extends "res://smoke_test.gd"
const Trial = preload("res://balance/trial/game.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for stage_number in [2,3]:
		var g := Trial.new()
		g.locked_rapid = args[0] == "rapid"
		g.stage = stage_number
		g.floor_levels = 3
		g.next_level_pick = INF
		seed(int(args[1]))
		var cards := [68,1,51,330,118,245,104]
		if stage_number == 3: cards.append_array([182,618,48,5])
		for id: int in cards:
			assert(g.can_grant(id))
			g.grant(id)
		g.dev_jump_to_boss(stage_number)
		var direction := Vector2.RIGHT
		bot_last_target = g.player
		for frame in 7200:
			if frame % 6 == 0: direction = steer_bot(g,direction)
			g.step(FRAME,direction)
			if g.phase != Game.Phase.PLAY: break
		print("RESULT ",JSON.stringify([args[0],int(args[1]),stage_number,g.phase,g.elapsed,g.hp,g.damage_events.size(),g.boss.hp if g.boss else 0]))
		g.free()
	quit()
