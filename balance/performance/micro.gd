extends SceneTree
const Game = preload("res://watch.gd")

func measure(label: String, work: Callable) -> void:
	for i in 10: work.call()
	var times: Array[float] = []
	for i in 50:
		var start := Time.get_ticks_usec()
		work.call()
		times.append(float(Time.get_ticks_usec()-start)/1000.0)
	times.sort()
	print(JSON.stringify({"case":label,"median_ms":times[25],"p95_ms":times[47]}))

func _initialize() -> void:
	for count in [30,135,540]:
		var game := Game.new()
		for i in count:
			var pos := Vector2(30+(i%27)*20, -170+(i/27)*20)
			game.foes.append(Game.Foe.new(pos,Game.Kind.MELEE,1000000,50,6))
		if game.has_method("begin_foe_queries"): game.begin_foe_queries()
		measure("foe_update_N%d"%count,func(): game.tick_foes(0.0))
		var probes: Array[Game.Shot] = []
		for i in 1000:
			var pos := Vector2((i*17)%600-30,(i*31)%350-170)
			var shot := Game.Shot.new(pos,Vector2.RIGHT*285,1)
			probes.append(shot)
		for bullets in [100,1000]:
			measure("contacts_N%d_P%d"%[count,bullets],func():
				for i in bullets: game.shot_contacts(probes[i],probes[i].pos-Vector2(5,0)))
		measure("nearest_N%d_Q100"%count,func():
			for i in 100: game.nearest(probes[i].pos))
		for i in 200: game.hazards.append({"kind":"fire","pos":probes[i].pos,"life":2.0,"power":4.0})
		measure("fire_N%d_Z200"%count,func(): game.tick_hazards(0.0))
		game.free()
	quit()
