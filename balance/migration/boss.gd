extends "res://smoke_test.gd"
const Builds = preload("res://balance/dps.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var test_seed := int(args[0])
	var route: String = args[1]
	var cards: Array = []
	for stage_number in [1,2,3]:
		cards.append_array(Builds.BUILDS[route][stage_number-1])
		var g := Game.new()
		seed(test_seed)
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
		print("RESULT ",JSON.stringify([test_seed,route,stage_number,cards.duplicate(),g.phase,g.elapsed,g.hp,g.boss.hp if g.boss else 0]))
		g.free()
	quit()
