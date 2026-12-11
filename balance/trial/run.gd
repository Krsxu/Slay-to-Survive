extends "res://smoke_test.gd"
const Trial=preload("res://balance/trial/game.gd")

# Fixed heuristic shared by all four variants, based on the current inventory.
func select_card(g: Game) -> int:
	var best := -INF
	var selected := 0
	var offensive := 0
	for id: int in g.owned:
		if Items.WEAPONS.has(id) or id in [51,1,182,4,12,244,494]: offensive += 1
	for index in g.choices.size():
		var id: int = g.choices[index]
		var score := 20.0
		if id in [51,1,120,121,101]: score = 55
		if id in [182,12,4]: score = 95
		if id in [118,395,114,149]: score = 85
		if id in [68,69,579,233,172]: score = 65
		if id in [73,207,57]: score = 40
		if id in [150,618,244,494]: score = 55
		if id in [48,5,104,224]:
			score = 65 if g.owned.has(68) or g.owned.has(118) or g.owned.has(395) else 35
		if id == 245: score = 65 if g.weapon_cooldowns.size() >= 2 else 45
		if id in [2,153]:
			score = 60 if g.owned.has(104) or g.owned.has(224) or g.owned.has(395) else 25
		if id == 330: score = 90 if g.owned.has(118) or g.owned.has(68) else 20
		if id == 68 and g.owned.has(118): score = 90
		if id == 118 and g.owned.has(68): score = 95
		if id in [108,25,129,313,11]:
			score = 60 if offensive >= 2 else 15
			if g.hp < g.max_hp * 0.45: score += 45
			if id == 108: score += 10
		if score > best:
			best = score
			selected = index
	return selected

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var g := Trial.new()
	g.staged_hp = args[0] in ["hp","both"]
	g.locked_rapid = args[0] in ["rapid","both"]
	for at in Game.START_FOES:g.foes.append(Game.Foe.new(at,Game.Kind.MELEE,10,37,6))
	seed(int(args[1]))
	var direction := Vector2.RIGHT
	bot_last_target = g.player
	var picks := []
	var bosses := []
	var rewards := []
	var samples := []
	var entry := 0.0
	for frame in 36000:
		if frame % 6 == 0: direction = steer_bot(g,direction)
		g.step(FRAME,direction)
		if frame % 30 == 0: samples.append([g.stage,g.elapsed,g.foes.size(),g.boss != null])
		if g.phase in [Game.Phase.LEVEL,Game.Phase.REWARD]:
			var pick := select_card(g)
			if g.phase == Game.Phase.LEVEL:
				picks.append([g.stage,g.elapsed,g.elapsed-entry,g.choices[pick],g.choices.duplicate()])
				take_offer(g, pick)
				if g.boss: bosses.append([g.stage,g.elapsed,g.elapsed-entry,g.hp,g.owned.keys()])
			else:
				rewards.append([g.stage,g.elapsed,g.hp,g.choices[pick]])
				take_offer(g, pick)
				entry = g.elapsed
		if g.phase in [Game.Phase.VICTORY,Game.Phase.DEFEAT]: break
	var waves := []
	for wave in g.wave_records:
		waves.append([wave[0],wave[1],wave[2].size(),wave[3]])
	print("RESULT ",JSON.stringify({"variant":args[0],"seed":int(args[1]),"phase":g.phase,"elapsed":g.elapsed,"stage":g.stage,"picks":picks,"bosses":bosses,"rewards":rewards,"samples":samples,"damage":g.damage_events,"waves":waves,"timeout":g.phase not in [Game.Phase.VICTORY,Game.Phase.DEFEAT]}))
	g.free()
	quit()
