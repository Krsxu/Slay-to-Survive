extends SceneTree
const Trial = preload("res://balance/trial/game.gd")

func _initialize() -> void:
	var g := Trial.new()
	g.staged_hp = true
	for stage_number in range(1,4):
		g.stage = stage_number
		for progress in range(3):
			g.floor_levels = progress
			var scale: float = [1.0,1.3,1.6][progress]
			g.spawn_count = 0
			assert(is_equal_approx(g.make_leader(Vector2.ZERO).hp, g.LEADER_HP[stage_number-1]*scale))
			g.spawn_count = 8
			assert(is_equal_approx(g.make_leader(Vector2.ZERO).hp, g.ELITE_HP[stage_number-1]*scale))
			assert(g.make_boss().hp == [500,1500,3500][stage_number-1])
	g.grant(118)
	g.grant(330)
	assert(not g.weapon_is_charged(118))
	g.locked_rapid = true
	assert(g.weapon_is_charged(118))
	assert(is_equal_approx(g.weapon_interval(118),0.25))
	assert(is_equal_approx(g.damage(),0.7))
	g.burst_left = 9
	g.burst_timer = 0
	g.burst_directions.assign([Vector2.RIGHT])
	g.tick_blood_burst()
	assert(g.burst_left == 8 and g.burst_directions == [Vector2.RIGHT])
	assert(is_equal_approx(g.burst_timer,1.0/60))
	g.free()
	print("TRIAL CHECKS PASSED")
	quit()
