extends "res://smoke_test.gd"
func _initialize() -> void:
	var args=OS.get_cmdline_user_args()

	var g:=Game.new()


	for at in Game.START_FOES:g.foes.append(Game.Foe.new(at,Game.Kind.MELEE,10,37,6))
	seed(int(args[1]))
	var picks=[]
	var random_pick := args.size()>2 and args[2]=="random"
	var bosses=[]
	var rewards=[]
	var entry=0.0
	var direction:=Vector2.RIGHT
	for frame in 60000:
		if frame % 6 == 0:direction=steer_bot(g,direction)
		g.step(1.0/60,direction)
		if g.phase in [Game.Phase.REWARD,Game.Phase.LEVEL]:
			var pick := 0
			for preferred in [118,68,182,395,114,331,4,12,330,245,2,153,51,1,25,108,313,11,494,48,150,244,618,104,224]:
				if preferred in g.choices and not random_pick:
					pick = g.choices.find(preferred)
					break
			if g.phase==Game.Phase.LEVEL:
				picks.append([g.stage,g.elapsed,g.elapsed-entry,g.choices[pick]])
				take_offer(g, pick)
				if g.boss:bosses.append([g.stage,g.elapsed,g.elapsed-entry,g.hp,g.xp])
			else:
				rewards.append([g.stage,g.elapsed,g.hp])
				take_offer(g, pick)
				entry=g.elapsed
		if g.phase in [Game.Phase.DEFEAT,Game.Phase.VICTORY]:break
	print("RESULT ",JSON.stringify([args,g.phase,g.elapsed,picks,bosses,rewards,g.stage]))
	g.free()
	quit()
