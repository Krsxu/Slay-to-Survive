extends SceneTree

const Game = preload("res://watch.gd")
const Items = preload("res://items.gd")
const FRAME := 1.0 / 60
var failed := false
var bot_last_target := Vector2.ZERO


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
	test_weapon_replacement()
	test_combat()
	test_projectile_contacts()
	test_split_budget()
	test_pressure_cooker()
	test_same_frame_weapon_effects()
	test_pistol_range()
	test_bot_steering()
	test_projectile_flight()
	test_wave_size()
	test_enemy_scaling()
	test_boss_opening()
	test_boss_kinds()
	test_warden()
	test_floor_rewards()
	test_level_spacing()
	test_boss_immunity()
	test_special_mobs()
	test_new_items()
	test_new_items_2()
	test_integrated_combos()
	test_orbit_volley()
	test_omen_heal()
	test_diagonal_volley()
	test_laser_refraction()
	test_four_beam_volley()
	test_planet_reach()
	test_recipes()
	test_independent_weapon_clocks()
	test_locked_blood_burst()
	test_weapon_roles()
	test_gun_mounts()
	test_damage_layers()
	test_attack_effect_boundaries()
	test_attack_reset_and_extra_clocks()
	test_orbit_cache_updates()
	test_shared_weapon_numbers()
	test_shot_broad_phase()
	play_run(game)
	if not failed: print("PASS: equipment, combat, rewards, XP, HP, dash, restart, and a scripted run")
	quit(int(failed))


func test_dev_panel(game: Game) -> void:
	var dev = game.get_node("DevPanel")
	game.phase = Game.Phase.TITLE
	press(KEY_F2)
	expect(paused and dev.panel.visible and dev.catalog.item_count == Items.CARDS.size(), "F2 pauses and opens the full catalog")
	var first_id: int = dev.selected_id()
	dev.level_button.pressed.emit()
	expect(dev.level_button.disabled and game.level == 1, "title panel blocks manual leveling")
	dev.add_button.pressed.emit()
	expect(game.owned.has(first_id) and game.phase == Game.Phase.TITLE and game.floor_levels == 0 and game.level == 1, "title loadout preserves run progress")
	press(KEY_ESCAPE)
	game.start_run()
	press(KEY_F2)
	for id in [68, 149, 114, 48]:
		dev.search.text = str(id)
		dev.search.text_changed.emit(str(id))
		expect(dev.selected_id() == id, "ID search selects the matching card")
		if id in [149, 114]:
			expect(dev.add_button.disabled, "full weapon slots are shown")
		else:
			dev.add_button.pressed.emit()
			expect(game.owned.has(id) and dev.add_button.disabled, "catalog grants once")
	expect(game.weapon_cooldowns.keys() == [0,68] and game.level == 1, "combo setup does not advance a level")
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
	game.hurt(1000)
	press(KEY_F2)
	dev.get_node("%Boss2").pressed.emit()
	expect(game.phase == Game.Phase.PLAY and game.hp == game.max_hp and game.boss.boss_kind == 2, "boss retry after defeat restores health")
	dev.get_node("%Restart").pressed.emit()
	await scene_changed
	game = current_scene as Game
	expect(paused and game.level == 1 and game.owned.is_empty() and game.weapon_cooldowns.keys() == [0], "new test run starts with a clean loadout")
	press(KEY_ESCAPE)
	var exhausted := {}
	for id: int in Items.CARDS: exhausted[id] = true
	expect(Items.draw(exhausted, false, 1).is_empty() and Items.draw(exhausted, true, 1).is_empty(), "empty catalog does not stall future upgrades")


func test_pools() -> void:
	expect(Items.CARDS.size() == 68, "68 cards")
	for i in 3:
		expect(Items.POOLS[i].size() == [34,23,11][i], "tier inventory")
	for id: int in Items.CARDS:
		expect(Items.tier(id) >= 0, "card appears in pool")
		expect(Items.type_label(id) in ["武器", "强化"], "card has a type label: %d" % id)
		expect(Items.type_label(id).begins_with("武器") == Items.WEAPONS.has(id), "weapon label matches equip behavior")
	for trial in 100:
		var owned := {}
		var weapons := [0]
		for stage in range(1, 4):
			for roll_index in range(Game.UPGRADES_PER_FLOOR[stage - 1] + int(stage < 3)):
				var reward := roll_index == Game.UPGRADES_PER_FLOOR[stage - 1]
				var cards := Items.draw(owned, reward, stage)
				expect(cards.size() == 3, "three choices even at full capacity")
				var seen := {}
				var pick := cards[0]
				for id in cards:
					expect(not seen.has(id) and not owned.has(id), "distinct unowned choices")
					if reward: expect(Items.tier(id) == 2, "boss offers gold only")
					if Items.tier(id) > Items.tier(pick): pick = id
					seen[id] = true
				if Items.WEAPONS.has(pick):
					if weapons.size() == Items.WEAPON_LIMIT: owned.erase(weapons.pop_front())
					weapons.append(pick)
				owned[pick] = true


func test_weapon_replacement() -> void:
	var game := Game.new()
	game.grant(73)
	game.grant(150)
	game.hp = 50
	game.weapon_cooldowns[0] = 0.12
	game.phase = Game.Phase.LEVEL
	game.choices.assign([51, 118, 1])
	game.choose(1)
	expect(game.pending_weapon == 118 and game.level == 1 and game.hp == 50, "full-slot pick waits before granting or healing")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.physical_keycode = KEY_ESCAPE
	game._unhandled_input(escape)
	expect(game.pending_weapon == -1 and game.choices == [51,118,1] and game.weapon_cooldowns.keys() == [0,73], "cancel preserves offers and equipment")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.card_rect(1).get_center()
	game._unhandled_input(click)
	click.position = game.skip_rect().get_center()
	game._unhandled_input(click)
	expect(game.pending_weapon == -1 and game.level == 1, "mouse back cancels replacement")
	click.position = game.card_rect(1).get_center()
	game._unhandled_input(click)
	click.position = game.card_rect(1).get_center()
	game._unhandled_input(click)
	expect(game.weapon_cooldowns.keys() == [0,118] and game.orbit_count() == 0 and not game.owned.has(73), "replacing an orbital removes its slot and body")
	expect(game.level == 2 and game.hp == 67 and is_equal_approx(game.weapon_cooldowns[0], 0.12), "swap levels once and preserves other cooldowns")
	game.phase = Game.Phase.REWARD
	game.choices.assign([149])
	game.choose(0)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.physical_keycode = KEY_X
	game._unhandled_input(skip)
	expect(game.phase == Game.Phase.REWARD and game.stage == 1, "swap cannot skip the boss reward")
	game.choose(0)
	expect(game.stage == 2 and game.weapon_cooldowns.keys() == [149,118] and game.owned.has(150), "replacing the pistol preserves slot order and upgrades")
	game.phase = Game.Phase.LEVEL
	game.burst_left = 6
	game.choices.assign([73])
	game.choose(0)
	game.choose(1)
	expect(game.burst_left == 0 and game.orbit_count() == 1 and not game.owned.has(118), "reacquiring an orbital ends the removed blood burst")
	var exhausted := {}
	for id: int in Items.CARDS: exhausted[id] = true
	exhausted.erase(73)
	expect(Items.draw(exhausted, false, 1) == [73], "a removed weapon can be offered with full slots")
	exhausted.erase(149)
	expect(Items.draw(exhausted, true, 1) == [149], "full slots allow legendary boss weapons")
	game.free()


func take_offer(game: Game, index: int) -> void:
	game.choose(index)
	if game.pending_weapon != -1: game.choose(0)


func test_combat() -> void:
	for id in [0] + Items.WEAPONS.keys():
		var game := Game.new()
		if id != 0: game.grant(id)
		var distance := 80.0 if Game.ORBIT_POWER.has(id) and id != 73 else 40.0
		var foe := Game.Foe.new(Vector2(distance, 0), Game.Kind.MELEE, 10000, 0, 6)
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


func test_projectile_contacts() -> void:
	for piercing in [false, true]:
		var game := Game.new()
		if piercing: game.grant(48)
		var near := Game.Foe.new(Vector2(11, 0), Game.Kind.MELEE, 20, 0, 6)
		var far := Game.Foe.new(Vector2(13, 0), Game.Kind.MELEE, 20, 0, 6)
		game.foes.assign([far, near])
		game.bullet(Vector2.ZERO, Vector2.RIGHT, 10, 0)
		game.tick_shots(FRAME)
		expect(near.hp == 10 and is_equal_approx(far.hp, 11.5 if piercing else 20.0), "shots hit in travel order and lose power after the first target")
		game.free()

	var game := Game.new()
	game.grant(149)
	game.grant(309)
	var target := Game.Foe.new(Vector2(33, 0), Game.Kind.ELITE, 100, 0, 11)
	var nearby := Game.Foe.new(Vector2(3, 0), Game.Kind.MINION, 20, 0, 4)
	game.foes.assign([target, nearby])
	var shot := game.bullet(Vector2(26, 0), Vector2.RIGHT, 10, 149)
	shot.explosive = true
	game.tick_shots(FRAME)
	expect(target.pos.x == 37 and target.hp == 90 and nearby.hp == 10, "blast damages nearby foes at the original impact and hits the direct target once")
	expect(game.hp == game.max_hp, "a point-blank player blast leaves the player unharmed")
	game.free()


func advance_cooker(game: Game, seconds: float) -> void:
	for frame in roundi(seconds * 60):
		game.elapsed += FRAME
		game.tick_cooker(FRAME)


func test_pressure_cooker() -> void:
	var game := Game.new()
	game.grant(331)
	var inside := Game.Foe.new(Vector2(70, 0), Game.Kind.MELEE, 2000, 0, 6)
	var outside := Game.Foe.new(Vector2(70.1, 0), Game.Kind.MELEE, 2000, 0, 6)
	game.foes.assign([inside, outside])
	advance_cooker(game, 3)
	expect(inside.hp == 1988 and inside.cooker_stacks == 3 and outside.hp == 2000, "body touching the ring takes 2, 4, 6 while outside foe takes zero")
	inside.pos.x = 100
	advance_cooker(game, 1)
	expect(inside.hp == 1982 and inside.cooker_stacks == 3, "first afterburn keeps all stacks")
	advance_cooker(game, 1)
	expect(inside.hp == 1976 and inside.cooker_stacks == 0, "last afterburn deals damage before expiration")
	inside.pos.x = 70
	for cycle in 3:
		advance_cooker(game, 0.5)
		inside.pos.x = 71
		advance_cooker(game, 0.1)
		inside.pos.x = 70
	expect(inside.hp == 1976, "short visits cannot grant heat")
	advance_cooker(game, 1)
	inside.pos.x = 100
	advance_cooker(game, 0.5)
	inside.pos.x = 70
	advance_cooker(game, 1)
	expect(inside.cooker_stacks == 2 and inside.hp == 1968, "reentry ticks the existing burn and refreshes on a full second")
	advance_cooker(game, 18)
	expect(inside.cooker_stacks == 20, "burn continues well beyond three stacks")
	inside.pos.x = 100
	advance_cooker(game, 3)
	for id in [25,150,618,494,257,373]: game.grant(id)
	inside.marked = 3
	inside.pos.x = 70
	var before := inside.hp
	advance_cooker(game, 1)
	expect(is_equal_approx(before - inside.hp, 133 * 0.02 * 1.2) and game.hit_count == 0 and outside.hp == 2000, "burn scales with max HP and vulnerability without on-hit effects")
	game.free()


func test_same_frame_weapon_effects() -> void:
	var game := Game.new()
	game.grant(331)
	game.grant(244)
	var survivor := Game.Foe.new(Vector2(0, 80), Game.Kind.MELEE, 20, 0, 6)
	game.foes.assign([Game.Foe.new(Vector2(20, 0), Game.Kind.MINION, 0.5, 0, 5), survivor])
	var expected_hp := survivor.hp - game.damage()
	game.elapsed = 1.0
	game.tick_weapons(1.0)
	expect(is_equal_approx(survivor.hp, expected_hp), "secondary laser retargets when the aura kills its target")
	game.free()

	for weapon in [579, 0]:
		game = Game.new()
		game.dev_jump_to_boss(1)
		game.boss.pos = Vector2(40, 0)
		game.boss.hp = 1
		if weapon == 579:
			game.grant(579)
			game.tick_weapons(FRAME)
		else:
			game.grant(494)
			game.grant(104)
			game.boss.pos = Vector2(75, 0)
			var minion := Game.Foe.new(Vector2(10, 0), Game.Kind.MINION, 10, 0, 5)
			game.foes.append(minion)
			game.bullet(Vector2.ZERO, Vector2.RIGHT, 3.5, 0)
			game.tick_shots(FRAME)
		expect(game.phase == Game.Phase.REWARD and game.shots.is_empty() and game.hazards.is_empty(), "a boss kill ends chained weapon effects immediately")
		game.free()


func test_split_budget() -> void:
	for cards: Array in [[104], [224], [104, 224]]:
		var game := Game.new()
		for id: int in cards: game.grant(id)
		game.grant(48)
		game.grant(5)
		var foe := Game.Foe.new(Vector2(20, 0), Game.Kind.MELEE, 2000, 0, 6)
		var rear := Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 2000, 0, 6)
		game.foes.assign([foe, rear])
		var shot := game.bullet(Vector2.ZERO, Vector2.RIGHT, 10, 0)
		game.tick_shots(0.2)
		var expected := 4 if cards.size() == 2 else (2 if cards[0] == 104 else 3)
		expect(game.shots.size() == 1 + expected and is_equal_approx(rear.hp, 1991.5), "piercing rounds split once and still damage the back row")
		for shard in game.shots:
			if shard != shot: expect(shard.shard and shard.power == 5, "shards retain half the impact damage")
		shot.pos = game.view_rect().end - Vector2(1, 1)
		game.tick_shots(FRAME)
		expect(shot.returned and shot.hits.is_empty(), "return trip allows a new hit")
		shot.pos = rear.pos
		var before := game.shots.size()
		game.tick_shots(FRAME)
		expect(shot.hits.has(rear) and game.shots.size() <= before, "return trip cannot split again")
		var fresh := game.bullet(rear.pos, Vector2.RIGHT, 10, 0)
		game.tick_shots(FRAME)
		expect(fresh.has_split, "the next primary round has its own split")
		var splash_target := Game.Foe.new(rear.pos + Vector2(0, 12), Game.Kind.MINION, 40, 0, 5)
		game.foes.append(splash_target)
		var hp_before_beam := rear.hp
		game.strike(rear, 10, 68)
		expect(is_equal_approx(rear.hp, hp_before_beam - 10), "the piercing laser only deals direct damage to its triggering target")
		var splash := 5 * int(104 in cards) + 10 * int(224 in cards)
		expect(splash_target.hp == 40 - splash, "laser splash keeps each card's damage contribution")
		game.strike(splash_target, 10, 68)
		expect(is_equal_approx(rear.hp, hp_before_beam - 10 - splash), "another target's laser splash can still hit the first target")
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
		game.tick_shots(FRAME)
		expect(bullet.vel.is_equal_approx(before), "pistol round cannot home on a distant target after adding a weapon")
	game.free()


func test_projectile_flight() -> void:
	var game := Game.new()
	var foe := Game.Foe.new(Vector2(100, 0), Game.Kind.MELEE, 10, 0, 5)
	game.foes.append(foe)
	game.tick_weapons(FRAME)
	var shot := game.shots[0]
	var before := shot.vel
	foe.pos.y = 40
	game.tick_shots(FRAME)
	expect(shot.vel.is_equal_approx(before), "bullet keeps its launch direction when the target moves")
	game.hit(foe, foe.hp)
	game.foes.append(Game.Foe.new(Vector2(0, -90), Game.Kind.MELEE, 10, 0, 5))
	game.tick_shots(FRAME)
	expect(shot.vel.is_equal_approx(before), "bullet keeps its launch direction when the target dies")
	game.grant(221)
	shot.pos = Vector2(game.view_rect().end.x - 1, 0)
	shot.vel = Vector2.RIGHT * Game.SHOT_SPEED
	game.tick_shots(FRAME)
	expect(shot.bounced and shot.vel.x < 0, "rubber cement reflects the shot")
	game.free()


func test_wave_size() -> void:
	var game := Game.new()
	game.variants_enabled = false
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
		game.level = [4, 7, 12][floor_number - 1]
		expect(game.xp_target() == Game.LEVEL_XP[floor_number - 1][game.floor_levels], "XP is indexed by floor progress, not squad size")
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
				expect(foe.kind == Game.Kind.MINION and foe.hp == [4, 12, 24][floor_number - 1] and foe.xp_reward == 1, "minion stats")
				game.hit(foe, game.damage(0))
				expect(game.foes.has(foe), "minion survives the first baseline pistol hit")
				for extra in 20:
					game.hit(foe, game.damage(0))
		expect(game.foes.is_empty() and game.xp == (22 + floor_number * 7), "added escorts award extra XP when killed")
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
		expect(melee.max_hp == [10,30,60][i] and archer.hp == melee.max_hp, "common leader HP scales with floor")
		expect(elite.hp == [40,120,240][i], "elite HP scales with floor")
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
		game.floor_levels = game.floor_upgrade_target() - 1
		game.player = Vector2(20, 45)
		game.xp = game.xp_target()
		game.check_level()
		game.choices.assign([1, 51, 25])
		game.choose(0)
		expect(game.boss != null, "final upgrade on the floor spawns its boss")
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
			game.tick_foes(game.boss_windup)
			expect(game.shots.size() == 12 and game.shots.all(func(shot): return is_equal_approx(shot.vel.length(), 168.0)), "jaw fires moving arrows at a stationary player")
		elif stage == 2:
			boss.skill = 0.0
			game.tick_boss(boss, FRAME)
			expect(game.foes.size() == 4, "brood summons three escorts")
			game.foes.assign([boss])
			boss.pos = Vector2(-130, 0)
			boss.summon = 0.0
			game.hp = game.max_hp
			game.immunity = 0.0
			game.tick_foes(FRAME)
			game.tick_foes(0.3)
			game.tick_foes(0.6)
			expect(boss.pos.is_equal_approx(Vector2(132.5, 0)) and game.hp == 74, "brood charge hits along the path and stops at the marked distance")
		else:
			game.hazards.clear()
			game.cast_sweep(boss)
			expect(game.hazards.size() == 1 and game.hazards[0].kind == "aim", "warden telegraphs a sweep")
			game.tick_hazards(0.9)
			expect(game.hazards.any(func(zone): return zone.kind == "sweep"), "telegraph turns into a beam")
	game.free()


func test_warden() -> void:
	var game := Game.new()
	game.dev_jump_to_boss(3)
	game.tick_foes(game.boss_windup)
	var boss := game.boss
	for distance: float in [100.0, 180.0, 240.0]:
		boss.pos = Vector2(distance, 0)
		game.tick_foes(0.1)
		var expected := clampf(180, distance - 5, distance + 5)
		expect(is_equal_approx(boss.pos.x, expected), "warden retreats, holds or advances once at distance %d" % distance)
	for attack in 4:
		boss.skill = 0.0
		boss.sweep = 0.0
		game.hazards.clear()
		game.tick_foes(FRAME)
		expect((boss.sweep > 0.0) == (attack % 2 == 0), "warden alternates spiral and laser")
		expect(game.hazards.size() == attack % 2, "only the laser starts a telegraph")
	game.hazards.clear()
	boss.pos = Vector2.ZERO
	game.player = Vector2.RIGHT * 100
	game.cast_sweep(boss)
	game.tick_hazards(0.35)
	for pos: Vector2 in [Vector2(100, 39), Vector2(100, 41), Vector2(761, 0), Vector2(-1, 0)]:
		game.hp = 100
		game.immunity = 0
		game.player = pos
		game.tick_hazards(0.0)
		expect(game.hp == (40 if pos.y == 39 else 100), "sweep respects the visible edges at %s" % pos)
	game.free()


func test_floor_rewards() -> void:
	var game := Game.new()
	for floor_number in range(1, 4):
		for upgrade in [3, 3, 3][floor_number - 1]:
			expect(game.boss == null, "boss waits for the last upgrade")
			game.elapsed += Game.LEVEL_PICK_INTERVALS[floor_number - 1]
			game.xp = game.xp_target()
			game.check_level()
			take_offer(game, 0)
		expect(game.boss != null and game.stage == floor_number, "the last upgrade starts each floor's boss")
		if game.boss == null: break
		var build := game.owned.duplicate()
		var boss := game.boss
		if floor_number == 3: game.enemy_arrow(game.player, Vector2.RIGHT, 100)
		game.hit(game.boss, game.boss.hp)
		if floor_number < 3:
			expect(game.phase == Game.Phase.REWARD and game.choices.size() == 3, "each intermediate boss offers three rewards")
			take_offer(game, 0)
		else:
			expect(game.phase == Game.Phase.VICTORY and game.choices.is_empty(), "final kill records victory without an upgrade")
			expect(game.dying_boss == boss, "the warden stays visible after the final hit")
			var health := game.hp
			var elapsed := game.elapsed
			var arrow := game.shots.back() as Game.Shot
			var start := arrow.pos
			game.step(0.1, Vector2.ZERO)
			expect(is_equal_approx(arrow.pos.x - start.x, 10.0 * Game.FINAL_HIT_SPEED), "projectiles drift in slow motion")
			game.step(Game.FINAL_HIT_TIME, Vector2.ZERO)
			expect(game.dying_boss == boss and game.shots.is_empty(), "the burst starts after slow motion")
			game.step(Game.WARDEN_BURST_TIME, Vector2.ZERO)
			expect(game.dying_boss == null and game.hp == health and game.elapsed == elapsed, "the sequence finishes without combat or extra run time")
			game.choose(0)
			expect(game.owned == build and game.boss == null and game.foes.is_empty(), "victory preserves the combat build and clears the arena")
	expect(game.phase == Game.Phase.VICTORY and game.level == 10 and game.weapon_cooldowns.size() <= Items.WEAPON_LIMIT, "two boss rewards and the final kill complete the run")
	game.free()


func test_level_spacing() -> void:
	var game := Game.new()
	game.spawn_left = 100.0
	game.xp = game.xp_target() + 200
	game.check_level()
	expect(game.phase == Game.Phase.LEVEL, "the opening pick only requires XP")
	take_offer(game, 0)
	var next_cost := game.xp_target()
	expect(game.phase == Game.Phase.PLAY and game.xp == 200, "overflow XP stays banked after picking a card")
	game.step(7.75, Vector2.ZERO)
	expect(game.phase == Game.Phase.PLAY and game.xp == 200, "banked XP does not interrupt combat early")
	game.step(0.25, Vector2.ZERO)
	expect(game.phase == Game.Phase.LEVEL and game.xp == 200 - next_cost, "the next pick opens at eight seconds and spends XP once")
	for floor_number in [2, 3]:
		game.elapsed += 60.0
		game.phase = Game.Phase.REWARD
		game.choices = Items.draw(game.owned, true, game.stage)
		game.xp = 500
		if floor_number == 2:
			take_offer(game, 0)
		else:
			game.finish_floor()
		var interval := 12.0 if floor_number == 2 else 18.0
		game.spawn_left = 100.0
		expect(game.xp == 0, "entering a floor clears banked XP")
		game.xp = game.xp_target() + 10
		game.step(interval - 0.25, Vector2.ZERO)
		expect(game.phase == Game.Phase.PLAY and game.xp == game.xp_target() + 10, "entering a floor protects combat time")
		game.step(0.25, Vector2.ZERO)
		expect(game.phase == Game.Phase.LEVEL and game.xp == 10, "banked XP opens the first pick at the new floor's deadline")
		take_offer(game, 0)
		game.xp = game.xp_target() - 1
		game.step(interval, Vector2.ZERO)
		expect(game.phase == Game.Phase.PLAY, "the timer alone cannot grant a level")
		game.xp += 1
		game.check_level()
		expect(game.phase == Game.Phase.LEVEL, "earning the remaining XP opens the pick immediately after the deadline")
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
	game.grant(103)
	for i in 160:
		game.strike(boss, 0.1, 0)
	expect(boss.confusion == 0.0, "boss ignores confusion")
	expect(boss.poison > 0.0, "boss is susceptible to poison")
	game.free()


func test_new_items_2() -> void:
	var rock := Game.new()
	rock.owned[153] = true
	var plain_rate := rock.fire_rate()
	rock.owned[711] = true
	expect(is_equal_approx(rock.fire_rate(), 2.73) and plain_rate < 2.0, "基石 ignores the multishot rate penalty")
	rock.free()

	var polar := Game.new()
	polar.phase = Game.Phase.PLAY
	polar.hp = 100
	polar.max_hp = 100
	polar.owned[313] = true
	polar.hurt(10)
	var after_hit := polar.hp
	polar.immunity = 0.0
	polar.hurt(10)
	expect(after_hit == 90 and polar.hp == 90 and polar.shield_left > 0.0, "余晖 grants a shield after damage")
	polar.free()

	var horn := Game.new()
	horn.phase = Game.Phase.PLAY
	horn.hp = 100
	horn.max_hp = 100
	horn.unicorn_left = 1.0
	horn.hurt(30)
	expect(horn.hp == 100, "白角 blocks damage while invulnerable")
	horn.free()

	var shot := Game.new()
	shot.phase = Game.Phase.PLAY
	shot.owned[714] = true
	var hovering := shot.bullet(Vector2.ZERO, Vector2.RIGHT, 5, 0)
	expect(is_equal_approx(hovering.hang, 0.35), "悬针 makes shots hover")
	shot.free()

	var wrap := Game.new()
	wrap.phase = Game.Phase.PLAY
	wrap.player = Vector2.ZERO
	wrap.owned[715] = true
	var looping := Game.Shot.new(Vector2(330, 0), Vector2(200, 0), 5)
	wrap.shots.append(looping)
	wrap.tick_shots(FRAME)
	expect(looping.wraps == 1 and looping.pos.x < 0.0, "回环 wraps shots around the screen")
	wrap.free()

	var trinity := Game.new()
	trinity.phase = Game.Phase.PLAY
	trinity.player = Vector2.ZERO
	trinity.aim = Vector2.RIGHT
	trinity.owned[713] = true
	var arrow := Game.Shot.new(Vector2(80, 0), Vector2(-142, 0), 17)
	arrow.hostile = true
	arrow.life = 3.0
	trinity.shots.append(arrow)
	trinity.tick_shots(FRAME)
	expect(arrow.life <= 0.0, "却矢 blocks arrows from the front")
	trinity.free()

	var burst := Game.new()
	burst.phase = Game.Phase.PLAY
	burst.player = Vector2.ZERO
	burst.owned[717] = true
	burst.tammy_cd = 0.0
	burst.add_foe(Game.Foe.new(Vector2(100, 0), Game.Kind.MELEE, 50, 40, 6))
	burst.step(FRAME, Vector2.ZERO)
	expect(burst.shots.size() >= 10, "环爆 fires a ten-shot ring")
	burst.free()

	var frost := Game.new()
	frost.phase = Game.Phase.PLAY
	frost.player = Vector2.ZERO
	frost.owned[712] = true
	var target := Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 1.0e9, 40, 6)
	frost.add_foe(target)
	for i in 100:
		frost.strike(target, 1, 0)
	expect(target.frozen > 0.0, "霜触 can freeze on hit")
	frost.free()


func test_new_items() -> void:
	var game := Game.new()
	game.phase = Game.Phase.PLAY
	game.stage = 1
	game.player = Vector2.ZERO
	game.owned[702] = true
	var near := Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 1000, 50, 6)
	game.add_foe(near)
	game.strike(near, 10, 0)
	var near_loss := 1000.0 - near.hp
	var far := Game.Foe.new(Vector2(260, 0), Game.Kind.MELEE, 1000, 50, 6)
	game.add_foe(far)
	game.strike(far, 10, 0)
	var far_loss := 1000.0 - far.hp
	expect(near_loss == 20.0 and far_loss == 5.0, "寸劲 raises close damage and halves distant damage")

	game.owned[703] = true
	game.weapon_cooldowns[0] = 0.0
	game.aim = Vector2.RIGHT
	game.shots.clear()
	game.tick_weapon(0, near)
	expect(game.shots.size() >= 2 and game.shots.any(func(shot): return shot.vel.x < 0.0), "后瞳 adds a backward shot")

	var capped := Game.new()
	capped.phase = Game.Phase.PLAY
	capped.hp = 100
	capped.max_hp = 100
	capped.owned[704] = true
	capped.hurt(60)
	expect(capped.hp == 85, "护心鳞 caps one hit at 15% of max HP")
	capped.free()

	var cross := Game.new()
	cross.phase = Game.Phase.PLAY
	cross.stage = 1
	cross.player = Vector2.ZERO
	cross.owned[701] = true
	var dummy := Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 1.0e9, 50, 6)
	cross.add_foe(dummy)
	for i in 200:
		cross.strike(dummy, 1, 0)
	expect(cross.shots.size() > 0, "十字芒 fires cross shots on hit")
	cross.free()
	game.free()


func test_integrated_combos() -> void:
	var game := Game.new()
	for id in [114, 2, 703]: game.grant(id)
	var foe := Game.Foe.new(Vector2(70, 0), Game.Kind.MELEE, 1000, 0, 6)
	game.add_foe(foe)
	game.tick_weapon(114, foe)
	expect(game.thrust_directions.size() == 3 and game.shots.size() == 1 and game.shots[0].vel.x < 0 and game.shots[0].shard, "triple thrust emits exactly one derived rear shot")
	game.free()

	game = Game.new()
	for id in [579, 2, 701]: game.grant(id)
	foe = Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 10000, 0, 6)
	game.add_foe(foe)
	game.tick_weapon(579, foe)
	var waves := game.shots.filter(func(shot): return not shot.shard)
	var count := game.shots.size()
	expect(waves.size() == 3 and count in [3, 7], "three slashes share one chance to fire the cross")
	for wave in waves:
		for repeat in 20: game.strike(foe, 1, 579, wave)
	expect(game.shots.size() == count, "sword waves cannot roll Cross Ray again on the same target")
	game.free()

	for kind: Game.Kind in [Game.Kind.SLIME, Game.Kind.IMP]:
		game = Game.new()
		game.grant(331)
		game.add_foe(Game.Foe.new(Vector2(20, 0), kind, 2, 0, 6))
		advance_cooker(game, 1)
		expect(game.kills == 1, "cooker awards one kill on a special monster")
		if kind == Game.Kind.SLIME:
			expect(game.foes.size() == 2 and not game.foes[0].split_able, "burn splits a slime into two children")
		else:
			expect(game.foes.is_empty() and game.hp == 92, "burn triggers imp death blast")
		game.free()


func test_special_mobs() -> void:
	var game := Game.new()
	game.phase = Game.Phase.PLAY
	game.stage = 1
	game.player = Vector2.ZERO
	var slime := Game.Foe.new(Vector2(60, 0), Game.Kind.SLIME, 6, 40, 6)
	game.add_foe(slime)
	game.hit(slime, 99)
	var kids := 0
	for foe in game.foes:
		if foe.kind == Game.Kind.SLIME and not foe.split_able:
			kids += 1
	expect(kids == 2, "slime splits into two on death")
	game.hp = 100
	game.immunity = 0
	var imp := Game.Foe.new(Vector2(12, 0), Game.Kind.IMP, 8, 50, 6)
	game.add_foe(imp)
	game.hit(imp, 99)
	expect(game.hp < 100, "imp explodes when it dies")
	game.free()

	var eyed := Game.new()
	eyed.phase = Game.Phase.PLAY
	eyed.stage = 1
	eyed.player = Vector2.ZERO
	eyed.add_foe(Game.Foe.new(Vector2(200, 0), Game.Kind.EYE, 10, 44, 6))
	for i in 400:
		eyed.tick_foes(FRAME)
	expect(eyed.hp < 100, "floating eye's telegraphed beam hits the player")
	eyed.free()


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
	expect(game.orbit_count() == 2, "quad shot keeps both natural stars")
	foe.pos = game.orbit_position(0)
	var side := Game.Foe.new(foe.pos.rotated(PI / 2), Game.Kind.MELEE, 100, 0, 6)
	game.foes.append(side)
	var before := foe.hp
	game.tick_orbits()
	expect(before - foe.hp == 5 and side.hp == 95 and game.effects.filter(func(fx): return fx.type == &"orbit_hit").size() == 4, "one contact pulses in four directions, damaging each covered target once")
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
			if i % 2 == 1: direction = direction.rotated(side * PI / 4)
			expect(game.shots[i].vel.normalized().is_equal_approx(direction), "diagonal volley uses a fixed 45 degree spread and alternates side")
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
	expect(is_equal_approx(front.hp, 97.9), "spare beams do not converge onto a lone small target")
	for pos in [Vector2(0, 132), Vector2(-133, 0), Vector2(0, -135)]:
		game.foes.append(Game.Foe.new(pos, Game.Kind.MINION, 100, 0, 5))
	front.hp = 100
	game.weapon_cooldowns[68] = 0
	game.tick_weapons(FRAME)
	for foe in game.foes:
		expect(is_equal_approx(foe.hp, 97.9), "each of four separate targets receives one beam")
	game.free()

	game = Game.new()
	for id in [68, 330, 120, 1]: game.grant(id)
	game.fire_beams(1, 68, [Vector2.RIGHT, Vector2.UP], Game.Attack.new())
	expect(game.effects.size() == 2, "both simultaneous piercing rays are visible on release")
	game.tick_effects(game.weapon_interval(68))
	expect(game.effects.is_empty(), "old piercing rays expire before the next high-speed volley")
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
	expect(behind.hp == 85, "isolated target takes a full forward and half return hit")
	game.foes.assign([b,behind])
	var zone := {"kind":"ring", "pos":Vector2(300,0), "dir":Vector2.RIGHT, "life":0.9, "hits":{}, "power":4.0, "returned":false, "bounced":false, "attack":Game.Attack.new()}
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
	game.weapon_cooldowns.erase(0)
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
		expect(is_equal_approx(game.orbit_position(0).length(), 48.0), "stone keeps its own inner orbit")
	game.free()


func test_recipes() -> void:
	for reverse in [false, true]:
		var game := Game.new()
		game.weapon_cooldowns.erase(0)
		game.grant(68 if reverse else 149)
		game.grant(149 if reverse else 68)
		game.grant(114)
		expect(game.weapon_cooldowns.size() == 2 and not game.owned.has(114), "third weapon cannot be granted")
		var foe := Game.Foe.new(Vector2(50, 0), Game.Kind.MELEE, 10000, 0, 6)
		game.foes.append(foe)
		for i in 95: game.tick_weapons(FRAME)
		var explosive := 0
		for shot in game.shots:
			if shot.explosive and is_equal_approx(shot.power, 43.5): explosive += 1
		expect(explosive == 1, "explosive fires on its independent clock with its own damage")
		expect(foe.hp < 10000 and game.effects.any(func(fx): return fx.type == &"explode"), "technology beam triggers its Ipecac recipe")
		game.free()


func test_independent_weapon_clocks() -> void:
	for reverse in [false, true]:
		var game := Game.new()
		game.weapon_cooldowns.erase(0)
		game.grant(69 if reverse else 68)
		game.grant(68 if reverse else 69)
		game.weapon_cooldowns[69] = 0.75
		game.foes.append(Game.Foe.new(Vector2(100, 0), Game.Kind.MELEE, 1, 0, 6))
		game.tick_weapons(0.25)
		expect(game.foes.is_empty(), "laser clears the last target")
		expect(is_equal_approx(game.weapon_cooldowns[69], 0.5), "charge advances even when an earlier weapon kills the last target")
		game.tick_weapons(1.0)
		expect(is_zero_approx(game.weapon_cooldowns[69]), "charge finishes during a gap between waves")
		expect(game.shots.is_empty(), "ready weapons do not fire without targets")
		game.foes.append(Game.Foe.new(Vector2(100, 0), Game.Kind.MELEE, 1000, 0, 6))
		game.tick_weapons(FRAME)
		expect(game.shots.size() == 1 and game.shots[0].weapon_id == 69, "charged weapon fires once when a target returns")
		game.free()

	var game := Game.new()
	game.weapon_cooldowns.erase(0)
	game.grant(118)
	game.grant(69)
	game.burst_left = 5
	game.burst_timer = 0.05
	game.weapon_cooldowns[118] = 1.0
	game.weapon_cooldowns[69] = 0.5
	game.tick_weapons(0.25)
	expect(is_equal_approx(game.weapon_cooldowns[69], 0.25), "blood beam burst does not delay another weapon")
	expect(is_equal_approx(game.weapon_cooldowns[118], 1.0), "blood beam does not charge its next burst while emitting")
	game.free()


func test_gun_mounts() -> void:
	var game := Game.new()
	game.grant(149)
	expect(game.hand_offset(0).x < 0 and game.hand_offset(149).x > 0, "guns use opposite hands")
	game.phase = Game.Phase.LEVEL
	game.choices.assign([114])
	game.choose(0)
	game.choose(0)
	expect(game.hand_offset(114) == Game.HANDS[0] and game.hand_offset(149) == Game.HANDS[1], "replacing a gun with a blade preserves the two grips")
	game.gun_fired(149, Vector2.LEFT)
	var shell := game.bullet(game.player, Vector2.LEFT, 4, 149)
	expect(game.gun_dir(149) == Vector2.LEFT and shell.pos == game.player and shell.visual_offset == game.muzzle_offset(149, Vector2.LEFT), "gun points with the shot and offsets only its visual origin")
	game.free()


func test_weapon_roles() -> void:
	var game := Game.new()
	game.grant(153)
	expect(is_equal_approx(game.charge_time(69), 0.75 / 0.42), "quad shot trades charge speed for volley size")
	game.grant(2)
	expect(is_equal_approx(game.charge_time(149), 4.5), "stacked multishot cannot extend a charge past triple time")
	game.free()
	game = Game.new()
	game.grant(114)
	var edge := Game.Foe.new(Vector2(166, 0), Game.Kind.MELEE, 1000, 0, 6)
	var outside := Game.Foe.new(Vector2(167, 0), Game.Kind.MELEE, 1000, 0, 6)
	var graze := Game.Foe.new(Vector2(90, 13), Game.Kind.MELEE, 1000, 0, 6)
	var miss := Game.Foe.new(Vector2(95, -14), Game.Kind.MELEE, 1000, 0, 6)
	var near_target := Game.Foe.new(Vector2(40, 0), Game.Kind.MELEE, 1000, 0, 6)
	game.foes.assign([edge, outside, graze, miss, near_target])
	game.weapon_cooldowns[0] = 10.0
	game.tick_weapon(114, near_target)
	game.step(FRAME, Vector2.ZERO)
	expect(edge.hp == 1000, "thrust windup does not damage early")
	game.step(FRAME, Vector2.ZERO)
	var remaining := 1000.0 - game.damage(114) * 3.25
	expect(is_equal_approx(edge.hp, remaining) and is_equal_approx(graze.hp, remaining) and near_target.hp == remaining, "single thrust hits the lane at peak")
	expect(edge.pos.x == 174 and outside.hp == 1000 and miss.hp == 1000, "tip and side grazes respect body size")
	game.grant(2)
	game.foes.assign([near_target, edge])
	near_target.pos = Vector2(110, 0)
	edge.pos = Vector2(0, 120)
	game.weapon_cooldowns[114] = 0
	game.tick_weapon(114, near_target)
	var lanes := game.thrust_directions.duplicate()
	expect(lanes.size() == 3 and lanes[0] == Vector2.RIGHT and lanes[1] == Vector2.DOWN and not lanes[2].is_equal_approx(lanes[0]), "three distinct aimed and spare thrust lanes on one pose")
	expect(game.effects.back().directions == lanes, "all thrust visuals use the hit directions")
	game.tick_weapons(FRAME)
	expect(near_target.hp == remaining and edge.hp == remaining, "all lanes share the windup")
	game.tick_weapons(FRAME)
	var after := remaining - game.damage(114) * 3.25
	expect(near_target.hp == after and edge.hp == after and game.thrust_directions.is_empty(), "both separate lanes land once on the same peak")
	game.tick_weapons(0.4)
	expect(near_target.hp == after and edge.hp == after, "no follow-up strikes after the fan")
	game.free()

	game = Game.new()
	game.weapon_cooldowns.erase(0)
	game.grant(114)
	game.grant(118)
	game.weapon_cooldowns[118] = 10.0
	game.foes.append(outside)
	game.tick_weapons(FRAME)
	expect(game.effects.is_empty() and game.weapon_cooldowns[114] == 0.0 and game.shots.size() == 3, "distant shards leave thrust ready")
	outside.pos.x = 166
	game.tick_weapons(FRAME)
	expect(not game.thrust_directions.is_empty() and game.shots.size() == 3, "entering reach starts windup without an extra shard volley")
	outside.pos.y = 50
	for n in 5:
		game.tick_effects(FRAME)
		game.tick_weapons(FRAME)
	expect(outside.hp == 1000 and game.thrust_directions.is_empty(), "target can leave the locked lane")
	game.tick_weapons(game.weapon_interval(114) - 6 * FRAME + 0.000001)
	expect(game.shots.size() == 6 and game.weapon_cooldowns[114] > 0.0, "shards keep their cadence during thrust recovery")
	game.free()

	game = Game.new()
	game.grant(579)
	var sword_edge := Game.Foe.new(Vector2(0, 86), Game.Kind.MELEE, 100, 0, 6)
	var sword_outside := Game.Foe.new(Vector2(0, 87), Game.Kind.MELEE, 100, 0, 6)
	var sword_behind := Game.Foe.new(Vector2(0, -30), Game.Kind.MELEE, 100, 0, 6)
	var sword_side := Game.Foe.new(Vector2(55, 30), Game.Kind.MELEE, 100, 0, 6)
	game.foes.assign([sword_edge, sword_outside, sword_behind, sword_side])
	game.tick_weapon(579, sword_edge)
	expect(sword_edge.hp == 93 and sword_outside.hp == 100 and sword_behind.hp == 100 and sword_side.hp == 100, "rotated sword arc excludes back, flank and beyond-tip targets")
	expect(game.shots.size() == 1 and game.shots[0].weapon_id == 579, "forward slash emits one independent wave")
	game.grant(153)
	game.weapon_cooldowns[0] = 10
	game.weapon_cooldowns[579] = 0
	sword_edge.pos = Vector2(40,0)
	game.foes.assign([sword_edge])
	game.shots.clear()
	game.effects.clear()
	var before := sword_edge.hp
	game.tick_weapon(579, sword_edge)
	var arcs := game.effects.filter(func(fx): return fx.type == &"sword_arc")
	expect(game.shots.size() == 4 and arcs.size() == 4 and before > sword_edge.hp, "quad slash releases all waves and arcs together")
	var angles := []
	for i in arcs.size():
		angles.append(arcs[i].vector.angle())
		expect(game.shots[i].vel.normalized().is_equal_approx(arcs[i].vector), "each wave follows its slash")
	expect(angles[0] == 0.0 and angles[1] < 0.0 and angles[2] > 0.0 and angles[3] < angles[1], "spare slashes fan around one foe")
	var after_slash := sword_edge.hp
	for frame in 28: game.tick_weapons(FRAME)
	expect(game.shots.size() == 4 and sword_edge.hp == after_slash, "quad slash has no delayed repeats")
	game.free()

	game = Game.new()
	game.grant(207)
	var foe := Game.Foe.new(Vector2(80, 0), Game.Kind.MELEE, 100, 0, 6)
	var boss := Game.Foe.new(foe.pos, Game.Kind.BOSS, 100, 0, 16)
	game.foes.assign([foe, boss])
	game.tick_orbits()
	expect(is_equal_approx(foe.slow, 0.8) and boss.slow == 0 and boss.hp == 96, "binding orbital slows ordinary foes and still damages bosses")
	foe.slow = 3
	game.elapsed = TAU / 2.8
	game.tick_orbits()
	expect(foe.slow == 3, "binding orbital preserves a longer existing slow")
	game.free()

	game = Game.new()
	game.grant(57)
	var orb := game.orbit_position(0)
	game.enemy_arrow(orb + Vector2(0, 16), Vector2.RIGHT)
	game.enemy_arrow(orb + Vector2(0, 16), Vector2.RIGHT)
	game.tick_shots(FRAME)
	expect(game.shots.size() == 1 and game.block_left == 1, "one arrow blocked at the expanded guard radius starts the shared cooldown")
	game.free()


func test_bot_steering() -> void:
	var game := Game.new()
	bot_last_target = Vector2(160, 0)
	var arrow_origin := Vector2(48, 0)
	game.enemy_arrow(arrow_origin, Vector2.RIGHT)
	expect(steer_bot(game, Vector2.RIGHT).is_equal_approx(Vector2.RIGHT) and game.dash_cooldown == 0, "a retreating arrow does not trigger a dodge")
	game.shots.clear()
	game.enemy_arrow(arrow_origin, Vector2.LEFT)
	game.enemy_arrow(-arrow_origin, Vector2.RIGHT)
	var escape := steer_bot(game, Vector2.RIGHT)
	expect(absf(escape.y) > 0.5 and game.dash_cooldown == 0.0, "walk out of the line of two incoming arrows without dashing")
	game.shots.clear()
	game.player = Vector2(260, 0)
	expect(steer_bot(game, Vector2.RIGHT).x < 0, "return toward the last sighting when enemies leave the screen")
	game.free()


# Replan at 10 Hz using the same eight movement inputs as the keyboard.
func steer_bot(game: Game, previous: Vector2) -> Vector2:
	var visible := game.view_rect()
	var target := game.boss if game.boss and visible.has_point(game.boss.pos) else game.nearest(game.player, [], false, true)
	if target:
		bot_last_target = target.pos
	var nearby: Array[Game.Foe] = []
	for foe in game.foes:
		if visible.has_point(foe.pos) and game.player.distance_squared_to(foe.pos) < 230.0 * 230.0:
			nearby.append(foe)
	var arrows: Array[Game.Shot] = []
	for shot in game.shots:
		if shot.hostile and visible.has_point(shot.pos):
			arrows.append(shot)
	var reach := 130.0
	if game.owned.has(114) or game.owned.has(579) or not game.orbit_order.is_empty():
		reach = 58.0
	var speed := game.move_speed()
	var best := previous
	var best_score := INF
	for index in 8:
		var direction := Vector2.from_angle(index * TAU / 8)
		var velocity := direction * speed
		var danger := 0.0
		for t: float in [0.12, 0.30, 0.48]:
			danger += bot_danger(game, game.player + velocity * t, t, nearby, arrows)
		var endpoint := game.player + velocity * 0.48
		var score := danger * 10.0 + (1.0 - direction.dot(previous)) * 3.0
		if target:
			score += absf(endpoint.distance_to(target.pos + target.velocity * 0.48) - reach) * 0.22
		else:
			score += endpoint.distance_to(bot_last_target) * 0.22
		if score < best_score:
			best_score = score
			best = direction
	if not target and arrows.is_empty() and game.player.distance_to(bot_last_target) < 24.0:
		return Vector2.ZERO
	return best


func bot_danger(game: Game, point: Vector2, t: float, foes: Array[Game.Foe], arrows: Array[Game.Shot]) -> float:
	var risk := 0.0
	for foe in foes:
		var pos := foe.pos + foe.velocity * t
		if foe.boss_kind == 2 and (foe.warn > 0 or foe.charge > 0):
			var charge_time := clampf(t - foe.warn, 0.0, 0.525 if foe.warn > 0 else foe.charge)
			pos = foe.pos + foe.dash_dir * 500.0 * charge_time
		var clearance := point.distance_to(pos) - foe.body - 7.0
		risk += maxf(0, 17.0 - clearance)
	for arrow in arrows:
		if arrow.life < t: continue
		var closest := Geometry2D.get_closest_point_to_segment(point, arrow.pos + arrow.vel * (t - 0.08), arrow.pos + arrow.vel * (t + 0.08))
		risk += maxf(0, 18.0 - point.distance_to(closest)) * 2.0
	if game.boss and game.boss_windup > 0 and absf(t - game.boss_windup) < 0.2:
		risk += maxf(0, game.boss.body + 45.0 - point.distance_to(game.boss_mark)) * 2.0
	for zone in game.hazards:
		if zone.kind != "aim" and zone.kind != "sweep": continue
		var active_time := t - float(zone.life) if zone.kind == "aim" else t
		var duration := 0.55 if zone.kind == "aim" else float(zone.life)
		if active_time < 0 or active_time > duration: continue
		var heading := Vector2.from_angle(zone.angle + 2.15 * active_time)
		var offset: Vector2 = point - zone.pos
		if offset.dot(heading) >= 0 and offset.dot(heading) <= Game.SWEEP_LENGTH:
			risk += maxf(0, Game.SWEEP_WIDTH * 0.5 + 15.0 - absf(offset.cross(heading))) * 2.0
	return risk


func play_run(game: Game) -> void:
	bot_last_target = game.player
	seed(5727)
	var rewards := 0
	var first_upgrade := 0.0
	# Only walking and selecting offered cards drive this playthrough.
	var direction := Vector2.RIGHT
	for frame in 60000:
		if frame % 6 == 0:
			direction = steer_bot(game, direction)
		game.step(FRAME, direction)
		if game.phase in [Game.Phase.REWARD, Game.Phase.LEVEL]:
			if first_upgrade == 0.0: first_upgrade = game.elapsed
			if game.phase == Game.Phase.REWARD: rewards += 1
			var pick := 0
			for preferred in [118,68,182,395,114,331,4,12,330,245,2,153,51,1,25,108,313,11,494,48,150,244,618,104,224]:
				if preferred in game.choices:
					pick = game.choices.find(preferred)
					break
			press(KEY_1 + pick)
			if game.pending_weapon != -1: press(KEY_1)
		if game.phase in [Game.Phase.VICTORY, Game.Phase.DEFEAT]: break
	print("Seed 5727: %.1fs, %d kills, floor %d, %d upgrades, %d boss rewards, %d HP" % [game.elapsed, game.kills, game.stage, game.level - 1, rewards, game.hp])
	expect(first_upgrade >= 8 and first_upgrade <= 30, "opening allows combat before the first choice")
	# Balance is not asserted here: the scripted bot is a smoke test, not a difficulty gauge.
	expect(game.kills >= 10 and game.level >= 2, "the run keeps fighting and levelling")
	expect(game.phase in [Game.Phase.PLAY, Game.Phase.LEVEL, Game.Phase.REWARD, Game.Phase.VICTORY, Game.Phase.DEFEAT], "run ends in a valid phase")

func test_damage_layers() -> void:
	var game := Game.new()
	game.grant(51)
	expect(is_equal_approx(game.damage(), 4.5), "base damage +1 adds exactly one point")
	game.grant(182)
	game.grant(4)
	expect(is_equal_approx(game.damage(), 10.45), "base additions and percentage additions are separate layers")
	game.grant(12)
	expect(is_equal_approx(game.damage(), 12.1), "omen and soil add independently without hidden exclusion")
	game.grant(245)
	game.grant(330)
	expect(is_equal_approx(game.damage(), 9.35), "rapid damage penalty joins the additive pool and twin trades attack speed")
	game.grant(149)
	expect(is_equal_approx(game.base_damage(149), game.base_damage() + 40), "cannon bonus belongs to its own base damage")
	game.free()
	game = Game.new()
	game.grant(169)
	var slow_rate := game.fire_rate()
	game.grant(245)
	expect(is_equal_approx(game.fire_rate(), slow_rate * 0.8) and is_equal_approx(game.damage(), 3.5 * 1.7), "giant and twin have no hidden base bonus or speed exemption")
	game.grant(122)
	game.grant(373)
	game.hp = 33
	game.hit_count = 20
	expect(is_equal_approx(game.damage_bonus(), 1.6), "low health and capped combo add to the same bonus pool")
	game.free()
	var criticals := 0
	for n in 40:
		game = Game.new()
		game.grant(150)
		game.grant(494)
		game.grant(104)
		var main := Game.Foe.new(Vector2(100, 0), Game.Kind.BOSS, 1000, 0, 16)
		var chain := Game.Foe.new(Vector2(130, 0), Game.Kind.MELEE, 1000, 0, 6)
		chain.marked = 3
		game.foes.assign([main, chain])
		seed(n)
		game.strike(main, 10.0, 0)
		if is_equal_approx(main.hp, 980): criticals += 1
		expect(is_equal_approx(chain.hp, 988), "secondary lightning uses pre-critical power and target vulnerability once")
		expect(game.shots.size() == 2 and is_equal_approx(game.shots[0].power, 5), "split shards do not inherit the parent's critical multiplier")
		game.free()
	expect(criticals > 0, "secondary-effect checks include actual critical hits")

func test_locked_blood_burst() -> void:
	for empty_after_kill in [false, true]:
		var game := Game.new()
		game.grant(118)
		game.weapon_cooldowns[0] = 100
		game.weapon_cooldowns[118] = 0
		var first := Game.Foe.new(Vector2(80, 0), Game.Kind.MELEE, 1, 0, 6)
		var other := Game.Foe.new(Vector2(0, 100), Game.Kind.MELEE, 100, 0, 6)
		game.foes.append(first)
		if not empty_after_kill: game.foes.append(other)
		game.tick_weapons(FRAME)
		expect(first.hp <= 0 and game.burst_left == 8, "release immediately fires the first of nine locked pulses")
		for i in 8: game.tick_weapons(0.6 / 9)
		expect(game.burst_left == 0 and game.burst_directions.is_empty(), "burst completes even when every target is dead")
		var pulses := game.effects.filter(func(fx): return fx.type == &"blood")
		expect(pulses.size() == 9 and other.hp == 100, "nine pulses keep their direction instead of switching to the side target")
		for pulse in pulses:
			expect(is_zero_approx(pulse.vector.y) and pulse.vector.x > 0, "each pulse keeps the release direction")
		if empty_after_kill: game.foes.append(other)
		game.tick_weapons(1.1)
		expect(other.hp < 100 and game.burst_directions[0].is_equal_approx(Vector2.DOWN), "the next charged attack may select a new direction")
		game.free()
	var game := Game.new()
	game.grant(118)
	game.grant(245)
	game.weapon_cooldowns[0] = 100
	game.weapon_cooldowns[118] = 0
	var right := Game.Foe.new(Vector2(60, 0), Game.Kind.MELEE, 1, 0, 6)
	var down := Game.Foe.new(Vector2(0, 70), Game.Kind.MELEE, 1, 0, 6)
	var left := Game.Foe.new(Vector2(-100, 0), Game.Kind.MELEE, 100, 0, 6)
	game.foes.assign([right, down, left])
	game.tick_weapons(FRAME)
	for i in 8: game.tick_weapons(0.6 / 9)
	expect(right.hp <= 0 and down.hp <= 0 and left.hp == 100, "multishot locks each beam separately without reallocating killed targets")
	game.free()
	game = Game.new()
	game.grant(118)
	game.weapon_cooldowns[0] = 100
	var moving_target := Game.Foe.new(Vector2(80, 0), Game.Kind.MELEE, 100, 0, 6)
	game.foes.append(moving_target)
	game.tick_weapons(0.5)
	expect(game.burst_left == 0 and moving_target.hp == 100, "charging does not emit early")
	moving_target.pos = Vector2(0, 80)
	game.tick_weapons(0.5)
	expect(game.burst_directions[0].is_equal_approx(Vector2.DOWN) and moving_target.hp < 100, "charge tracks the target until the moment of release")
	game.free()
	game = Game.new()
	game.grant(68)
	game.weapon_cooldowns[0] = 100
	var east := Game.Foe.new(Vector2(80, 0), Game.Kind.MELEE, 1, 0, 6)
	var south := Game.Foe.new(Vector2(0, 100), Game.Kind.MELEE, 100, 0, 6)
	game.foes.assign([east,south])
	game.tick_weapons(FRAME)
	game.tick_weapons(0.21)
	expect(east.hp <= 0 and south.hp < 100, "separate short laser pulses still retarget")
	game.free()


func test_attack_reset_and_extra_clocks() -> void:
	var game := Game.new()
	game.grant(118)
	game.grant(244)
	game.grant(331)
	game.extra_laser_left = 0.8
	game.tick_weapons(1.0)
	expect(game.extra_laser_left == 0, "extra attack clocks finish without a target")
	expect(game.shots.is_empty() and game.effects.is_empty(), "ready extra attacks wait for targets")
	game.burst_left = 8
	game.burst_timer = 0.05
	game.burst_directions.assign([Vector2.RIGHT])
	game.bullet(Vector2.ZERO, Vector2.RIGHT, 1, 0)
	game.dev_jump_to_boss(2)
	expect(game.burst_left == 0 and game.burst_timer == 0 and game.burst_directions.is_empty() and game.shots.is_empty(), "developer jump clears the entire active volley")
	game.tick_weapons(FRAME)
	expect(game.extra_laser_left > 0, "ready extra attacks fire when a target appears")
	game.free()


func test_orbit_cache_updates() -> void:
	var game := Game.new()
	game.weapon_cooldowns.erase(0)
	game.grant(73)
	expect(game.orbit_count() == 1 and game.orbit_position(0) == Vector2(48, 0), "initial orbit layout and position")
	game.grant(233)
	expect(game.orbit_count() == 3, "planet contributes two independent orbitals")
	game.grant(245)
	expect(game.orbit_count() == 3, "multishot preserves the natural orbital count")
	game.elapsed = 0.5
	var before := game.orbit_position(0)
	game.player = Vector2(30, 40)
	expect(game.orbit_position(0).is_equal_approx(before + game.player), "player movement invalidates positions without advancing time")
	game.grant(1)
	expect(not game.orbit_position(0).is_equal_approx(before + game.player), "fire rate pickup invalidates orbit positions")
	game.elapsed = 0
	game.grant(221)
	expect(is_equal_approx(game.orbit_position(0).distance_to(game.player), 57.6), "orbit radius pickup invalidates positions")
	game.planet_radius = 150
	expect(is_equal_approx(game.orbit_position(2).distance_to(game.player), 150), "planet radius changes invalidate positions")
	game.grant(2)
	game.grant(153)
	game.grant(358)
	expect(game.orbit_count() == 3, "stacked bonuses do not add orbital bodies")
	game.free()


func test_shared_weapon_numbers() -> void:
	var game := Game.new()
	expect(is_equal_approx(game.weapon_multiplier(68), 0.6) and is_equal_approx(game.weapon_multiplier(69), 3.5), "shared baseline weapon multipliers")
	game.weapon_cooldowns.erase(0)
	game.grant(118)
	game.grant(68)
	game.grant(48)
	expect(is_equal_approx(game.damage(118), 3.5 * 1.45) and game.weapon_multiplier(118) == 1, "blood synergy and piercing join the same bonus pool")
	expect(game.weapon_is_charged(118), "blood starts as a charged burst")
	game.grant(330)
	expect(game.weapon_is_charged(118) and is_equal_approx(game.weapon_interval(118), 0.5), "rapid fire shortens charging while preserving the locked burst")
	game.free()


func test_shot_broad_phase() -> void:
	var game := Game.new()
	seed(407)
	for i in 135:
		game.foes.append(Game.Foe.new(Vector2(randf_range(-300, 300), randf_range(-200, 200)), Game.Kind.MELEE, 100, 0, randf_range(5, 48)))
	for sample in 80:
		var start := Vector2(randf_range(-320, 320), randf_range(-220, 220))
		var finish := start if sample % 10 == 0 else Vector2(randf_range(-320, 320), randf_range(-220, 220))
		var shot := Game.Shot.new(finish, Vector2.ZERO, 1)
		shot.hits.append(game.foes[sample])
		var expected: Array[Game.Foe] = []
		var entry := {}
		for foe in game.foes:
			if foe in shot.hits: continue
			var radius: float = foe.body + 3
			var t := 0.0
			if start.distance_squared_to(foe.pos) > radius * radius:
				if start == finish: continue
				t = Geometry2D.segment_intersects_circle(start, finish, foe.pos, radius)
				if t < 0: continue
			expected.append(foe)
			entry[foe] = t
		expected.sort_custom(func(a, b): return entry[a] < entry[b])
		expect(game.shot_contacts(shot, start) == expected, "broad phase preserves all exact contacts and penetration ordering")
	game.free()


func test_attack_effect_boundaries() -> void:
	# One release: repeated direct hits, a shared crit roll, one proc per target.
	var game := Game.new()
	for id in [150,494,373,104]: game.grant(id)
	var main := Game.Foe.new(Vector2(100,0), Game.Kind.MELEE, 1000, 0, 6)
	var chain := Game.Foe.new(Vector2(160,0), Game.Kind.MELEE, 1000, 0, 6)
	game.foes.assign([main,chain])
	var attack := Game.Attack.new()
	attack.criticals[main] = true
	for i in 9: game.strike(main, 10, 118, null, attack)
	expect(main.hp == 820 and chain.hp == 990 and game.hit_count == 1, "nine direct hits share one x2 crit and one lightning proc")
	game.strike(main, 10, 118)
	expect(chain.hp == 980 and game.hit_count == 2, "a separate release has its own proc allowance")
	game.free()

	# Real blood emission keeps the same context even after its initial target dies.
	game = Game.new()
	for id in [118,494,5]: game.grant(id)
	main = Game.Foe.new(Vector2(80,0), Game.Kind.MELEE, 1000, 0, 6)
	chain = Game.Foe.new(Vector2(80,50), Game.Kind.MELEE, 1000, 0, 6)
	game.foes.assign([main,chain])
	game.aim = Vector2.RIGHT
	game.weapon_cooldowns[118] = 0
	game.tick_weapon(118,main)
	for i in 8:
		game.burst_timer = 0
		game.tick_blood_burst()
	expect(is_equal_approx(main.hp, 1000 - 9.5 * 3.5) and chain.hp == 996.5, "blood has nine main pulses, one half return, and one proc per release")
	game.free()

	# Every ray of one real multi-beam volley shares its context.
	game = Game.new()
	for id in [68,153,494]: game.grant(id)
	main = Game.Foe.new(Vector2(40,0), Game.Kind.BOSS, 1000, 0, 30)
	chain = Game.Foe.new(Vector2(40,65), Game.Kind.MELEE, 1000, 0, 6)
	game.foes.assign([main,chain])
	game.fire_beams(10,68,[Vector2.RIGHT,Vector2.RIGHT,Vector2.RIGHT,Vector2.RIGHT])
	expect(main.hp == 960 and chain.hp == 990, "overlapping beams retain direct damage without duplicating lightning")
	game.free()

	# Different triggering enemies cannot multiply splash damage on a third enemy.
	game = Game.new()
	game.grant(104)
	main = Game.Foe.new(Vector2(100,0), Game.Kind.MELEE, 1000,0,6)
	chain = Game.Foe.new(Vector2(100,10), Game.Kind.MELEE,1000,0,6)
	var third := Game.Foe.new(Vector2(100,20),Game.Kind.MELEE,1000,0,6)
	game.foes.assign([main,chain,third])
	attack = Game.Attack.new()
	game.strike(main,10,118,null,attack)
	expect(main.hp == 990 and chain.hp == 995, "blood splash excludes its direct target")
	game.strike(chain,10,118,null,attack)
	expect(third.hp == 995, "overlapping splash applies once per effect and target in a release")
	game.additional_area(third.pos,28,15,attack,401)
	game.additional_area(third.pos,28,15,attack,401)
	expect(third.hp == 980, "delayed explosions share the same per-effect allowance")
	game.free()

	# Derived projectiles cannot crit, execute, apply statuses or create other effects.
	game = Game.new()
	for id in [150,496,103,618,494,104,224,373,169,5,48]: game.grant(id)
	main = Game.Foe.new(Vector2(30,0),Game.Kind.MELEE,1000,0,6)
	chain = Game.Foe.new(Vector2(60,0),Game.Kind.MELEE,1000,0,6)
	game.foes.assign([main,chain])
	var shard := game.bullet(Vector2.ZERO,Vector2.RIGHT,5,0,true)
	for i in 20: game.strike(main,5,0,shard)
	expect(main.hp == 900 and chain.hp == 1000 and main.poison == 0 and main.marked == 0, "fragments deal only their explicit damage")
	expect(game.hit_count == 0 and game.shots.size() == 1 and game.hazards.is_empty(), "fragments do not build combo or trigger new effects")
	shard.excluded = main
	shard.pos = Vector2(20,0)
	shard.returned = true
	shard.hits.clear()
	var contacts := game.shot_contacts(shard,Vector2(40,0))
	expect(not contacts.has(main), "returning fragment still excludes its original target")
	game.free()

	# Multiple ground fires refresh coverage, but never stack damage on one target.
	game = Game.new()
	main = Game.Foe.new(Vector2.ZERO,Game.Kind.MELEE,100,0,6)
	game.foes.append(main)
	game.hazards.append({"kind":"fire","pos":Vector2.ZERO,"life":2.0,"power":4.0})
	game.hazards.append({"kind":"fire","pos":Vector2.ZERO,"life":2.0,"power":8.0})
	game.tick_hazards(FRAME)
	expect(main.hp == 92, "overlapping fire uses the strongest tick")
	game.elapsed += 0.2
	game.tick_hazards(0.2)
	expect(main.hp == 92, "fire cadence is shared per target")
	game.elapsed += 0.2
	game.tick_hazards(0.2)
	expect(main.hp == 84, "fire resumes after the shared interval")
	game.free()
