extends "res://smoke_test.gd"
const Target = preload("res://balance/target.gd")
const BUILDS := {
	"beam_combo": [[118,68,5], [182,245,104,150], [12,618,48,1]],
	"split_combo": [[153,104,51], [182,69,1,150], [12,618,48,5]],
	"melee_combo": [[114,51,1], [182,579,245,150], [12,618,5,48]],
	"orbit_combo": [[172,51,1], [182,233,245,150], [12,618,5,48]],
	"survival_combo": [[108,25,51], [12,69,1,313], [182,150,618,48]],
	"rapid_combo": [[68,1,51], [330,118,245,104], [182,618,48,5]],
	"chain_combo": [[68,494,104], [182,245,150,51], [12,618,48,5]],
}

func measure(cards: Array, stage_number: int, count: int, test_seed: int) -> float:
	seed(test_seed)
	var g := Target.new()
	g.stage = stage_number
	g.next_level_pick = INF
	for id: int in cards:
		if id != 496: # Instant kills have no finite training-target DPS.
			assert(g.can_grant(id), "Build exceeds weapon limit or repeats a card")
			g.grant(id)
	var targets: Array[Game.Foe] = []
	for i in count:
		var foe := Game.Foe.new(Vector2(110, (i - (count - 1) * 0.5) * 22), Game.Kind.BOSS, 10000000, 0, 16)
		targets.append(foe)
		g.foes.append(foe)
	g.boss = targets[0]
	var total := 0.0
	var direction := Vector2.RIGHT
	bot_last_target = g.player
	seed(test_seed)
	for frame in 1200:
		if frame % 6 == 0: direction = steer_bot(g, direction)
		var before := 0.0
		for foe in targets: before += foe.hp
		g.step(FRAME, direction)
		var after := 0.0
		for foe in targets: after += foe.hp
		total += before - after
	assert(g.phase == Game.Phase.PLAY and is_equal_approx(g.elapsed, 20.0), "DPS window must complete without death or a phase change")
	assert(targets.all(func(foe): return foe.hp > 0), "DPS targets must survive the entire window")
	g.free()
	return total / 20.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var test_seed := int(args[0])
	var policy := args[1]
	var cards: Array = []
	for floor_number in range(1, 4):
		seed(test_seed * 10 + floor_number)
		if policy == "random" or policy == "priority":
			var owned := {}
			for id: int in cards: owned[id] = true
			var rolls := 3 if floor_number == 1 else 4
			for i in rolls:
				var offers := Items.draw(owned, floor_number > 1 and i == 0, floor_number - 1 if floor_number > 1 and i == 0 else floor_number)
				var pick := offers[0]
				if policy == "priority":
					for preferred in [118,68,182,395,114,331,4,12,330,245,2,153,51,1,25,108,313,11,494,48,150,244,28,618,104,224]:
						if preferred in offers:
							pick = preferred
							break
				cards.append(pick)
				owned[pick] = true
		elif BUILDS.has(policy):
			cards.append_array(BUILDS[policy][floor_number - 1])
		elif floor_number == 1:
			var weapon := int(policy)
			cards = [weapon,51,1] if weapon != 0 else [108,51,1]
		elif floor_number == 2:
			cards.append_array([182,104,245,150])
		else:
			cards.append_array([12,618,5,48])
		print("RESULT ", JSON.stringify([test_seed, policy, floor_number, cards.duplicate(), measure(cards,floor_number,1,test_seed), measure(cards,floor_number,5,test_seed)]))
	quit()
