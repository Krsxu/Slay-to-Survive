extends SceneTree
const Game = preload("res://watch.gd")

func brute_contacts(game: Game, shot: Game.Shot, start: Vector2) -> Array[Game.Foe]:
	game.indexing = false
	var result := game.shot_contacts(shot,start)
	game.indexing = true
	return result

func _initialize() -> void:
	seed(7351)
	var game := Game.new()
	for i in 135:
		game.add_foe(Game.Foe.new(Vector2(randf_range(-600,600),randf_range(-400,400)),Game.Kind.MELEE,100,40,6 if i%7 else 54))
	game.begin_foe_queries()
	for i in 2000:
		var at := Vector2(randf_range(-640,640),randf_range(-450,450))
		var end := at + Vector2.from_angle(randf()*TAU)*randf_range(0,800)
		var shot := Game.Shot.new(end,Vector2.ZERO,5)
		if i%3 == 0: shot.excluded = game.foes[i%game.foes.size()]
		if i%5 == 0: shot.hits.append(game.foes[(i+1)%game.foes.size()])
		assert(game.shot_contacts(shot,at) == brute_contacts(game,shot,at),"spatial contact order differs")
		if i%7 == 0:
			var foe: Game.Foe = game.foes[i%game.foes.size()]
			game.move_foe(foe,end)
		if i%31 == 0:
			var foe: Game.Foe = game.foes[0]
			game.remove_foe(foe)
			assert(not game.has_foe(foe))
			game.add_foe(Game.Foe.new(at,Game.Kind.ELITE,100,40,11))
	# Stacked contacts must preserve the same tie order as the original sorting path.
	for foe in game.foes: game.move_foe(foe,Vector2(-32,-32))
	var shot := Game.Shot.new(Vector2(-32,-32),Vector2.ZERO,5)
	assert(game.shot_contacts(shot,shot.pos) == brute_contacts(game,shot,shot.pos))
	game.clear_foes()
	assert(game.nearby_foes(Vector2.ZERO,100).is_empty())
	game.end_foe_queries()
	game.free()
	print("PASS: 2000 indexed/swept contact comparisons, negative cells, large bodies, moves, removals, additions, ties and clear")
	quit()
