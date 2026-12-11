extends "res://smoke_test.gd"

# Run paired fights against real bosses with exactly one card changed.
class Probe extends Game:
	var burn_damage := 0.0
	var peak := 0
	var burning := false

	func tick_cooker(delta: float) -> void:
		burning = true
		super.tick_cooker(delta)
		burning = false

	func hit(foe: Foe, amount: float) -> void:
		var record := burning and foe == boss
		var before := foe.hp
		super.hit(foe, amount)
		if record:
			burn_damage += before - maxf(0, foe.hp)
			peak = maxi(peak, foe.cooker_stacks)


func _initialize() -> void:
	print("floor,seed,steering,cooker,result,seconds,player_hp,boss_hp,peak_stacks,boss_burn_damage")
	for floor_number in [2,3]:
		for test_seed in [104,731,5727]:
			for orbit in [false,true]:
				for equipped in [false,true]:
					fight(floor_number, test_seed, orbit, equipped)
	quit()


func fight(floor_number: int, test_seed: int, orbit: bool, equipped: bool) -> void:
	var g := Probe.new()
	seed(test_seed)
	for id in [579,25,51,1,108]: g.grant(id)
	if equipped: g.grant(331)
	g.dev_jump_to_boss(floor_number)
	var enemy := g.boss
	var direction := Vector2.RIGHT
	bot_last_target = g.player
	for frame in 7200:
		if frame % 6 == 0:
			if orbit:
				var offset := g.player - enemy.pos
				var normal := offset.normalized()
				var correction := clampf((enemy.body + 45 - offset.length()) / 18, -2, 2)
				direction = (normal.orthogonal() + normal * correction).normalized()
			else:
				direction = steer_bot(g, direction)
		g.step(FRAME, direction)
		if g.phase != Game.Phase.PLAY: break
	var result := "won" if g.phase in [Game.Phase.REWARD, Game.Phase.VICTORY] else ("lost" if g.phase == Game.Phase.DEFEAT else "timeout")
	print("%d,%d,%s,%s,%s,%.2f,%d,%.1f,%d,%.2f" % [floor_number,test_seed,"orbit" if orbit else "dodge",equipped,result,g.elapsed,g.hp,maxf(0,enemy.hp),g.peak,g.burn_damage])
	g.free()
