extends SceneTree

const Game = preload("res://watch.gd")
const FRAME := 1.0 / 60.0
var failed := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game := current_scene as Game
	game.set_physics_process(false)
	game._physics_process(FRAME)
	expect(game.elapsed == 0.0, "the run waits for player input")
	var move := InputEventKey.new()
	move.physical_keycode = KEY_D
	move.pressed = true
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	game._physics_process(FRAME)
	move = move.duplicate()
	move.pressed = false
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	expect(game.player.x > 0.0 and game.elapsed > 0.0, "WASD starts the run and moves the player")
	game.player = Vector2.ZERO
	check_archer(game)
	check_combat(game)
	check_damage(game)
	check_upgrade(game)
	game.immunity = 0.0
	game.shield_charge = 0.0
	game.hurt(game.hp)
	expect(game.phase == Game.Phase.DEFEAT, "zero health ends the run")
	press(KEY_R)
	await scene_changed
	game = current_scene as Game
	game.set_physics_process(false)
	expect(game.level == 1 and game.hp == game.max_hp and game.elapsed == 0.0, "restart resets the run")
	play_full_run(game)
	if not failed:
		print("PASS: combat, damage, shield, healing, XP pause, restart and full boss run")
	quit(int(failed))


func check_archer(game: Game) -> void:
	var archer := Game.Foe.new(Vector2(300, 0), Game.Kind.ARCHER, 12, 39, 6)
	game.foes.assign([archer])
	archer.skill = 0.0
	game.tick_foes(FRAME)
	expect(archer.bow_draw_left == 0.0 and game.shots.is_empty(), "out-of-range archers hold their shot")
	game.player = Vector2(100, 0)
	game.tick_foes(FRAME)
	var planted := archer.pos
	var aim := archer.aim
	game.player.y += 60.0
	game.tick_foes(Game.BOW_DRAW_TIME - FRAME)
	expect(game.shots.is_empty() and archer.pos == planted and archer.aim == aim, "draw is visible and aim stays locked when the player sidesteps")
	game.tick_foes(FRAME * 2.0)
	expect(game.shots.size() == 1 and game.shots[0].vel.normalized().is_equal_approx(aim), "arrow follows the warned direction")
	game.shots.clear()
	archer.skill = 0.0
	game.tick_foes(FRAME)
	game.launch(archer)
	game.tick_foes(Game.BOW_DRAW_TIME)
	expect(archer.bow_draw_left == 0.0 and game.shots.is_empty(), "launching the archer interrupts the draw")
	game.tick_foes(1.28)
	expect(archer.bow_draw_left == Game.BOW_DRAW_TIME and game.shots.is_empty(), "landing starts a fresh warning before firing")
	game.foes.clear()
	game.player = Vector2.ZERO


func check_combat(game: Game) -> void:
	game.foes.clear()
	var near := Game.Foe.new(Vector2(42, 0), Game.Kind.MELEE, 20, 0.0, 6)
	var far := Game.Foe.new(Vector2(66, 0), Game.Kind.MELEE, 20, 0.0, 6)
	game.foes.assign([near, far])
	game.auto_attack()
	expect(game.wind_stacks == 1, "first successful slash gains one charge")
	game.auto_attack()
	expect(game.wind_stacks == 2, "second successful slash readies wind")
	game.auto_attack()
	game.tick_shots(0.27)
	expect(game.wind_stacks == 0 and near.lift > 0.0 and far.lift > 0.0, "third attack pierces and lifts both targets")
	game.tick_shots(FRAME)
	expect(near.hp == 14 and far.hp == 14, "a projectile hits each enemy at most once")

	game.foes.clear()
	game.shots.clear()
	game.spawn_left = 100.0
	game.wind_stacks = 2
	game.attack_left = game.attack_rate
	for offset: Vector2 in [Vector2(50, -35), Vector2(84, 35), Vector2(101, -34), Vector2(130, 36)]:
		game.foes.append(Game.Foe.new(offset, Game.Kind.MELEE, 15, 0.0, 6))
	press(KEY_SPACE)
	for frame in 12:
		game.step(FRAME, Vector2.ZERO)
	expect(game.dash_cooldown > 0.0 and game.player.x > 30.0, "space triggers a dash")
	expect(game.ultimates == 1 and game.ultimate_left > 0.0, "charged dash lifts a ring and triggers ultimate")
	for frame in 45:
		game.tick_player(FRAME, Vector2.ZERO)
	expect(game.foes.is_empty() and game.kills == 4, "ultimate damages its whole cluster")

	for frame in 225:
		game.tick_player(FRAME, Vector2.RIGHT)
	var hp_before := game.hp
	game.hurt(24)
	expect(game.shield_charge == 0.0 and game.hp == hp_before, "movement charges a shield that fully blocks a boss hit")
	expect(game.effects.back().type == &"shield", "a blocked hit shows shield feedback")


func check_damage(game: Game) -> void:
	expect(game.hp == 100 and game.max_hp == 100, "the player starts with 100 HP")
	for kind in [Game.Kind.MELEE, Game.Kind.ARCHER, Game.Kind.ELITE, Game.Kind.BOSS]:
		game.foes.assign([Game.Foe.new(game.player, kind, 20, 0.0, 6)])
		game.hp = 100
		game.immunity = 0.0
		game.tick_foes(FRAME)
		var expected := 84 if kind in [Game.Kind.ELITE, Game.Kind.BOSS] else 92
		expect(game.hp == expected, "contact damage matches the enemy kind")
		game.tick_foes(FRAME)
		expect(game.hp == expected and is_equal_approx(game.immunity, 0.73), "overlapping enemies respect the 0.73 second hit immunity")

	game.foes.clear()
	game.hp = 100
	game.immunity = 0.0
	game.shots.assign([Game.Shot.new(game.player - Vector2(2, 0), Vector2(142, 0), 1.0, false)])
	game.tick_shots(FRAME)
	expect(game.hp == 88 and game.shots.is_empty(), "an archer arrow costs 12 HP")

	var boss := Game.Foe.new(game.player, Game.Kind.BOSS, 20, 0.0, 6)
	game.hp = 100
	game.immunity = 0.0
	game.boss_mark = game.player
	game.boss_windup = FRAME
	game.tick_boss(boss, FRAME)
	expect(game.hp == 76, "the boss blast costs 24 HP")
	game.immunity = 0.0
	game.boss_mark = game.player + Vector2(53, 0)
	game.boss_windup = FRAME
	game.tick_boss(boss, FRAME)
	expect(game.hp == 76, "stepping outside the boss blast avoids damage")


func check_upgrade(game: Game) -> void:
	game.gems.clear()
	expect(game.xp_target() == 5, "the first upgrade needs 5 XP")
	game.xp = game.xp_target() - 1
	game.gems.append(Game.Gem.new(game.player, 3))
	game.tick_gems(FRAME)
	expect(game.phase == Game.Phase.LEVEL and game.xp == 2 and game.choices.size() == 3, "XP opens a three-choice card screen with overflow")
	var before := game.elapsed
	game._physics_process(0.25)
	expect(game.elapsed == before, "upgrade screen freezes the simulation")
	var reach_before := game.reach
	game.hp = 60
	press(KEY_2)
	expect(game.phase == Game.Phase.PLAY and game.reach > reach_before and game.level == 2, "applying a card resumes play")
	expect(game.hp == 70, "every upgrade heals 10 HP")
	expect(game.xp_target() == 15, "the second upgrade needs 15 XP")
	game.gems.append(Game.Gem.new(game.player, 41))
	game.tick_gems(FRAME)
	expect(game.phase == Game.Phase.LEVEL and game.xp == 28 and game.elapsed == before, "filled XP opens choices without a timer")
	game.choices[0] = 5
	press(KEY_1)
	expect(game.phase == Game.Phase.LEVEL and game.level == 3 and game.xp == 3, "enough overflow XP opens the next earned choice")
	expect(game.max_hp == 115 and game.hp == 95, "vitality adds 15 max HP and heals an extra 15 HP")
	game.hp = 112
	game.choices[0] = 0
	press(KEY_1)
	expect(game.phase == Game.Phase.PLAY and game.level == 4 and game.xp_target() == 35, "spending earned choices resumes combat")
	expect(game.hp == 115, "healing stops at the new maximum")


func play_full_run(game: Game) -> void:
	seed(379)
	var saw_archer := false
	var saw_elite := false
	var boss_entry_hp := -1
	var upgrade_times: Array[float] = []
	for frame in 6600:
		var point := Vector2.from_angle(game.elapsed * 0.87) * 128.0
		if game.boss != null:
			point = game.boss.pos + Vector2.from_angle(game.elapsed * 1.4) * 60.0
		var direction := game.player.direction_to(point)
		var cluster := 0
		var danger := 0
		for foe in game.foes:
			saw_archer = saw_archer or foe.kind == Game.Kind.ARCHER
			saw_elite = saw_elite or foe.kind == Game.Kind.ELITE
			var distance := foe.pos.distance_to(game.player)
			cluster += int(distance < 76.0)
			danger += int(distance < 20.0 and foe.lift <= 0.0)
		if (game.wind_stacks == 2 and cluster >= 3) or danger >= 2:
			game.start_dash(direction)
		game.step(FRAME, direction)
		if boss_entry_hp < 0 and game.boss != null:
			boss_entry_hp = game.hp
		if game.phase == Game.Phase.LEVEL:
			upgrade_times.append(game.elapsed)
			for upgrade in [3, 1, 2, 5, 4, 0]:
				var card := game.choices.find(upgrade)
				if card >= 0:
					press(KEY_1 + card)
					break
		if game.phase in [Game.Phase.VICTORY, Game.Phase.DEFEAT]:
			break
	expect(saw_archer and saw_elite, "the run introduces ranged and elite enemies")
	expect(game.phase == Game.Phase.VICTORY and game.elapsed >= Game.RUN_LENGTH, "a normal run can beat its timed boss")
	expect(not upgrade_times.is_empty() and upgrade_times[0] < 15.0, "the opening gives an early upgrade")
	var pre_boss_upgrades := 0
	for time in upgrade_times:
		pre_boss_upgrades += int(time < Game.RUN_LENGTH)
	expect(pre_boss_upgrades >= 3 and pre_boss_upgrades <= 5, "the reference run has room to play between upgrades")
	print("Upgrade times: ", upgrade_times.map(func(time: float) -> float: return snappedf(time, 0.1)))
	print("Full run: %.1f seconds, %d kills, level %d, %d ultimates" % [game.elapsed, game.kills, game.level, game.ultimates])
	print("HP at boss spawn: %d. Final HP: %d / %d." % [boss_entry_hp, game.hp, game.max_hp])


func press(key: Key) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = key
	input.pressed = true
	root.push_input(input, true)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
