extends SceneTree

const Game = preload("res://watch.gd")
const Items = preload("res://items.gd")
const FRAME := 1.0 / 60
var failed := false


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)


func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	seed(104)
	var game := current_scene as Game
	game.set_physics_process(false)
	game._physics_process(FRAME)
	expect(game.elapsed == 0 and game.hp == 100 and game.weapon_cooldowns.keys() == [0], "opening state")
	game.phase = Game.Phase.TITLE
	game.start_run()
	expect(game.phase == Game.Phase.PLAY, "title screen starts the run")
	game.elapsed = 1.0
	game.menu_open = true
	game._physics_process(FRAME)
	expect(is_equal_approx(game.elapsed, 1.0), "status panel pauses combat")
	game.menu_open = false
	game._physics_process(FRAME)
	expect(game.elapsed > 1.0, "closing the status panel resumes combat")
	game.elapsed = 0.0
	press(KEY_SPACE)
	for i in 11: game.step(FRAME, Vector2.ZERO)
	expect(is_equal_approx(game.player.x, 80) and game.immunity > 0, "80 px dash and immunity")
	game.hurt(50)
	expect(game.hp == 100, "dash avoids damage")
	game.immunity = 0
	game.hurt(17)
	game.hurt(17)
	expect(game.hp == 83, "integer damage and immunity")
	game.xp = 15
	game.check_level()
	expect(game.phase == Game.Phase.PLAY, "the three starting enemies do not interrupt the opening")
	game.xp = game.xp_target() + 2
	game.check_level()
	var time := game.elapsed
	game.step(0.1, Vector2.RIGHT)
	expect(game.phase == Game.Phase.LEVEL and game.elapsed == time and game.xp == 2, "XP pause with overflow")
	press(KEY_1)
	expect(game.level == 2 and game.owned.size() == 1 and game.hp >= 100, "keyboard choice and healing")
	game.immunity = 0
	game.hurt(1000)
	expect(game.phase == Game.Phase.DEFEAT, "defeat")
	press(KEY_R)
	await scene_changed
	game = current_scene as Game
	game.set_physics_process(false)
	expect(game.elapsed == 0 and game.owned.is_empty() and game.hp == 100 and game.weapon_cooldowns.keys() == [0], "restart")
	await test_dev_panel(game)
	game = current_scene as Game
	game.set_physics_process(false)
	test_pools()
	test_combat()
	test_pistol_range()
	test_homing_upgrade()
	test_wave_size()
	test_enemy_scaling()
	test_boss_opening()
	test_boss_kinds()
	test_boss_immunity()
	test_orbit_volley()
	test_omen_heal()
	test_diagonal_volley()
	test_laser_refraction()
	test_four_beam_volley()
	test_planet_reach()
	test_recipes()
	play_run(game)
	if not failed: print("PASS: equipment, combat, rewards, XP, HP, dash, restart, and a scripted run")
	quit(int(failed))


func test_dev_panel(game: Game) -> void:
	var dev = game.get_node("DevPanel")
	press(KEY_F2)
	expect(paused and dev.panel.visible and dev.catalog.item_count == Items.CARDS.size(), "F2 pauses and opens the full catalog")
	for id in [68, 149, 114, 48]:
		dev.search.text = str(id)
		dev.search.text_changed.emit(str(id))
		expect(dev.selected_id() == id, "ID search selects the matching card")
		if id == 114:
			expect(dev.add_button.disabled, "full weapon slots are shown")
		else:
			dev.add_button.pressed.emit()
			expect(game.owned.has(id) and dev.add_button.disabled, "catalog grants once")
	expect(game.weapon_cooldowns.keys() == [0,68,149] and game.level == 1, "combo setup does not advance a level")
	game.hp = 50
	game.xp = 6
	dev.level_button.pressed.emit()
	expect(game.level == 2 and game.hp == 67 and game.xp == 6, "manual level retains XP and heals")
	game.xp = game.xp_target()
	game.check_level()
	dev.search.text = "厚土心"
	dev.search.text_changed.emit("厚土心")
	dev.add_button.pressed.emit()
	expect(game.level == 3 and game.owned.has(25) and game.phase == Game.Phase.PLAY, "override a pending upgrade with a catalog item")
	for i in 4: dev.level_button.pressed.emit()
	expect(game.boss != null and dev.level_button.disabled, "sixth upgrade starts boss and locks leveling")
	press(KEY_ESCAPE)
	expect(not paused and not dev.panel.visible, "Esc resumes combat")
	press(KEY_F2)
	dev.get_node("%Restart").pressed.emit()
	await scene_changed
	game = current_scene as Game
	expect(paused and game.level == 1 and game.owned.is_empty() and game.weapon_cooldowns.keys() == [0], "new test run starts with a clean loadout")
	press(KEY_ESCAPE)
	var exhausted := {}
	for id: int in Items.CARDS: exhausted[id] = true
	expect(Items.draw(exhausted, false, 1).is_empty() and Items.draw(exhausted, true, 1).is_empty(), "empty catalog does not stall future upgrades")


func test_pools() -> void:
	expect(Items.CARDS.size() == 61, "61 cards")
	for i in 3:
		expect(Items.POOLS[i].size() == [31,20,10][i], "tier inventory")
	for id: int in Items.CARDS:
		expect(Items.tier(id) >= 0, "card appears in pool")
		expect(not Items.type_label(id).is_empty(), "card has a type label: %d" % id)
		expect(Items.type_label(id).begins_with("武器") == Items.WEAPONS.has(id), "weapon label matches equip behavior")
	for trial in 100:
		var owned := {}
		for stage in range(1, 4):
			for roll_index in range(Game.FLOOR_LEVELS + 1):
				var reward := roll_index == Game.FLOOR_LEVELS
				var cards := Items.draw(owned, reward, stage)
				expect(cards.size() == 3, "three choices even at full capacity")
				var weapon_count := 1
				for id: int in owned:
					weapon_count += int(Items.WEAPONS.has(id))
				var seen := {}
				var pick := cards[0]
				for id in cards:
					expect(not seen.has(id) and not owned.has(id), "distinct unowned choices")
					expect(weapon_count < Items.WEAPON_LIMIT or not Items.WEAPONS.has(id), "full slots exclude weapons")
					if reward: expect(Items.tier(id) == 2, "boss offers gold only")
					if Items.tier(id) > Items.tier(pick): pick = id
					seen[id] = true
				owned[pick] = true
		expect(owned.size() == 3 * (Game.FLOOR_LEVELS + 1), "complete run inventory")


func test_combat() -> void:
	for id in [0] + Items.WEAPONS.keys():
		var game := Game.new()
		if id != 0: game.grant(id)
		var foe := Game.Foe.new(Vector2(80.0 if Game.ORBIT_POWER.has(id) else 40.0, 0), Game.Kind.MELEE, 10000, 0, 6)
		game.foes.append(foe)
		for i in 180:
			game.elapsed += FRAME
			game.tick_weapons(FRAME)
			# Isolate the acquired weapon so the starting pistol cannot mask a broken attack.
			if id != 0:
				game.shots.assign(game.shots.filter(func(shot): return shot.weapon_id != 0))
			game.tick_shots(FRAME)
			game.tick_hazards(FRAME)
		expect(foe.hp < 10000, "weapon hits target: %d" % id)
		game.free()
	var game := Game.new()
	game.grant(48)
	game.grant(104)
	var front := Game.Foe.new(Vector2(25,0), Game.Kind.MELEE, 100, 0, 6)
	var back := Game.Foe.new(Vector2(55,0), Game.Kind.MELEE, 100, 0, 6)
	game.foes.assign([front, back])
	game.tick_weapons(FRAME)
	for i in 15: game.tick_shots(FRAME)
	expect(front.hp < 100 and back.hp < 100, "piercing bullet reaches back row")
	game.grant(68)
	var before := back.hp
	game.tick_weapons(FRAME)
	expect(back.hp < before - game.damage() * 0.6, "converted piercing and split laser")
	game.grant(108)
	game.hurt(17)
	expect(game.hp == 91, "wafer rounds 8.5 HP to 9")
	game.phase = Game.Phase.REWARD
	game.choices = Items.draw(game.owned, true, 1)
	var count := game.owned.size()
	game.finish_floor()
	expect(game.stage == 2 and game.owned.size() == count, "skip gives no item")
	game.free()


func test_pistol_range() -> void:
	var game := Game.new()
	var foe := Game.Foe.new(Vector2(Game.PISTOL_LOCK_RANGE + 1, 0), Game.Kind.MELEE, 100, 0, 6)
	game.foes.append(foe)
	game.tick_weapons(FRAME)
	expect(game.shots.is_empty(), "pistol holds fire outside its lock range")
	foe.pos.x = Game.PISTOL_LOCK_RANGE
	game.tick_weapons(FRAME)
	expect(game.shots.size() == 1, "pistol fires at the edge of its lock range")
	if not game.shots.is_empty():
		var bullet := game.shots[0]
		var before := bullet.vel
		foe.pos = Vector2(Game.PISTOL_LOCK_RANGE + 60, 100)
		game.grant(69)
		game.grant(3)
		game.tick_shots(FRAME)
		expect(bullet.vel.is_equal_approx(before), "pistol round cannot home on a distant target after adding a weapon")
	game.free()


func test_homing_upgrade() -> void:
	for homing in [false, true]:
		var game := Game.new()
		if homing: game.grant(3)
		var foe := Game.Foe.new(Vector2(100, 0), Game.Kind.MELEE, 10, 0, 5)
		game.foes.append(foe)
		game.tick_weapons(FRAME)
		var shot := game.shots[0]
		foe.pos.y = 40
		game.tick_shots(FRAME)
		expect((shot.vel.y > 0) == homing, "only homing shots follow a changing target")
		game.hit(foe, foe.hp)
		var other := Game.Foe.new(Vector2(0, -90), Game.Kind.MELEE, 10, 0, 5)
		game.foes.append(other)
		var before := shot.vel
		game.tick_shots(FRAME)
		expect((shot.target == other and shot.vel.y < before.y) if homing else shot.vel.is_equal_approx(before), "only homing shots steer toward a replacement")

		game.grant(221)
		shot.pos = Vector2(game.view_rect().end.x - 1, 0)
		shot.vel = Vector2.RIGHT * Game.SHOT_SPEED
		game.tick_shots(FRAME)
		expect(shot.bounced and shot.vel.x < 0, "rubber cement reflects both straight and homing shots")
		game.free()


func test_wave_size() -> void:
	var game := Game.new()
	game.tick_spawns(1.0)
	expect(game.foes.size() == 1 and game.foes[0].xp_reward == 5, "opening spawns one full-value leader")
	for early_level in [2, 3]:
		game.level = early_level
		game.foes.clear()
		game.spawn_count = 0
		game.spawn_left = 0
		game.tick_spawns(FRAME)
		expect(game.foes.size() == 6, "early waves give time to build before extra escorts")
	for floor_number in range(1, 4):
		game.stage = floor_number
		game.level = 4 if floor_number == 1 else 1 + (floor_number - 1) * Game.FLOOR_LEVELS
		expect(game.xp_target() == [82, 141, 236][floor_number - 1], "extra escorts do not raise the level threshold")
		game.foes.clear()
		game.spawn_count = 8
		game.spawn_left = 0
		game.tick_spawns(FRAME)
		expect(game.foes.size() == 5 * (floor_number + 1), "each squad enters with four minions")
		expect(game.spawn_count == 8 + floor_number + 1, "only leaders advance elite and archer schedules")
		for foe in game.foes:
			expect(game.view_rect().has_point(foe.pos) and foe.pos.distance_to(game.player) > 150.0, "wave enters visibly away from the player")
		var wave := game.foes.duplicate()
		game.xp = 0
		for i in wave.size():
			var foe: Game.Foe = wave[i]
			if i % 5 == 0:
				expect(foe.xp_reward == (18 if foe.kind == Game.Kind.ELITE else 3), "leader shares its XP")
				game.hit(foe, foe.hp)
			else:
				expect(foe.kind == Game.Kind.MINION and foe.hp == [4, 24, 48][floor_number - 1] and foe.xp_reward == 1, "minion stats")
				game.hit(foe, game.damage(0))
				expect(game.foes.has(foe), "minion survives the first baseline pistol hit")
				for extra in 20:
					game.hit(foe, game.damage(0))
		expect(game.foes.is_empty() and game.xp == (22 + floor_number * 7) * [1, 6, 12][floor_number - 1], "added escorts award extra XP when killed")
	var filler := Game.Foe.new(Vector2.ZERO, Game.Kind.MELEE, 10, 0, 6)
	for free_slots in range(1, 6):
		game.foes.clear()
		for i in Game.FOE_CAP - free_slots: game.foes.append(filler)
		game.spawn_count = 0
		game.spawn_left = 0
		game.tick_spawns(FRAME)
		expect(game.foes.size() == Game.FOE_CAP and game.spawn_count == 1, "partial squad respects cap")
		expect(game.foes[Game.FOE_CAP - free_slots].xp_reward == 5 - mini(2, free_slots - 1), "only the first two spawned escorts share leader XP")
	var minion: Game.Foe = game.foes.back()
	minion.pos = game.player
	game.foes.assign([minion])
	game.tick_foes(FRAME)
	expect(game.hp == 90, "third-floor minion contact costs ten HP")
	game.free()


func test_enemy_scaling() -> void:
	for floor_number in range(1, 4):
		var game := Game.new()
		game.stage = floor_number
		var i := floor_number - 1
		var melee := game.make_leader(Vector2.ZERO)
		game.spawn_count = 5 - floor_number
		var archer := game.make_leader(Vector2(200, 0))
		game.spawn_count = 8
		var elite := game.make_leader(Vector2.ZERO)
		expect(melee.max_hp == [10,60,120][i] and archer.hp == melee.max_hp, "common leader HP scales with floor")
		expect(elite.hp == [40,240,480][i], "elite HP scales with floor")
		game.foes.assign([elite])
		game.tick_foes(FRAME)
		expect(game.hp == 100 - [34,37,40][i], "elite contact scales with floor")
		game.immunity = 0
		game.hp = 100
		game.enemy_arrow(Vector2(-2, 0), Vector2.RIGHT)
		game.tick_shots(FRAME)
		expect(game.hp == 100 - [17,19,21][i], "enemy arrow applies its floor's damage")
		game.immunity = 0
		game.hp = 100
		game.boss_windup = FRAME
		game.tick_boss(Game.Foe.new(Vector2(120, 0), Game.Kind.BOSS, 400, 0, 16), FRAME)
		expect(game.hp == 100 - [50,55,60][i], "boss blast scales with floor")
		game.free()


func test_boss_opening() -> void:
	for floor_number in range(1, 4):
		var game := Game.new()
		game.stage = floor_number
		game.floor_levels = Game.FLOOR_LEVELS - 1
		game.player = Vector2(20, 45)
		game.xp = game.xp_target()
		game.check_level()
		game.choices.assign([1, 51, 25])
		game.choose(0)
		expect(game.boss != null, "sixth upgrade spawns boss")
		if floor_number == 3:
			var mark := game.player
			expect(game.boss_mark == mark and is_equal_approx(game.boss_windup, 0.9), "final boss marks the player immediately")
			var health := game.hp
			game.boss.frozen = 2.0
			for frame in 53: game.step(FRAME, Vector2.LEFT)
			expect(game.boss_mark == mark and game.shots.is_empty(), "opening telegraph stays on the original position")
			for frame in 2: game.step(FRAME, Vector2.LEFT)
			expect(game.hp == health and game.shots.size() == 10 and game.boss_windup == 0 and not game.boss_opening, "the entrance mark resolves through freeze and can be dodged")
		else:
			expect(game.boss_windup == 0 and is_equal_approx(game.boss.skill, 2.2), "early bosses keep their opening delay")
		game.free()


func test_boss_kinds() -> void:
	var game := Game.new()
	for stage in [1, 2, 3]:
		game.stage = stage
		game.player = Vector2.ZERO
		game.boss_windup = 0.0
		game.foes.clear()
		var boss := game.make_boss()
		game.foes.append(boss)
		game.boss = boss
		expect(boss.boss_kind == stage, "floor %d has its own boss" % stage)
		if stage == 1:
			boss.skill = 0.0
			game.tick_boss(boss, FRAME)
			expect(game.boss_windup > 0.0, "jaw telegraphs its slam")
		elif stage == 2:
			boss.skill = 0.0
			game.tick_boss(boss, FRAME)
			expect(game.foes.size() == 4, "brood summons three escorts")
		else:
			game.hazards.clear()
			game.cast_sweep(boss)
			expect(game.hazards.size() == 1 and game.hazards[0].kind == "aim", "warden telegraphs a sweep")
			game.tick_hazards(0.9)
			expect(game.hazards.any(func(zone): return zone.kind == "sweep"), "telegraph turns into a beam")
	game.free()


func test_omen_heal() -> void:
	var game := Game.new()
	game.grant(4)
	game.hp = 40
	for i in 40:
		var foe := Game.Foe.new(Vector2.ZERO, Game.Kind.MINION, 1, 0, 5)
		game.foes.append(foe)
		game.hit(foe, 99)
	expect(game.hp > 40, "omen heals on kills")
	game.free()


func test_boss_immunity() -> void:
	var game := Game.new()
	game.grant(200)
	var boss := Game.Foe.new(Vector2.ZERO, Game.Kind.BOSS, 500, 0, 16)
	game.foes.append(boss)
	for i in 160:
		game.strike(boss, 0.1, 0)
	expect(boss.charm == 0.0, "boss ignores charm")
	game.grant(201)
	for i in 160:
		game.strike(boss, 0.1, 0)
	expect(boss.confusion == 0.0, "boss ignores confusion")
	game.free()


func test_orbit_volley() -> void:
	var game := Game.new()
	game.player = Vector2.ZERO
	var foe := Game.Foe.new(Vector2(80, 0), Game.Kind.MELEE, 10000, 0, 6)
	game.foes.append(foe)
	game.grant(233)
	game.grant(153)
	game.weapon_cooldowns[0] = 0.0
	game.tick_weapons(FRAME)
	expect(game.shots.size() == 4, "orbit weapons do not change the pistol volley")
	expect(game.orbit_count() == 5, "multishot adds orbit objects")
	game.grant(207)
	game.shots.clear()
	game.weapon_cooldowns[0] = 0.0
	game.tick_weapons(FRAME)
	expect(game.shots.size() == 4 and game.shots.all(func(shot): return shot.weapon_id == 0), "adding an orbital keeps the volley at four pistol shots")
	expect(game.orbit_count() == 9, "each orbital gets its own multishot bonus")
	game.free()


func test_diagonal_volley() -> void:
	var game := Game.new()
	game.grant(358)
	game.grant(69)
	var foe := Game.Foe.new(Vector2(50, 50), Game.Kind.MELEE, 100, 0, 6)
	game.foes.append(foe)
	for side in [-1, 1, -1]:
		for id: int in [0, 69]:
			game.weapon_cooldowns[id] = 0.0
		game.tick_weapons(FRAME)
		expect(game.shots.size() == 4, "both weapons fire a pair")
		for i in game.shots.size():
			var direction := game.player.direction_to(foe.pos)
			if i % 2 == 1: direction = direction.rotated(side * atan2(foe.body * 0.65, foe.pos.length()))
			expect(game.shots[i].vel.normalized().is_equal_approx(direction), "solo volley stays inside the target and alternates side")
		game.shots.clear()
	game.grant(245)
	var side_foe := Game.Foe.new(Vector2(-55, 60), Game.Kind.MELEE, 100, 0, 5)
	var distant := Game.Foe.new(Vector2(Game.PISTOL_LOCK_RANGE + 40, 0), Game.Kind.MELEE, 100, 0, 5)
	side_foe.velocity = Vector2(45, 0)
	game.foes.append_array([side_foe, distant])
	game.weapon_cooldowns[0] = 0
	game.tick_weapons(FRAME)
	expect(game.shots.size() == 3 and game.shots[1].target == side_foe, "multi-shot acquires separate in-range targets")
	for i in 35:
		side_foe.pos.x += 45 * FRAME
		game.tick_shots(FRAME)
	expect(side_foe.hp < 100 and foe.hp < 100 and distant.hp == 100, "pistol hits a moving secondary target and respects lock range")
	game.free()


func test_four_beam_volley() -> void:
	var game := Game.new()
	game.grant(153)
	game.grant(68)
	var front := Game.Foe.new(Vector2(130, 0), Game.Kind.MINION, 100, 0, 5)
	game.foes.append(front)
	game.tick_weapons(FRAME)
	expect(is_equal_approx(front.hp, 91.6), "all four beams hit a lone small target")
	for pos in [Vector2(0, 132), Vector2(-133, 0), Vector2(0, -135)]:
		game.foes.append(Game.Foe.new(pos, Game.Kind.MINION, 100, 0, 5))
	front.hp = 100
	game.weapon_cooldowns[68] = 0
	game.tick_weapons(FRAME)
	for foe in game.foes:
		expect(is_equal_approx(foe.hp, 97.9), "each of four separate targets receives one beam")
	game.free()


func test_laser_refraction() -> void:
	var game := Game.new()
	game.grant(221)
	var a := Game.Foe.new(Vector2(90,0), Game.Kind.MELEE, 10, 0, 5)
	var b := Game.Foe.new(Vector2(90,70), Game.Kind.MELEE, 100, 0, 5)
	var behind := Game.Foe.new(Vector2(210,0), Game.Kind.MELEE, 100, 0, 5)
	game.foes.assign([behind,b,a])
	game.beam(Vector2.ZERO, Vector2.RIGHT, 10, 68)
	expect(a.hp == 0 and b.hp == 90 and behind.hp == 100, "beam turns on first hit, even if lethal, and cannot damage along unused path")
	var lines := game.effects.filter(func(fx): return fx.type == &"laser")
	expect(lines.size() == 2 and lines[0].vector == a.pos and lines[1].pos == a.pos, "drawn beam meets at the actual contact")
	game.effects.clear()
	game.beam(Vector2.ZERO, Vector2.LEFT, 10, 244)
	lines = game.effects.filter(func(fx): return fx.type == &"laser")
	expect(lines.size() == 1 and b.hp == 90, "missed beam ends at screen edge without bouncing")
	game.foes.assign([behind])
	game.grant(5)
	game.beam(Vector2.ZERO, Vector2.RIGHT, 10, 118)
	expect(behind.hp == 80, "isolated target takes one forward and one return hit")
	game.foes.assign([b,behind])
	var zone := {"kind":"ring", "pos":Vector2(300,0), "dir":Vector2.RIGHT, "life":0.9, "hits":{}, "power":4.0, "returned":false, "bounced":false}
	game.hazards.append(zone)
	game.tick_hazards(0.15)
	expect(zone.dir == Vector2.RIGHT and not zone.bounced, "ring cannot refract at screen edge")
	zone.pos = Vector2(90,57)
	zone.dir = Vector2.DOWN
	zone.life = 0.9
	behind.pos = Vector2(135,75)
	game.tick_hazards(FRAME)
	expect(zone.bounced and zone.dir.x > 0 and b.hp < 90, "ring refracts on contact toward a second foe")
	game.free()


func test_planet_reach() -> void:
	var game := Game.new()
	game.grant(73)
	game.grant(233)
	var foe := Game.Foe.new(Vector2.ZERO, Game.Kind.MELEE, 1000, 0, 6)
	game.foes.append(foe)
	for distance in [8, 120, 220]:
		foe.pos = Vector2(distance, 0)
		var before := foe.hp
		for frame in 120:
			game.elapsed += FRAME
			game.tick_weapons(FRAME)
		expect((foe.hp < before) == (distance <= 200), "planet contact at %d px" % distance)
		expect(is_equal_approx(game.orbit_position(0).length(), 80.0), "meat cube keeps its own orbit")
	game.free()


func test_recipes() -> void:
	for reverse in [false, true]:
		var game := Game.new()
		game.grant(68 if reverse else 149)
		game.grant(149 if reverse else 68)
		game.grant(114)
		expect(game.weapon_cooldowns.size() == 3 and not game.owned.has(114), "fourth weapon cannot be granted")
		var foe := Game.Foe.new(Vector2(50, 0), Game.Kind.MELEE, 10000, 0, 6)
		game.foes.append(foe)
		for i in 95: game.tick_weapons(FRAME)
		var pistol := 0
		var explosive := 0
		for shot in game.shots:
			if shot.weapon_id == 0 and is_equal_approx(shot.power, 3.5): pistol += 1
			if shot.explosive and is_equal_approx(shot.power, 43.5): explosive += 1
		expect(pistol >= 4 and explosive == 1, "pistol and Ipecac fire on independent clocks with own damage")
		expect(foe.hp < 10000 and game.effects.any(func(fx): return fx.type == &"explode"), "technology beam triggers its Ipecac recipe")
		game.free()


func play_run(game: Game) -> void:
	seed(5727)
	var rewards := 0
	var first_upgrade := 0.0
	# Only movement, dash and selecting offered cards drive this playthrough.
	for frame in 60000:
		var point := Vector2.from_angle(game.elapsed * 0.68) * 108
		if game.boss:
			point = game.boss.pos + Vector2.from_angle(game.elapsed * 1.05) * (70 if not game.orbit_ids.is_empty() else (85 if game.owned.has(114) or game.owned.has(579) else 120))
		var direction := game.player.direction_to(point)
		var foe := game.nearest(game.player)
		if foe and foe.pos.distance_to(game.player) < 70.0:
			point = game.player + game.player.direction_to(foe.pos) * -140.0
		if foe and foe.pos.distance_to(game.player) < foe.body + 12:
			game.start_dash(game.player.direction_to(foe.pos).rotated(PI * 0.7))
		else:
			for shot in game.shots:
				if shot.hostile and shot.pos.distance_to(game.player) < 46.0:
					game.start_dash(game.player.direction_to(shot.pos).rotated(PI * 0.5))
					break
		game.step(FRAME, direction)
		if game.phase in [Game.Phase.REWARD, Game.Phase.LEVEL]:
			if first_upgrade == 0.0: first_upgrade = game.elapsed
			if game.phase == Game.Phase.REWARD: rewards += 1
			var pick := 0
			for preferred in [118,68,182,395,114,331,4,12,330,245,2,153,51,1,25,108,313,11,494,48,150,244,28,618,104,224]:
				if preferred in game.choices:
					pick = game.choices.find(preferred)
					break
			press(KEY_1 + pick)
		if game.phase in [Game.Phase.VICTORY, Game.Phase.DEFEAT]: break
	print("Seed 5727: %.1fs, %d kills, floor %d, %d upgrades, %d boss rewards, %d HP" % [game.elapsed, game.kills, game.stage, game.level - 1, rewards, game.hp])
	expect(first_upgrade >= 8 and first_upgrade <= 30, "opening allows combat before the first choice")
	# Balance is not asserted here: the scripted bot is a smoke test, not a difficulty gauge.
	expect(game.kills >= 10 and game.level >= 2, "the run keeps fighting and levelling")
	expect(game.phase in [Game.Phase.PLAY, Game.Phase.LEVEL, Game.Phase.REWARD, Game.Phase.VICTORY, Game.Phase.DEFEAT], "run ends in a valid phase")
