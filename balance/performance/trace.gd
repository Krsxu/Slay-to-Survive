extends "res://smoke_test.gd"
const Builds = preload("res://balance/dps.gd")

const Loadout = preload("res://balance/performance/loadout.gd")

func _initialize() -> void:
	var routes := Builds.BUILDS.duplicate(true)
	routes["effects"] = [[149,309],[182,257,401,616],[12,104,48,5]]
	routes["status"] = [[207,579,231],[182,103,200,201],[12,228,596,494]]
	for route in routes:
		for stage_number in [1,2,3]:
			var game := Game.new()
			seed(5727)
			var cards: Array = []
			for stage_index in stage_number:
				cards.append_array(routes[route][stage_index])
			if not Loadout.equip(game, cards):
				push_error("Invalid loadout for %s, floor %d: %s" % [route, stage_number, cards])
				game.free()
				quit(1)
				return
			game.dev_jump_to_boss(stage_number)
			game.hp = 100000
			game.max_hp = 100000
			game.next_level_pick = INF
			for i in 40:
				game.foes.append(Game.Foe.new(Vector2((i%8)*35-120,(i/8)*40-80),Game.Kind.MELEE,50,50,6))
			for frame in 600:
				game.step(FRAME,Vector2.from_angle(frame*0.013))
				var state := [game.phase,game.hp,game.xp,game.kills,game.hit_count,game.player,game.burst_left,game.weapon_cooldowns,game.choices]
				var actors := []
				for foe in game.foes:
					actors.append([foe.pos,foe.hp,foe.velocity,foe.poison,foe.marked,foe.slow,foe.frozen,foe.charm,foe.confusion,foe.fear,foe.fire_next,foe.orbit_hits])
				var projectiles := []
				for shot in game.shots:
					projectiles.append([shot.pos,shot.vel,shot.power,shot.life,shot.returned,shot.shard,shot.hostile,shot.has_split,game.foes.find(shot.target),game.foes.find(shot.excluded)])
				var zones := []
				for zone in game.hazards:
					zones.append([zone.kind,zone.pos,zone.life,zone.get("power",0),zone.get("returned",false)])
				var visuals := []
				for fx in game.effects: visuals.append([fx.type,fx.pos,fx.vector,fx.radius,fx.life])
				print("TRACE ",route,"/",stage_number,"/",frame," ",JSON.stringify([state,actors,projectiles,zones,visuals]).sha256_text())
				if game.phase != Game.Phase.PLAY: break
			game.free()
	quit()
