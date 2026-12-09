extends "res://smoke_test.gd"
const Target=preload("res://balance/trial/target.gd")
var rapid_variant:=false
func measure(cards: Array, stage_number: int, count: int, test_seed: int) -> float:
	seed(test_seed)
	var g := Target.new()
	g.locked_rapid = rapid_variant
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
	var args:=OS.get_cmdline_user_args()
	rapid_variant=args[0]=="rapid"
	var test_seed:=int(args[1])
	var builds={
		"blood":[118,51,1],
		"blood_rapid":[118,330,51],
		"laser":[68,51,1],
		"laser_rapid":[68,330,51],
		"seven_rapid":[68,1,51,330,118,245,104],
		"eleven_rapid":[68,1,51,330,118,245,104,182,618,48,5],
		"eleven_locked":[118,68,5,182,245,104,150,12,618,48,1],
	}
	for name in builds:
		var cards:Array=builds[name]
		print("RESULT ",JSON.stringify([args[0],test_seed,name,cards,measure(cards,3,1,test_seed),measure(cards,3,5,test_seed)]))
	quit()
