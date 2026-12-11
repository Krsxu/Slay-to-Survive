extends Node2D

const Items = preload("res://items.gd")
enum Phase { PLAY, LEVEL, REWARD, VICTORY, DEFEAT, TITLE, BOSS_DEATH }
enum Kind { MELEE, ARCHER, ELITE, BOSS, MINION, SLIME, IMP, EYE }
const BOW_DRAW_TIME := 0.36
const DASH_TIME := 0.17
const DASH_COOLDOWN := 1.5
const HERO_SCREEN := Vector2(320, 204)
const SCREEN := Vector2(640, 384)
const CRIT_MULTIPLIER := 2.0
const COOKER_RADIUS := 64.0
const START_HEALTH := 100
const LEVEL_HEAL := 17
const LEVEL_PICK_INTERVALS := [8.0, 12.0, 18.0]
const UPGRADES_PER_FLOOR: Array[int] = [3, 3, 3]
const LEVEL_XP := [[35, 100, 180], [280, 420, 600], [480, 720, 1000]]
const BOSS_WINDUP_TIME := 0.9
const SWEEP_LENGTH := 760.0
const SWEEP_WIDTH := 80.0
const GUARD_BLOCK_RADIUS := 18.0
const PISTOL_LOCK_RANGE := 200.0
const REFRACT_RANGE := 120.0
const THRUST_LENGTH := 160.0
const THRUST_HALF_WIDTH := 7.0
const THRUST_PEAK := 2.0 / 60.0
const THRUST_DURATION := 0.10
const SWORD_REACH := 80.0
const SWORD_CELL := Vector2(64, 47)
const SWORD_PIVOT := Vector2(3, 19.5)
const SWORD_SCALE := SWORD_REACH / 57.0
const WAVE_RADIUS := 7.0
# Filled sweep of the visible blade across the 64 x 47 frames, in sheet coordinates.
static var sword_outline := PackedVector2Array([
	Vector2(3, 11), Vector2(12, 4), Vector2(24, 1), Vector2(36, 1),
	Vector2(45, 3), Vector2(53, 7), Vector2(57, 11), Vector2(60, 16),
	Vector2(60, 23), Vector2(57, 28), Vector2(53, 33), Vector2(45, 36),
	Vector2(33, 38), Vector2(25, 36), Vector2(13, 32), Vector2(4, 29), Vector2(3, 20),
])
const SHOT_SPEED := 285.0
# Enemy density multiplier: spawn cadence and the simultaneous foe budget scale together.
const DENSITY := 3.0
const FOE_CAP := 135
const START_FOES := [Vector2(106, -43), Vector2(-105, 94), Vector2(135, 64)]
const ESCORT_ANGLES := [-0.11, 0.11, -0.22, 0.22]
# Indexed by stage - 1; calibrated for three upgrades per floor.
const LEADER_HP := [10, 30, 60]
const ELITE_HP := [40, 120, 240]
const MINION_HP := [4.0, 12.0, 24.0]
const LEADER_DAMAGE := [17, 19, 21]
const CONTACT_DAMAGE := {
	Kind.MELEE: LEADER_DAMAGE, Kind.ARCHER: LEADER_DAMAGE,
	Kind.ELITE: [34, 37, 40], Kind.BOSS: [50, 55, 60], Kind.MINION: [8, 9, 10],
	Kind.SLIME: [12, 13, 15], Kind.IMP: [20, 23, 25], Kind.EYE: [0, 0, 0],
}
const BASE_XP := {Kind.MELEE: 5, Kind.ARCHER: 5, Kind.ELITE: 20, Kind.BOSS: 0, Kind.MINION: 1, Kind.SLIME: 6, Kind.IMP: 8, Kind.EYE: 12}
# A boss body is three times wider, so merely touching it costs much less than a telegraphed slam.
const BOSS_CONTACT := [24, 26, 28]

class Foe:
	var pos: Vector2
	var previous_pos: Vector2
	var velocity := Vector2.ZERO
	var kind: Kind
	var hp: float
	var max_hp: float
	var speed: float
	var body: float
	var xp_reward: int
	var aim := Vector2.DOWN
	var skill := 0.0
	var frozen := 0.0
	var poison := 0.0
	var fire_next := 0.0
	var slow := 0.0
	var fear := 0.0
	var confusion := 0.0
	var charm := 0.0
	var marked := 0.0
	var cooker_stacks := 0
	var cooker_gain_at := INF
	var cooker_burn_at := INF
	var cooker_ticks_left := 0
	var cooker_flash_until := 0.0
	var bite := 0.0
	var spatial_order := 0
	var spatial_cell := Vector2i.ZERO
	var orbit_hits := {}
	var flash := 0.0
	var bow_draw_left := 0.0
	var split_able := true
	var rest := 0.0
	# Boss-only state: archetype plus its own attack timers.
	var boss_kind := 0
	var warn := 0.0
	var charge := 0.0
	var dash_dir := Vector2.ZERO
	var spiral_dir := Vector2.ZERO
	var summon := 0.0
	var sweep := 0.0
	var volley := 0.0
	var sweep_next := false

	func _init(at: Vector2, type: Kind, health: float, pace: float, radius: float) -> void:
		pos = at
		previous_pos = at
		kind = type
		hp = health
		max_hp = health
		speed = pace
		body = radius
		xp_reward = BASE_XP[type]
		skill = 1.1 if type == Kind.ARCHER else 3.0

class Attack:
	# One release owns these records until its last projectile or hazard expires.
	var criticals := {}
	var procs := {}
	var effects := {}

	func claim(effect_id: int, foe: Foe) -> bool:
		if not effects.has(effect_id): effects[effect_id] = {}
		if effects[effect_id].has(foe): return false
		effects[effect_id][foe] = true
		return true

class FoeIndex:
	const CELL := 32.0
	var cells := {}
	var order := {}
	var actors: Array[Foe] = []
	var queries := {}
	var max_body := 0.0

	func key(at: Vector2) -> Vector2i:
		return Vector2i(floori(at.x / CELL), floori(at.y / CELL))

	func clear() -> void:
		cells.clear()
		order.clear()
		actors.clear()
		queries.clear()
		max_body = 0.0

	func add(foe: Foe) -> void:
		var cell := key(foe.pos)
		foe.spatial_order = actors.size()
		foe.spatial_cell = cell
		if not cells.has(cell): cells[cell] = []
		cells[cell].append(foe.spatial_order)
		order[foe] = true
		actors.append(foe)
		max_body = maxf(max_body, foe.body)
		queries.clear()

	func remove(foe: Foe) -> void:
		if not order.has(foe): return
		var cell := foe.spatial_cell
		cells[cell].erase(foe.spatial_order)
		if cells[cell].is_empty(): cells.erase(cell)
		order.erase(foe)
		queries.clear()

	func move(foe: Foe, to: Vector2) -> void:
		var old := foe.spatial_cell
		var cell := key(to)
		if old == cell or not order.has(foe): return
		cells[old].erase(foe.spatial_order)
		if cells[old].is_empty(): cells.erase(old)
		if not cells.has(cell): cells[cell] = []
		cells[cell].append(foe.spatial_order)
		foe.spatial_cell = cell
		queries.clear()

	func query(low: Vector2, high: Vector2) -> Array[Foe]:
		var first := key(low)
		var last := key(high)
		var bounds := Vector4i(first.x, first.y, last.x, last.y)
		if queries.has(bounds): return queries[bounds]
		var indices: Array[int] = []
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if cells.has(cell): indices.append_array(cells[cell])
		# Native integer sorting preserves the original order without script callbacks.
		indices.sort()
		var result: Array[Foe] = []
		for index in indices: result.append(actors[index])
		queries[bounds] = result
		return result

class Shot:
	var visual_offset := Vector2.ZERO
	var pos: Vector2
	var vel: Vector2
	var power: float
	var hostile := false
	var weapon_id := 0
	var shard := false
	var has_split := false
	var explosive := false
	var bounced := false
	var returned := false
	var hang := 0.0
	var wraps := 0
	var life := 4.0
	var hits: Array[Foe] = []
	var target: Foe
	var attack: Attack
	var excluded: Foe # A fragment never hits the enemy that produced it, even on return.

	func _init(at: Vector2, velocity: Vector2, amount: float) -> void:
		pos = at
		vel = velocity
		power = amount

class Effect:
	var directions: Array[Vector2] = []
	var gun := -1
	var emitted := 0.0
	var muzzle := Vector2.ZERO
	var type: StringName
	var pos: Vector2
	var vector: Vector2
	var radius: float
	var life: float
	var duration: float

	func _init(label: StringName, at: Vector2, direction: Vector2, size: float, seconds: float) -> void:
		type = label
		pos = at
		vector = direction
		radius = size
		life = seconds
		duration = seconds

var phase := Phase.PLAY
var stage := 1
var floor_levels := 0
var level := 1
var elapsed := 0.0
var player := Vector2.ZERO
var facing := Vector2.RIGHT
var aim := Vector2.RIGHT
var moving := false
var dash_left := 0.0
var dash_cooldown := 0.0
var dash_vector := Vector2.RIGHT
var immunity := 0.0
var hp := START_HEALTH
var max_hp := START_HEALTH
var xp := 0
var next_level_pick := 0.0
var kills := 0
var choices: Array[int] = []
var pending_weapon := -1
var owned := {}
var weapon_cooldowns := {0: 0.0} # Equipment in slot order, starting with the pistol.
var diagonal_side := {} # Alternate independently for weapons with different firing rates.
var cooker_glow := 0.0
var thrust_directions: Array[Vector2] = []
var thrust_impact_left := 0.0
var thrust_power := 0.0
var shard_volley_left := 0.0
var extra_laser_left := 0.0
var block_left := 0.0
var trinity_left := 0.0
var polaroid_cd := 0.0
var shield_left := 0.0
var unicorn_cd := 0.0
var unicorn_left := 0.0
var tammy_cd := 6.0
var burst_left := 0
var burst_timer := 0.0
var burst_directions: Array[Vector2] = []
var burst_attack: Attack
var burst_power := 0.0
var hit_count := 0
var rage := 0.0
var revived := false
const ORBIT_POWER := {73: 6, 57: 2, 207: 4, 172: 8, 233: 5}
var orbit_order: Array[int] = []
var orbit_layout: Array[int] = []
var orbit_positions: Array[Vector2] = []
var orbit_position_stamp := Vector4(INF, INF, INF, INF)
var orbit_position_rate := -1.0
var planet_radius := 40.0
var boss: Foe
var dying_boss: Foe
var boss_death_time := 0.0
var boss_mark := Vector2.ZERO
var boss_windup := 0.0
var boss_windup_total := BOSS_WINDUP_TIME
var boss_jump_from := Vector2.ZERO
var boss_opening := false
var spawn_left := 1.0
var spawn_count := 0
var variants_enabled := true
var menu_open := false
var inv_page := 0
var foe_index := FoeIndex.new()
var indexing := false
var foes: Array[Foe] = []
var shots: Array[Shot] = []
var effects: Array[Effect] = []
var hazards: Array[Dictionary] = []
var sound_bank := {
	&"slash": preload("res://assets/slash.wav"),
	&"thrust": preload("res://assets/thrust.wav"),
	&"dash": preload("res://assets/dash.wav"),
	&"hurt": preload("res://assets/hurt.wav"),
	&"level": preload("res://assets/level.wav"),
}
var sound_players := {}


const LANGUAGE_FILE := "user://language.cfg"

func _enter_tree() -> void:
	var settings := ConfigFile.new()
	var language := "en"
	if settings.load(LANGUAGE_FILE) == OK and settings.get_value("ui", "language", "en") == "zh":
		language = "zh"
	TranslationServer.set_locale(language)
	# The dev panel reads the phase in its own _ready(), before the parent's.
	phase = Phase.TITLE if DisplayServer.get_name() != "headless" else Phase.PLAY


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		for sound in sound_bank:
			var audio := AudioStreamPlayer.new()
			audio.stream = sound_bank[sound]
			add_child(audio)
			sound_players[sound] = audio
	for at: Vector2 in START_FOES:
		add_foe(Foe.new(at, Kind.MELEE, LEADER_HP[0], 37.0, 6.0))


func switch_language() -> void:
	var language := "zh" if TranslationServer.get_locale() == "en" else "en"
	TranslationServer.set_locale(language)
	var settings := ConfigFile.new()
	settings.set_value("ui", "language", language)
	if settings.save(LANGUAGE_FILE) != OK: push_warning("Could not save language preference")


func start_run() -> void:
	if phase != Phase.TITLE:
		return
	phase = Phase.PLAY
	menu_open = false
	inv_page = 0
	play_sound(&"level", -9)


func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.BOSS_DEATH: return
	if event is InputEventKey and event.pressed and not event.echo:
		if phase == Phase.TITLE:
			start_run()
			return
		match event.physical_keycode:
			KEY_TAB:
				if phase == Phase.PLAY:
					menu_open = not menu_open
					inv_page = 0
				return
			KEY_ESCAPE:
				if pending_weapon != -1:
					pending_weapon = -1
				elif menu_open:
					menu_open = false
				return
			KEY_Q, KEY_E:
				if menu_open:
					inv_page = maxi(0, inv_page + (-1 if event.physical_keycode == KEY_Q else 1))
				return
			KEY_SPACE:
				if phase == Phase.PLAY and not menu_open:
					start_dash(read_direction())
			KEY_X:
				if phase == Phase.REWARD and pending_weapon == -1:
					finish_floor()
			KEY_R:
				if phase in [Phase.VICTORY, Phase.DEFEAT]:
					get_tree().reload_current_scene()
			KEY_1, KEY_2, KEY_3:
				if not menu_open:
					choose(event.physical_keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse: Vector2 = event.position
		if phase == Phase.TITLE:
			start_run()
			return
		if menu_open:
			return
		if phase in [Phase.LEVEL, Phase.REWARD]:
			if pending_weapon != -1 and skip_rect().has_point(mouse):
				pending_weapon = -1
				return
			if phase == Phase.REWARD and skip_rect().has_point(mouse):
				finish_floor()
				return
			for index in displayed_choices().size():
				if card_rect(index).has_point(mouse):
					choose(index)
					return
		elif phase in [Phase.VICTORY, Phase.DEFEAT] and restart_rect().has_point(mouse):
			get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if phase == Phase.TITLE or menu_open:
		return
	if phase == Phase.BOSS_DEATH:
		step(delta, Vector2.ZERO)
	elif phase == Phase.PLAY:
		var direction := read_direction()
		if elapsed > 0.0 or direction != Vector2.ZERO or dash_left > 0.0:
			step(delta, direction)


func read_direction() -> Vector2:
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	return Vector2(float(right) - float(left), float(down) - float(up)).normalized()


func tick_effects(delta: float) -> void:
	var kept := 0
	for fx in effects:
		fx.life -= delta
		if fx.life > 0.0:
			effects[kept] = fx
			kept += 1
	effects.resize(kept)


func effect(type: StringName, at: Vector2, vector: Vector2, radius: float, duration: float) -> void:
	effects.append(Effect.new(type, at, vector, radius, duration))


func play_sound(sound: StringName, volume: float) -> void:
	var audio: AudioStreamPlayer = sound_players.get(sound)
	if audio != null:
		audio.volume_db = volume
		audio.play()


func card_rect(index: int) -> Rect2:
	var start := 117 if pending_weapon != -1 else 14
	return Rect2(start + index * 206, 123, 198, 146)


func skip_rect() -> Rect2:
	return Rect2(250, 283, 140, 32)


func restart_rect() -> Rect2:
	return Rect2(254, 249, 132, 33)


func start_dash(direction: Vector2) -> void:
	if phase != Phase.PLAY or dash_cooldown > 0.0:
		return
	dash_vector = direction if direction != Vector2.ZERO else facing
	dash_left = DASH_TIME
	dash_cooldown = DASH_COOLDOWN
	immunity = maxf(immunity, 0.5)
	play_sound(&"dash", -9.0)


func has_item(id: int) -> int:
	return int(owned.has(id))


func last_stand_active() -> bool:
	return owned.has(122) and hp * 10 <= max_hp * 3


func move_speed_ratio() -> float:
	var bonus := has_item(120) + has_item(101) + has_item(12)
	if last_stand_active():
		bonus += 1
	var penalty := 0.0 if owned.has(711) else (has_item(121) + has_item(129)) * 0.2
	return clampf(1 + bonus * 0.3 - penalty, 0.1, 2.0)


func move_speed() -> float:
	return 120.0 * move_speed_ratio()


func fire_rate() -> float:
	var tears := 0.7 * has_item(1) + 1.7 * has_item(120) + 0.5 * (has_item(101) + has_item(309) + has_item(12))
	var rate := clampf(2.73 + tears, 0.5, 5.0)
	if owned.has(330): rate *= 2.0
	if not owned.has(711):
		if owned.has(245): rate *= 0.8
		if owned.has(2): rate *= 0.51
		if owned.has(153): rate *= 0.42
		if owned.has(169): rate *= 0.6
	return minf(120.0, rate)


func base_damage(weapon_id := 0) -> float:
	var bonus := has_item(51) + has_item(121) + has_item(182) + rage
	bonus += 0.2 * has_item(101)
	if not owned.has(711): bonus -= 0.4 * has_item(120)
	if owned.has(493): bonus += floorf((max_hp - hp) / 17.0) * 0.4
	if weapon_id == 149: bonus += 40.0
	return maxf(0.1, 3.5 + bonus)


func damage_bonus(weapon_id := 0) -> float:
	var bonus := 0.3 * (has_item(4) + has_item(12)) + 0.6 * has_item(182) + 0.7 * has_item(169)
	if owned.has(330) and not owned.has(711): bonus -= 0.5
	if last_stand_active(): bonus += 0.4
	if owned.has(373): bonus += mini(10, hit_count) * 0.05
	if (weapon_id in [68,118,395] or ORBIT_POWER.has(weapon_id)) and owned.has(48): bonus += 0.15
	if (weapon_id in [114,579] or ORBIT_POWER.has(weapon_id)) and owned.has(5): bonus += 0.1
	if weapon_id == 118: bonus += 0.3 * (has_item(68) + has_item(69))
	if weapon_id == 395 and owned.has(118): bonus += 0.3
	return bonus


func crit_chance() -> float:
	return 0.15 if owned.has(150) else 0.0


func damage(weapon_id := 0) -> float:
	return base_damage(weapon_id) * maxf(0.1, 1.0 + damage_bonus(weapon_id))


func multishot() -> int:
	return 1 + has_item(245) + 2 * has_item(2) + 3 * has_item(153) + has_item(358)


func floor_upgrade_target() -> int:
	return UPGRADES_PER_FLOOR[stage - 1]


func xp_target() -> int:
	return LEVEL_XP[stage - 1][mini(floor_levels, floor_upgrade_target() - 1)]


func squads_per_wave() -> int:
	return 1 if level == 1 else stage + 1


func boss_slow_time() -> float:
	return 0.55 if stage == 3 else 0.35


func boss_burst_time() -> float:
	return 1.2 if stage == 3 else 0.6


func tick_boss_death(delta: float) -> void:
	var slow_time := boss_slow_time()
	var speed := 0.18 if stage == 3 else 0.2
	var slow_delta := minf(delta, maxf(slow_time - boss_death_time, 0.0)) * speed
	if slow_delta > 0.0:
		tick_effects(slow_delta)
		for shot in shots:
			if shot.hang <= 0.0:
				shot.pos += shot.vel * slow_delta
		if dash_left > 0.0:
			player += dash_vector * (80.0 / DASH_TIME) * minf(dash_left, slow_delta)
			dash_left = maxf(0.0, dash_left - slow_delta)
		elif moving:
			player += facing * move_speed() * slow_delta
	boss_death_time += delta
	if slow_delta > 0.0 and boss_death_time >= slow_time:
		shots.clear()
		effects.clear()
	if boss_death_time >= slow_time + boss_burst_time():
		dying_boss = null
		if stage == 3:
			phase = Phase.VICTORY
		else:
			phase = Phase.REWARD
			choices = Items.draw(owned, true, stage)
			play_sound(&"level", -8)


func step(delta: float, direction: Vector2) -> void:
	if phase == Phase.BOSS_DEATH:
		tick_boss_death(delta)
		return
	if phase != Phase.PLAY:
		return
	elapsed += delta
	immunity = maxf(0, immunity - delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	block_left = maxf(0, block_left - delta)
	trinity_left = maxf(0, trinity_left - delta)
	polaroid_cd = maxf(0, polaroid_cd - delta)
	shield_left = maxf(0, shield_left - delta)
	unicorn_cd = maxf(0, unicorn_cd - delta)
	unicorn_left = maxf(0, unicorn_left - delta)
	tammy_cd = maxf(0, tammy_cd - delta)
	if owned.has(716) and unicorn_cd <= 0.0:
		unicorn_cd = 12.0
		unicorn_left = 1.0
	if owned.has(717) and tammy_cd <= 0.0 and nearest(player) != null:
		tammy_cd = 6.0
		var volley := Attack.new()
		for index in 10:
			bullet(player, Vector2.from_angle(index * TAU / 10.0 + elapsed), damage(717) * 0.8, 717, false, volley)
	tick_effects(delta)
	moving = direction != Vector2.ZERO or dash_left > 0
	if dash_left > 0:
		var previous := player
		player += dash_vector * (80.0 / DASH_TIME) * minf(delta, dash_left)
		dash_left = maxf(0, dash_left - delta)
		effect(&"trail", previous, player, 0, 0.17)
	elif moving:
		facing = direction
		player += direction * move_speed() * delta
	tick_spawns(delta)
	begin_foe_queries()
	tick_weapons(delta)
	if phase == Phase.PLAY: tick_shots(delta)
	if phase == Phase.PLAY: tick_hazards(delta)
	if phase == Phase.PLAY: tick_foes(delta)
	if phase == Phase.PLAY: check_level()
	end_foe_queries()


func check_level() -> void:
	if phase == Phase.PLAY and elapsed >= next_level_pick and floor_levels < floor_upgrade_target() and xp >= xp_target() and boss == null:
		xp -= xp_target()
		phase = Phase.LEVEL
		choices = Items.draw(owned, false, stage)
		if choices.is_empty():
			complete_level()
			return
		play_sound(&"level", -9)


func displayed_choices() -> Array:
	return weapon_cooldowns.keys() if pending_weapon != -1 else choices


func choose(index: int) -> void:
	if phase not in [Phase.LEVEL, Phase.REWARD]: return
	var displayed := displayed_choices()
	if index < 0 or index >= displayed.size(): return
	if pending_weapon == -1:
		claim_card(displayed[index])
	else:
		replace_weapon(displayed[index])


func replace_weapon(old_id: int) -> void:
	var new_id := pending_weapon
	if not Items.WEAPONS.has(new_id) or owned.has(new_id) or not weapon_cooldowns.has(old_id): return
	# Keep the other slots and their exact remaining cooldowns.
	var slots := weapon_cooldowns.keys()
	slots[slots.find(old_id)] = new_id
	weapon_cooldowns.erase(old_id)
	owned.erase(old_id)
	diagonal_side.erase(old_id)
	gun_time.erase(old_id)
	gun_heading.erase(old_id)
	orbit_order.erase(old_id)
	if old_id == 114:
		thrust_directions = []
		effects = effects.filter(func(fx: Effect) -> bool: return fx.type != &"thrust")
	if old_id in [114, 118]: shard_volley_left = 0.0
	if old_id == 118: clear_burst()
	if old_id == 57: block_left = 0.0
	if old_id == 233: planet_radius = 40.0
	grant(new_id)
	var ordered := {}
	for id: int in slots: ordered[id] = weapon_cooldowns[id]
	weapon_cooldowns = ordered
	finish_pick()


func claim_card(id: int) -> void:
	if phase not in [Phase.LEVEL, Phase.REWARD] or not Items.CARDS.has(id) or owned.has(id): return
	if not can_grant(id):
		pending_weapon = id
		return
	grant(id)
	finish_pick()


func finish_pick() -> void:
	pending_weapon = -1
	if phase == Phase.REWARD:
		finish_floor()
	else:
		complete_level()


func complete_level() -> void:
	if phase == Phase.LEVEL:
		next_level_pick = elapsed + LEVEL_PICK_INTERVALS[stage - 1]
	choices.clear()
	level += 1
	floor_levels += 1
	hp = mini(max_hp, hp + LEVEL_HEAL)
	phase = Phase.PLAY
	if floor_levels == floor_upgrade_target():
		boss = make_boss()
		add_foe(boss)
		if stage == 3:
			boss_opening = true
			start_boss_windup(boss)
	else:
		check_level()


# Each floor gets its own boss archetype: a slammer, a summoner, and a laser warden.
func make_boss() -> Foe:
	var kinds := [42, 34, 50]
	var bodies := [48, 54, 45]
	var at := player + Vector2(240, -110)
	if stage == 2:
		at = player + Vector2(-240, -110)
	var foe := Foe.new(at, Kind.BOSS, [500, 1500, 3500][stage - 1], kinds[stage - 1], bodies[stage - 1])
	foe.boss_kind = stage
	foe.skill = 2.2
	foe.summon = 3.5
	foe.volley = 2.0
	foe.aim = foe.pos.direction_to(player)
	return foe


func boss_title() -> String:
	if boss == null:
		return ""
	return tr(["", "石喉兽", "噬群母", "守门者"][boss.boss_kind])


func dev_jump_to_boss(floor_number: int) -> void:
	dying_boss = null
	boss_death_time = 0.0
	pending_weapon = -1
	if phase == Phase.DEFEAT:
		hp = max_hp
	stage = clampi(floor_number, 1, 3)
	floor_levels = floor_upgrade_target()
	clear_foes()
	clear_attacks()
	boss = null
	boss_opening = false
	boss_windup = 0.0
	phase = Phase.PLAY
	boss = make_boss()
	add_foe(boss)
	if stage == 3:
		boss_opening = true
		start_boss_windup(boss)


func can_grant(id: int) -> bool:
	return Items.CARDS.has(id) and not owned.has(id) and (not Items.WEAPONS.has(id) or weapon_cooldowns.size() < Items.WEAPON_LIMIT)


func grant(id: int) -> void:
	if not can_grant(id): return
	if Items.WEAPONS.has(id):
		weapon_cooldowns[id] = weapon_interval(id) if weapon_is_charged(id) else 0.0
	owned[id] = true
	if id in [25, 121, 129, 101, 182, 12]:
		var increase := 66 if id == 129 else roundi(max_hp * 0.30)
		max_hp += increase
		hp += increase
	match id:
		73, 57, 207, 172, 233:
			orbit_order.append(id)
	rebuild_orbits()


func finish_floor() -> void:
	if phase != Phase.REWARD: return
	choices.clear()
	stage += 1
	xp = 0
	next_level_pick = elapsed + LEVEL_PICK_INTERVALS[stage - 1]
	floor_levels = 0
	spawn_count = 0
	spawn_left = 0.0
	boss_windup = 0.0
	clear_attacks()
	phase = Phase.PLAY


func clear_burst() -> void:
	burst_left = 0
	burst_timer = 0.0
	burst_directions.clear()
	burst_attack = null
	burst_power = 0.0


func clear_attacks() -> void:
	gun_time.clear()
	gun_heading.clear()
	thrust_directions = []
	clear_burst()
	shots.clear()
	hazards.clear()
	effects.clear()


func begin_foe_queries() -> void:
	if foes.size() < 16:
		end_foe_queries()
		return
	foe_index.clear()
	for foe in foes: foe_index.add(foe)
	indexing = true


func end_foe_queries() -> void:
	if not indexing: return
	indexing = false
	foe_index.clear()


func add_foe(foe: Foe) -> void:
	foes.append(foe)
	if indexing: foe_index.add(foe)


func remove_foe(foe: Foe) -> void:
	if indexing: foe_index.remove(foe)
	foes.erase(foe)


func clear_foes() -> void:
	foes.clear()
	foe_index.clear()


func has_foe(foe: Foe) -> bool:
	return foe_index.order.has(foe) if indexing else foes.has(foe)


func move_foe(foe: Foe, to: Vector2) -> void:
	if indexing: foe_index.move(foe, to)
	foe.pos = to


func nearby_foes(at: Vector2, reach: float) -> Array[Foe]:
	if not indexing: return foes.duplicate()
	var margin := Vector2.ONE * (reach + foe_index.max_body)
	return foe_index.query(at - margin, at + margin)


func nearest(at: Vector2, excluded: Array = [], pistol_range_only := false, on_screen := false) -> Foe:
	var best := INF
	var target: Foe
	var visible := view_rect()
	for foe in foes:
		if foe in excluded or (on_screen and not visible.has_point(foe.pos)): continue
		if pistol_range_only and player.distance_squared_to(foe.pos) > PISTOL_LOCK_RANGE * PISTOL_LOCK_RANGE: continue
		var dist := foe.pos.distance_squared_to(at)
		if dist < best:
			target = foe
			best = dist
	return target


func spawn_position(angle: float) -> Vector2:
	var dir := Vector2.from_angle(angle)
	var distance := minf(306.0 / maxf(absf(dir.x), 0.001), 164.0 / maxf(absf(dir.y), 0.001))
	return player + dir * distance


func tick_spawns(delta: float) -> void:
	if boss != null: return
	spawn_left -= delta
	if spawn_left > 0: return
	spawn_left = [4.7, 3.3, 2.6][stage - 1] / DENSITY
	var size := squads_per_wave()
	var angle := randf_range(0, TAU)
	for i in size:
		if foes.size() >= FOE_CAP: break
		var heading := angle + TAU * i / size
		var leader := variant_leader(make_leader(spawn_position(heading)))
		add_foe(leader)
		if level == 1: continue
		var escorts := 2 if level < 4 else ESCORT_ANGLES.size()
		var escort_count := mini(escorts, FOE_CAP - foes.size())
		# The inner pair shares the leader's XP. The outer pair adds XP to a cleared squad.
		leader.xp_reward -= mini(2, escort_count) * BASE_XP[Kind.MINION]
		for index in escort_count:
			var offset: float = ESCORT_ANGLES[index]
			var minion := Foe.new(spawn_position(heading + offset), Kind.MINION, MINION_HP[stage - 1], 49 + stage * 4, 5)
			add_foe(minion)


func make_leader(at: Vector2) -> Foe:
	spawn_count += 1
	if spawn_count % 9 == 0:
		return Foe.new(at, Kind.ELITE, ELITE_HP[stage - 1], 48 + stage * 4, 11)
	if spawn_count % (6 - stage) == 0:
		return Foe.new(at, Kind.ARCHER, LEADER_HP[stage - 1], 46 + stage * 3, 6)
	return Foe.new(at, Kind.MELEE, LEADER_HP[stage - 1], 48 + stage * 6, 6)


# Wave leaders occasionally roll one of the special monsters instead of a plain melee.
func variant_leader(foe: Foe) -> Foe:
	if not variants_enabled or foe.kind != Kind.MELEE:
		return foe
	var roll := randf()
	# Floor 1 only rolls slimes; imps join from floor 2, eyes from floor 3.
	var slime_chance := 0.20 if stage == 1 else 0.12
	var imp_chance := 0.20 if stage == 2 else 0.15
	if roll < slime_chance:
		return Foe.new(foe.pos, Kind.SLIME, LEADER_HP[stage - 1], 40.0 + stage * 4, 6)
	if stage >= 2 and roll < slime_chance + imp_chance:
		return Foe.new(foe.pos, Kind.IMP, LEADER_HP[stage - 1] * 0.8, 52.0 + stage * 6, 6)
	if stage >= 3 and roll < slime_chance + imp_chance + 0.15:
		return Foe.new(foe.pos, Kind.EYE, LEADER_HP[stage - 1] * 0.5, 44.0 + stage * 3, 6)
	return foe


func hurt(amount: int) -> void:
	if phase != Phase.PLAY or immunity > 0: return
	if shield_left > 0.0 or unicorn_left > 0.0:
		return
	immunity = 1.0
	var taken: int = ceili(amount * 0.5) if owned.has(108) else int(amount)
	if owned.has(704):
		taken = mini(taken, maxi(1, ceili(max_hp * 0.15)))
	hp = maxi(0, hp - taken)
	if owned.has(313) and polaroid_cd <= 0.0:
		shield_left = 2.0
		polaroid_cd = 8.0
		effect(&"shield", player, Vector2.ZERO, 25, 0.55)
	hit_count = 0
	if owned.has(157): rage = minf(6, rage + 0.5)
	effect(&"hurt", player, Vector2.ZERO, 25, 0.29)
	play_sound(&"hurt", -11)
	if hp == 0:
		if owned.has(11) and not revived:
			revived = true
			hp = 50
		else:
			phase = Phase.DEFEAT


func hit(foe: Foe, amount: float) -> void:
	if phase != Phase.PLAY or foe.hp <= 0 or not has_foe(foe): return
	foe.hp -= amount * (1.2 if foe.marked > 0 else 1.0)
	if amount >= 0.1: foe.flash = 0.12
	if foe.hp > 0: return
	remove_foe(foe)
	kills += 1
	if foe.kind == Kind.SLIME and foe.split_able and foe.frozen <= 0.0:
		split_slime(foe)
	if foe.kind == Kind.IMP:
		imp_burst(foe)
	if owned.has(4) and randf() < 0.25:
		hp = mini(max_hp, hp + 5)
	if foe == boss:
		boss = null
		boss_opening = false
		boss_windup = 0
		clear_foes()
		hazards.clear()
		choices.clear()
		dying_boss = foe
		boss_death_time = 0.0
		phase = Phase.BOSS_DEATH
		return
	effect(&"fall", foe.pos, Vector2.ZERO, foe.body + 8, 0.28)
	xp += foe.xp_reward
	if owned.has(596):
		for other in foes:
			if other.kind != Kind.BOSS and other.pos.distance_to(foe.pos) < 40: other.frozen = 2.0


func charge_time(weapon_id: int) -> float:
	var base := 0.75
	if weapon_id == 149: base = 1.5
	if weapon_id == 118: base = 1.0
	return base * clampf(2.73 / fire_rate(), 0.25, 3.0)


func weapon_is_charged(id: int) -> bool:
	return id in [69, 149, 395, 118]


func weapon_interval(id: int) -> float:
	if weapon_is_charged(id): return charge_time(id)
	if id in [68, 118]: return 0.2 * 2.73 / fire_rate()
	if id in [114, 579]: return 0.8 * 2.73 / fire_rate()
	if ORBIT_POWER.has(id): return 0.5
	return 1.0 / fire_rate()


func weapon_multiplier(id: int) -> float:
	var value := 1.0
	match id:
		68: value = 0.6
		69: value = 3.5
		114: value = 3.25
		579: value = 2.0
	if ORBIT_POWER.has(id): value = float(ORBIT_POWER[id]) / 3.5
	return value


# Atlas cell and muzzle distance from the grip, for the six ranged weapons.
const GUN_SPRITES := {0: Vector2i(0, 16), 68: Vector2i(1, 29), 69: Vector2i(2, 32),
	118: Vector2i(3, 26), 395: Vector2i(4, 25), 149: Vector2i(5, 31)}
const HANDS := [Vector2(-10, -7), Vector2(10, -3)]
var gun_time := {}
var gun_heading := {}


func gun_mount(id: int) -> int:
	if not GUN_SPRITES.has(id): return -1
	return weapon_cooldowns.keys().find(id)


func hand_offset(id: int) -> Vector2:
	return HANDS[weapon_cooldowns.keys().find(id)]



func gun_dir(id: int) -> Vector2:
	if id == 118 and not burst_directions.is_empty(): return burst_directions[0]
	if elapsed - float(gun_time.get(id, -10.0)) < 0.085: return gun_heading[id]
	return aim


func gun_recoil(id: int) -> float:
	return 2.5 * maxf(0, 1.0 - (elapsed - float(gun_time.get(id, -10.0))) / 0.065)


func muzzle_offset(id: int, dir: Vector2) -> Vector2:
	return hand_offset(id) + dir * (GUN_SPRITES[id].y - gun_recoil(id))


func gun_fired(id: int, dir: Vector2) -> void:
	if not GUN_SPRITES.has(id) or not weapon_cooldowns.has(id): return
	if gun_time.get(id, -1.0) == elapsed: return
	gun_time[id] = elapsed
	gun_heading[id] = dir


func tick_weapons(delta: float) -> void:
	# Advance every clock before attacks can remove another weapon's target.
	for id: int in weapon_cooldowns:
		if id == 118 and burst_left > 0:
			burst_timer = maxf(-delta, burst_timer - delta)
		else:
			weapon_cooldowns[id] = maxf(0.0, weapon_cooldowns[id] - delta)
	shard_volley_left = maxf(0.0, shard_volley_left - delta)
	extra_laser_left = maxf(0.0, extra_laser_left - delta)
	if owned.has(331):
		tick_cooker(delta)
		if phase != Phase.PLAY: return
	var was_bursting := burst_left > 0
	if was_bursting:
		tick_blood_burst()
		if phase != Phase.PLAY: return
	if not thrust_directions.is_empty():
		thrust_impact_left -= delta
		if thrust_impact_left <= 0.000001:
			hit_melee_volley(114, thrust_directions, thrust_power, Attack.new())
			thrust_directions = []
			if phase != Phase.PLAY: return
	var target := nearest(player, [], false, true)
	if owned.has(233):
		var limit := 240.0 if owned.has(221) else 200.0
		var radius := 80.0
		if target and player.distance_to(target.pos) <= limit + target.body + 7:
			radius = clampf(player.distance_to(target.pos), 8.0, limit)
		planet_radius = move_toward(planet_radius, radius, 240.0 * delta)
	if target == null: return
	aim = player.direction_to(target.pos)
	if weapon_cooldowns.size() == 1 and player.distance_to(target.pos) > PISTOL_LOCK_RANGE:
		aim = facing
	if aim == Vector2.ZERO: aim = facing
	if owned.has(244) and phase == Phase.PLAY:
		if extra_laser_left <= 0:
			extra_laser_left = 1
			var laser_aim := player.direction_to(target.pos)
			beam(player, laser_aim if laser_aim != Vector2.ZERO else facing, damage(244), 244)
	if phase == Phase.PLAY and not orbit_order.is_empty(): tick_orbits()
	for id: int in weapon_cooldowns:
		if phase != Phase.PLAY: return
		if ORBIT_POWER.has(id) or (id == 118 and was_bursting): continue
		if not has_foe(target):
			target = nearest(player, [], false, true)
			if target == null: return
			aim = player.direction_to(target.pos)
			if aim == Vector2.ZERO: aim = facing
		tick_weapon(id, target)


func tick_weapon(weapon_id: int, target: Foe) -> void:
	if weapon_id == 114 and owned.has(118) and shard_volley_left <= 0.0:
		shard_volley_left = weapon_interval(114)
		var volley := Attack.new()
		for angle: float in [-0.2, 0.0, 0.2]:
			bullet(player, aim.rotated(angle), damage(114) * 0.5, 114, true, volley)
	if weapon_id == 118 and burst_left > 0: return
	if weapon_cooldowns[weapon_id] > 0: return
	if weapon_id == 114:
		var best: Foe
		var best_distance := INF
		for foe in nearby_foes(player, THRUST_LENGTH + THRUST_HALF_WIDTH):
			var distance := player.distance_to(foe.pos)
			if distance <= THRUST_LENGTH + foe.body and distance < best_distance:
				best = foe
				best_distance = distance
		if best == null: return
		target = best
	if weapon_id == 0 and player.distance_to(target.pos) > PISTOL_LOCK_RANGE: return
	weapon_cooldowns[weapon_id] = weapon_interval(weapon_id)
	var power := damage(weapon_id)
	var attack := Attack.new()
	var targets := volley_targets(target, weapon_id)
	var directions := shot_directions(weapon_id, targets)
	fire_rear_shot(weapon_id, directions[0], power, attack)
	if weapon_id in [114, 579]:
		start_melee(weapon_id, targets, directions, power, attack)
		return
	if weapon_id == 118 and weapon_is_charged(weapon_id):
		burst_directions = directions
		burst_attack = attack
		burst_power = power * weapon_multiplier(118)
		burst_left = 9
		burst_timer = 0
		tick_blood_burst()
		return
	match weapon_id:
		68, 118, 395:
			if weapon_id == 395:
				for index in multishot():
					var dir := directions[index]
					gun_fired(395, dir)
					hazards.append({"kind":"ring", "visual_offset":muzzle_offset(395, dir), "pos":player, "dir":dir, "life":0.9, "hits":{}, "power":power, "returned":false, "bounced":false, "attack":attack})
			else:
				fire_beams(power * weapon_multiplier(weapon_id), weapon_id, directions, attack)
		_:
			for index in multishot():
				var shot := bullet(player, directions[index], power * weapon_multiplier(weapon_id), weapon_id, false, attack)
				shot.target = targets[index % targets.size()]
				shot.explosive = weapon_id == 149
			play_sound(&"slash", -25)


func fire_rear_shot(id: int, dir: Vector2, power: float, attack: Attack) -> void:
	if owned.has(703):
		bullet(player, -dir, power * 0.5, id, true, attack)


func start_melee(id: int, targets: Array[Foe], directions: Array[Vector2], power: float, attack: Attack) -> void:
	if id == 114:
		thrust_directions = directions
		thrust_power = power
		thrust_impact_left = THRUST_PEAK
		play_sound(&"thrust", -15)
		effect(&"thrust", player, directions[0], THRUST_LENGTH, 0.20)
		effects.back().directions = directions
		return
	for i in directions.size():
		effect(&"sword_arc", player, directions[i], SWORD_REACH, 0.23)
		var wave := bullet(player, directions[i], power, id, false, attack)
		wave.target = targets[i % targets.size()]
	hit_melee_volley(id, directions, power, attack)


func hit_melee_volley(id: int, directions: Array[Vector2], power: float, attack: Attack) -> void:
	var thrust := id == 114
	var reach := THRUST_LENGTH + THRUST_HALF_WIDTH if thrust else SWORD_REACH + 1
	for foe in nearby_foes(player, reach):
		var offset := foe.pos - player
		var hits := 0
		var push := Vector2.ZERO
		for dir in directions:
			if thrust:
				var local := Vector2(offset.dot(dir), dir.cross(offset))
				var closest := local.clamp(Vector2(0, -THRUST_HALF_WIDTH), Vector2(THRUST_LENGTH, THRUST_HALF_WIDTH))
				if local.distance_squared_to(closest) > foe.body * foe.body: continue
				effect(&"thrust_hit", player + closest.rotated(dir.angle()), dir, 6, 0.065)
			elif not sword_reaches(foe, dir.angle()):
				continue
			if hits == 0: push = dir if thrust else offset.normalized()
			hits += 1
		if hits == 0: continue
		for i in hits:
			strike(foe, power * weapon_multiplier(id), id, null, attack)
			if phase != Phase.PLAY: return
		if foe.hp > 0:
			move_foe(foe, foe.pos + push * (12 if owned.has(221) else 8))


func sword_reaches(foe: Foe, angle: float) -> bool:
	var point := (foe.pos - player).rotated(-angle) / SWORD_SCALE + SWORD_PIVOT
	if Geometry2D.is_point_in_polygon(point, sword_outline): return true
	var radius_squared := pow(foe.body / SWORD_SCALE, 2)
	var previous := sword_outline[-1]
	for vertex in sword_outline:
		var closest := Geometry2D.get_closest_point_to_segment(point, previous, vertex)
		if point.distance_squared_to(closest) <= radius_squared + 0.0001: return true
		previous = vertex
	return false


func volley_targets(primary: Foe, weapon_id: int) -> Array[Foe]:
	var targets: Array[Foe] = [primary]
	var count := multishot()
	if count == 1: return targets
	var others: Array[Foe] = []
	var rect := view_rect()
	for foe in foes:
		if foe == primary or not rect.has_point(foe.pos): continue
		if weapon_id == 0 and player.distance_squared_to(foe.pos) > PISTOL_LOCK_RANGE * PISTOL_LOCK_RANGE: continue
		if weapon_id == 114 and player.distance_squared_to(foe.pos) > (THRUST_LENGTH + foe.body) ** 2: continue
		others.append(foe)
	others.sort_custom(func(a: Foe, b: Foe): return player.distance_squared_to(a.pos) < player.distance_squared_to(b.pos))
	if owned.has(358) and count == 2:
		var side: int = -diagonal_side.get(weapon_id, 1)
		diagonal_side[weapon_id] = side
		for foe in others:
			if signf(aim.cross(foe.pos - player)) == side:
				targets.append(foe)
				return targets
	targets.append_array(others.slice(0, count - 1))
	return targets


func shot_direction(index: int, weapon_id: int, targets: Array[Foe]) -> Vector2:
	var foe := targets[index % targets.size()]
	var offset := foe.pos - player
	var distance := offset.length()
	if weapon_id in [0, 69, 149, 579]:
		offset += foe.velocity * (distance / SHOT_SPEED)
	var direction := offset.normalized() if not offset.is_zero_approx() else facing
	# Spare projectiles keep their spread regardless of the target's body size.
	if targets.size() == 1 and multishot() == 2 and owned.has(358) and index == 1:
		return direction.rotated(diagonal_side[weapon_id] * PI / 4)
	if index < targets.size(): return direction
	var repeat_index := floori(float(index) / targets.size())
	var side := -1 if repeat_index % 2 == 1 else 1
	return direction.rotated(side * deg_to_rad(12) * ceilf(repeat_index / 2.0))


func shot_directions(weapon_id: int, targets: Array[Foe]) -> Array[Vector2]:
	var directions: Array[Vector2] = []
	for index in multishot():
		var dir := shot_direction(index, weapon_id, targets)
		if weapon_id in [114, 579]:
			# Collinear enemies already share a lane. Fan spare edges beside it.
			var base := dir
			var spread := 0
			while directions.any(func(used: Vector2) -> bool: return used.dot(dir) > 0.999):
				spread += 1
				dir = base.rotated(deg_to_rad(12) * ceilf(spread / 2.0) * (-1 if spread % 2 else 1))
		directions.append(dir)
	return directions


func tick_blood_burst() -> void:
	if burst_timer > 0: return
	# Finish the locked volley even if its targets die or the arena is empty.
	fire_beams(burst_power, 118, burst_directions, burst_attack)
	burst_left -= 1
	burst_timer += 0.6 / 9
	if burst_left == 0:
		burst_directions.clear()
		burst_attack = null


func fire_beams(amount: float, weapon_id: int, directions: Array[Vector2], attack: Attack = null) -> void:
	if attack == null: attack = Attack.new()
	if not directions.is_empty(): gun_fired(weapon_id, directions[0])
	for direction in directions:
		if phase != Phase.PLAY: return
		beam(player, direction, amount, weapon_id, attack)


func view_rect() -> Rect2:
	return Rect2(player - HERO_SCREEN, SCREEN)


func beam_edge(at: Vector2, dir: Vector2) -> Vector2:
	var rect := view_rect()
	var reach := INF
	if absf(dir.x) > 0.0001:
		reach = ((rect.end.x if dir.x > 0 else rect.position.x) - at.x) / dir.x
	if absf(dir.y) > 0.0001:
		reach = minf(reach, ((rect.end.y if dir.y > 0 else rect.position.y) - at.y) / dir.y)
	return at + dir * maxf(0.0, reach)


func refract_target(at: Vector2, excluded: Array) -> Foe:
	var next: Foe
	var best := REFRACT_RANGE * REFRACT_RANGE
	var rect := view_rect()
	for foe in foes:
		if foe in excluded or not rect.has_point(foe.pos): continue
		var distance := at.distance_squared_to(foe.pos)
		if distance > 0.0001 and distance <= best:
			next = foe
			best = distance
	return next


func beam(at: Vector2, dir: Vector2, amount: float, weapon_id: int, attack: Attack = null) -> void:
	if attack == null: attack = Attack.new()
	var blood := weapon_id == 118
	# Keep piercing-laser flashes shorter than the next volley, even at maximum attack speed.
	var flash_time := minf(0.065, weapon_interval(68) * 0.8) if weapon_id == 68 else 0.17
	var width := 5.0 if blood else 2.0
	if blood and owned.has(69): width *= 1.5
	var hit_order: Array[Foe] = []
	var last_contact := at
	var rect := view_rect()
	for leg in 2:
		var end := beam_edge(at, dir)
		if at.is_equal_approx(end): break
		var contacts: Array[Foe] = []
		for foe in foes:
			if foe in hit_order or not rect.has_point(foe.pos): continue
			var point := Geometry2D.get_closest_point_to_segment(foe.pos, at, end)
			if point.distance_to(foe.pos) <= foe.body + width: contacts.append(foe)
		contacts.sort_custom(func(a: Foe, b: Foe): return dir.dot(a.pos) < dir.dot(b.pos))
		var next: Foe
		for foe in contacts:
			if not has_foe(foe): continue
			last_contact = Geometry2D.get_closest_point_to_segment(foe.pos, at, end)
			hit_order.append(foe)
			laser_impact(last_contact, dir, blood)
			strike(foe, amount, weapon_id, null, attack)
			if phase == Phase.BOSS_DEATH:
				end = last_contact
				break
			if phase != Phase.PLAY: return
			if leg == 0 and owned.has(221):
				next = refract_target(last_contact, hit_order)
				if next:
					end = last_contact
					break
		if next == null and owned.has(5) and not contacts.is_empty(): end = last_contact
		effect(&"blood" if blood else &"laser", at, end, width, flash_time)
		if leg == 0 and gun_mount(weapon_id) >= 0:
			var fx := effects.back() as Effect
			fx.gun = weapon_id
			fx.emitted = elapsed
			fx.muzzle = at + muzzle_offset(weapon_id, dir)
		if owned.has(5) and not hit_order.is_empty(): effect(&"laser_return", end, at, width, 0.17)
		if next == null: break
		at = end
		dir = at.direction_to(next.pos)
	# All beams and pulses in a release share one half-damage return per target.
	if owned.has(5):
		hit_order.reverse()
		for foe in hit_order:
			if phase != Phase.PLAY: return
			if has_foe(foe) and attack.claim(5, foe): hit(foe, amount * 0.5)


func laser_impact(at: Vector2, dir: Vector2, blood: bool) -> void:
	effect(&"blood_hit" if blood else &"laser_hit", at, dir, 4.0 if blood else 2.5, 0.16)


func bullet(at: Vector2, dir: Vector2, amount: float, weapon_id: int, shard := false, attack: Attack = null) -> Shot:
	var shot := Shot.new(at, dir * SHOT_SPEED, amount)
	if not shard and gun_mount(weapon_id) >= 0:
		gun_fired(weapon_id, dir)
		shot.visual_offset = muzzle_offset(weapon_id, dir)
	shot.weapon_id = weapon_id
	shot.shard = shard
	shot.attack = attack if attack != null else Attack.new()
	if owned.has(714): shot.hang = 0.35
	shots.append(shot)
	return shot


func rebuild_orbits() -> void:
	orbit_layout.clear()
	orbit_positions.clear()
	for id: int in orbit_order:
		var count := 2 if id == 233 else 1
		for index in count:
			orbit_layout.append(id)


func orbit_plan() -> Array[int]:
	return orbit_layout


func orbit_count() -> int:
	return orbit_layout.size()


func orbit_position(index: int) -> Vector2:
	if orbit_layout.is_empty(): return player
	var stamp := Vector4(elapsed, player.x, player.y, planet_radius)
	var rate := fire_rate()
	if orbit_positions.is_empty() or stamp != orbit_position_stamp or rate != orbit_position_rate:
		orbit_position_stamp = stamp
		orbit_position_rate = rate
		orbit_positions.clear()
		var speed := clampf(rate / 2.73, 0.5, 3.0)
		for slot in orbit_layout.size():
			var id := orbit_layout[slot]
			var radius := 48.0 if id == 73 else 80.0
			if owned.has(221): radius *= 1.2
			var spin := (4.2 if id == 172 else 2.8) * speed
			if id == 233:
				radius = planet_radius
				spin = TAU * speed
			orbit_positions.append(player + Vector2.from_angle(elapsed * spin + slot * TAU / orbit_layout.size()) * radius)
	return orbit_positions[mini(index, orbit_positions.size() - 1)]


func tick_orbits() -> void:
	var plan := orbit_plan()
	var first := 0
	for index in plan.size():
		var id: int = plan[index]
		if plan[first] != id: first = index
		# Contact cooldown follows each orbital when a weapon changes slots.
		var contact := Vector2i(id, index - first)
		var at := orbit_position(index)
		var primary := orbit_contacts(at, contact)
		if primary.is_empty(): continue
		var attack := Attack.new()
		var count := multishot()
		var power := damage(id) * weapon_multiplier(id)
		fire_rear_shot(id, player.direction_to(at), power, attack)
		for lane in count:
			var offset := (at - player).rotated(TAU * lane / count)
			var point := player + offset
			var targets := primary if lane == 0 else orbit_contacts(point, contact)
			effect(&"orbit_hit", point, offset.normalized(), 7, 0.14)
			for foe in targets:
				foe.orbit_hits[contact] = elapsed + 0.5
				strike(foe, power, id, null, attack)
				if phase != Phase.PLAY: return
				if id == 207 and foe.hp > 0 and foe.kind != Kind.BOSS:
					foe.slow = maxf(foe.slow, 0.8)


func orbit_contacts(point: Vector2, contact: Vector2i) -> Array[Foe]:
	var targets: Array[Foe] = []
	for foe in nearby_foes(point, 7):
		if foe.pos.distance_squared_to(point) <= (foe.body + 7) ** 2 and foe.orbit_hits.get(contact, 0.0) <= elapsed:
			targets.append(foe)
	return targets


func tick_cooker(delta: float) -> void:
	# Track entry separately from the burn so stepping back inside never grants a free stack.
	const EPS := 0.000001
	var occupied := false
	for foe: Foe in foes.duplicate():
		if player.distance_squared_to(foe.pos) <= (COOKER_RADIUS + foe.body) ** 2:
			occupied = true
			if foe.cooker_gain_at == INF: foe.cooker_gain_at = elapsed - delta + 1.0
		else:
			foe.cooker_gain_at = INF
		var due := minf(foe.cooker_gain_at, foe.cooker_burn_at)
		while due <= elapsed + EPS:
			if foe.cooker_gain_at <= due + EPS:
				foe.cooker_stacks += 1
				foe.cooker_gain_at = due + 1.0
				foe.cooker_ticks_left = 2
			else:
				foe.cooker_ticks_left -= 1
			foe.cooker_flash_until = due + 0.16
			hit(foe, max_hp * 0.02 * foe.cooker_stacks)
			if phase != Phase.PLAY: return
			if foe.hp <= 0: break
			if foe.cooker_ticks_left == 0:
				foe.cooker_stacks = 0
				foe.cooker_burn_at = INF
			else:
				foe.cooker_burn_at = due + 1.0
			due = minf(foe.cooker_gain_at, foe.cooker_burn_at)
	cooker_glow = move_toward(cooker_glow, 1.0 if occupied else 0.0, delta * 3.0)


# Additional damage never re-enters strike; kills still resolve through hit once.
func additional_hit(foe: Foe, power: float, attack: Attack, effect_id: int) -> void:
	if attack.claim(effect_id, foe): hit(foe, power)


func additional_area(at: Vector2, radius: float, power: float, attack: Attack, effect_id: int, excluded: Foe = null) -> void:
	for foe: Foe in nearby_foes(at, radius):
		if foe != excluded and at.distance_to(foe.pos) <= radius + foe.body:
			additional_hit(foe, power, attack, effect_id)


func strike(foe: Foe, power: float, weapon_id: int, shot: Shot = null, attack: Attack = null) -> void:
	if phase != Phase.PLAY or not has_foe(foe): return
	if shot != null:
		attack = shot.attack
		if shot.shard or shot.returned:
			if not shot.returned or attack.claim(5, foe): hit(foe, power)
			return
	if attack == null: attack = Attack.new()
	if not attack.criticals.has(foe):
		var chance := crit_chance()
		attack.criticals[foe] = chance > 0 and randf() < chance
	var first := not attack.procs.has(foe)
	attack.procs[foe] = true
	var direct := power * (CRIT_MULTIPLIER if attack.criticals[foe] else 1.0)
	if owned.has(702):
		var reach := player.distance_to(foe.pos)
		var scale := 0.5
		if reach <= 60.0:
			scale = 2.0
		elif reach < 200.0:
			scale = lerpf(2.0, 0.6, (reach - 60.0) / 140.0)
		direct *= scale
	if first and owned.has(496) and foe != boss and randf() < 0.15: direct = maxf(direct, foe.hp)
	var at := foe.pos
	hit(foe, direct)
	if phase != Phase.PLAY: return
	if first and owned.has(701) and randf() < 0.25:
		for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			bullet(player, direction, direct * 0.5, weapon_id, true, attack)
	if owned.has(169) and foe.hp < 0:
		var next := nearest(at)
		if next: additional_hit(next, -foe.hp, attack, 169)
	if not first: return
	hit_count += 1
	if foe.hp > 0:
		if owned.has(103) and randf() < 0.35: foe.poison = 2.0
		if foe.kind != Kind.BOSS:
			if owned.has(712) and randf() < 0.1: foe.frozen = 1.5
			if owned.has(231) and randf() < 0.35: foe.slow = 3.0
			if owned.has(201) and randf() < 0.25: foe.confusion = 2.0
			if owned.has(228) and randf() < 0.2: foe.fear = 2.0
			if owned.has(200) and randf() < 0.2: foe.charm = 2.0
		if owned.has(618): foe.marked = 3.0
		if owned.has(309): move_foe(foe, foe.pos + player.direction_to(at) * 4)
	if owned.has(374) and randf() < 0.1:
		effect(&"beam", at - Vector2(0, 45), at, 3, 0.18)
		additional_hit(foe, 3.5, attack, 374)
		if phase != Phase.PLAY: return
	if owned.has(257) and randf() < 0.2:
		effect(&"explode", at, Vector2.ZERO, 28, 0.22)
		additional_area(at, 28, power * 1.5, attack, 257)
		if phase != Phase.PLAY: return
	if owned.has(401) and randf() < 0.2:
		hazards.append({"kind":"bomb", "pos":at, "target":foe, "life":0.55, "power":power * 1.5, "attack":attack})
	if owned.has(616) and randf() < 0.15:
		hazards.append({"kind":"fire", "pos":at, "life":2.0, "power":power * 0.4})
	if owned.has(494):
		var excluded := [foe]
		var from := at
		for hop in 2:
			var next := nearest(from, excluded)
			if next == null or next.pos.distance_to(from) > 85: break
			effect(&"beam", from, next.pos, 1, 0.16)
			additional_hit(next, power, attack, 494)
			if phase != Phase.PLAY: return
			excluded.append(next)
			from = next.pos
	if owned.has(149) and weapon_id in [68, 114]:
		effect(&"explode", at, Vector2.ZERO, 28, 0.22)
		additional_area(at, 28, 1.5, attack, 149)
		if phase != Phase.PLAY: return
	if not owned.has(104) and not owned.has(224): return
	if weapon_id in [68, 118, 395, 244, 114, 579]:
		effect(&"explode", at, Vector2.ZERO, 24, 0.16)
		additional_area(at, 24, power * (0.5 * has_item(104) + has_item(224)), attack, 104, foe)
		return
	if shot != null:
		if shot.has_split: return
		shot.has_split = true
	var fragments := mini(4, 2 * has_item(104) + 3 * has_item(224))
	for index in fragments:
		var dir := aim.rotated((index + 0.5) * TAU / fragments)
		var fragment := bullet(at + dir * 4, dir, power * 0.5, weapon_id, true, attack)
		fragment.excluded = foe


func shot_contacts(shot: Shot, start: Vector2) -> Array[Foe]:
	var contacts: Array[Foe] = []
	var entry := {}
	var low := start.min(shot.pos)
	var high := start.max(shot.pos)
	var shot_radius := WAVE_RADIUS if shot.weapon_id == 579 and not shot.shard else 3.0
	var candidates := foes
	if indexing:
		var margin := Vector2.ONE * (foe_index.max_body + shot_radius)
		candidates = foe_index.query(low - margin, high + margin)
	for foe in candidates:
		var radius := foe.body + shot_radius
		if foe.pos.x < low.x - radius or foe.pos.x > high.x + radius or foe.pos.y < low.y - radius or foe.pos.y > high.y + radius: continue
		if foe == shot.excluded or foe in shot.hits: continue
		var t := 0.0
		if start.distance_squared_to(foe.pos) > radius * radius:
			if start == shot.pos: continue
			t = Geometry2D.segment_intersects_circle(start, shot.pos, foe.pos, radius)
			if t < 0.0: continue
		entry[foe] = t
		contacts.append(foe)
	if contacts.size() > 1:
		contacts.sort_custom(func(a: Foe, b: Foe): return entry[a] < entry[b])
	return contacts


func tick_shots(delta: float) -> void:
	for shot_index in shots.size():
		var shot := shots[shot_index]
		if phase != Phase.PLAY:
			compact_shots()
			return
		var previous := shot.pos
		if shot.hang > 0.0:
			shot.hang = maxf(0.0, shot.hang - delta)
			shot.life -= delta
			if shot.hang == 0.0:
				var retarget := nearest(shot.pos)
				if retarget: shot.vel = shot.pos.direction_to(retarget.pos) * SHOT_SPEED
			continue
		shot.pos += shot.vel * delta
		shot.life -= delta
		if shot.hostile:
			var path := Geometry2D.get_closest_point_to_segment(player, previous, shot.pos)
			if owned.has(713) and trinity_left <= 0.0 and shot.life > 0.0 and not aim.is_zero_approx():
				var incoming := player.direction_to(shot.pos)
				if incoming != Vector2.ZERO and absf(incoming.angle_to(aim)) < PI / 4.0:
					trinity_left = 0.5
					shot.life = 0.0
					effect(&"shield", player, aim, 18, 0.22)
			if owned.has(57) and block_left <= 0:
				for index in orbit_count():
					if orbit_position(index).distance_to(shot.pos) < GUARD_BLOCK_RADIUS:
						block_left = 1.0
						shot.life = 0
						break
			if shot.life > 0 and path.distance_to(player) < 9:
				hurt(int(shot.power))
				shot.life = 0
		else:
			for foe in shot_contacts(shot, previous):
				if not has_foe(foe): continue
				var impact := foe.pos
				shot.hits.append(foe)
				strike(foe, shot.power, shot.weapon_id, shot)
				if phase != Phase.PLAY:
					compact_shots()
					return
				if shot.explosive:
					# The direct target already took the impact.
					for nearby: Foe in nearby_foes(impact, 28):
						if nearby != foe and nearby.pos.distance_to(impact) <= 28 + nearby.body:
							additional_hit(nearby, shot.power, shot.attack, 149)
							if phase != Phase.PLAY:
								compact_shots()
								return
					effect(&"explode", impact, Vector2.ZERO, 28, 0.22)
				if not owned.has(48) or shot.explosive:
					shot.life = 0
					break
				shot.power *= 0.85
			var rect := view_rect()
			if not rect.has_point(shot.pos):
				if owned.has(221) and not shot.bounced:
					shot.bounced = true
					if shot.pos.x < rect.position.x or shot.pos.x >= rect.end.x: shot.vel.x *= -1
					if shot.pos.y < rect.position.y or shot.pos.y >= rect.end.y: shot.vel.y *= -1
					shot.pos = shot.pos.clamp(rect.position, rect.end - Vector2.ONE)
				elif owned.has(5) and not shot.returned:
					shot.returned = true
					shot.power *= 0.5
					shot.vel = shot.pos.direction_to(player) * 285
					shot.pos = shot.pos.clamp(rect.position, rect.end - Vector2.ONE)
					shot.hits.clear()
				elif owned.has(715) and shot.wraps < 2:
					shot.wraps += 1
					if shot.pos.x < rect.position.x: shot.pos.x = rect.end.x - 1.0
					elif shot.pos.x >= rect.end.x: shot.pos.x = rect.position.x
					if shot.pos.y < rect.position.y: shot.pos.y = rect.end.y - 1.0
					elif shot.pos.y >= rect.end.y: shot.pos.y = rect.position.y
				else: shot.life = 0
	compact_shots()


func compact_shots() -> void:
	var kept := 0
	for shot in shots:
		if shot.life > 0.0:
			shots[kept] = shot
			kept += 1
	shots.resize(kept)


func tick_hazards(delta: float) -> void:
	var burning := {}
	for zone: Dictionary in hazards.duplicate():
		if phase != Phase.PLAY: return
		zone.life -= delta
		match zone.kind:
			"bomb":
				if zone.target.hp > 0: zone.pos = zone.target.pos
				if zone.life <= 0:
					effect(&"explode", zone.pos, Vector2.ZERO, 28, 0.22)
					additional_area(zone.pos, 28, zone.power, zone.attack, 401)
			"fire":
				for foe in nearby_foes(zone.pos, 20):
					if foe.pos.distance_to(zone.pos) <= 20 + foe.body:
						burning[foe] = maxf(burning.get(foe, 0.0), zone.power)
			"ring":
				zone.pos += zone.dir * 180 * delta
				if owned.has(5) and not zone.returned and zone.life <= 0.45:
					zone.dir = zone.pos.direction_to(player)
					zone.returned = true
				var radius := 10 + (0.9 - float(zone.life)) * 38
				for foe: Foe in nearby_foes(zone.pos, radius + 5):
					if absf(foe.pos.distance_to(zone.pos) - radius) >= foe.body + 5: continue
					if zone.hits.get(foe, 0.0) > elapsed: continue
					zone.hits[foe] = elapsed + 0.2
					var contact := foe.pos
					laser_impact(contact, zone.pos.direction_to(contact), owned.has(118))
					var power := float(zone.power) * lerpf(0.75, 1.5, 1 - float(zone.life) / 0.9)
					power *= weapon_multiplier(395)
					if zone.returned:
						if zone.attack.claim(5, foe): hit(foe, power * 0.5)
					else:
						strike(foe, power, 395, null, zone.attack)
					if phase != Phase.PLAY: return
					if owned.has(221) and not zone.bounced:
						var next := refract_target(contact, zone.hits.keys())
						if next:
							zone.bounced = true
							var heading: Vector2 = zone.pos.direction_to(next.pos)
							if not heading.is_zero_approx(): zone.dir = heading
			"dash", "eyebeam":
				pass
			"aim":
				# 守门者's telegraph: once it expires the beam starts sweeping.
				if zone.life <= 0.0:
					hazards.append({"kind": "sweep", "pos": zone.pos, "angle": zone.angle, "spin": 2.15, "life": 0.55, "duration": 0.55})
			"sweep":
				zone.angle = float(zone.angle) + float(zone.spin) * delta
				var heading := Vector2.from_angle(float(zone.angle))
				var offset: Vector2 = player - zone.pos
				var along := offset.dot(heading)
				if along >= 0.0 and along <= SWEEP_LENGTH and absf(offset.cross(heading)) < SWEEP_WIDTH * 0.5:
					hurt(CONTACT_DAMAGE[Kind.BOSS][stage - 1])
					if phase != Phase.PLAY: return
		if zone.life <= 0: hazards.erase(zone)

	for foe: Foe in burning:
		if foe.fire_next <= elapsed:
			foe.fire_next = elapsed + 0.4
			hit(foe, burning[foe])


func tick_foes(delta: float) -> void:
	for foe: Foe in foes.duplicate():
		foe.velocity = ((foe.pos - foe.previous_pos) / maxf(delta, 0.0001)).limit_length(foe.speed)
		foe.previous_pos = foe.pos
		foe.flash = maxf(0.0, foe.flash - delta)
		if phase != Phase.PLAY: return
		if foe.hp <= 0: continue
		if foe.poison > 0:
			hit(foe, 1.5 * minf(delta, foe.poison))
			foe.poison = maxf(0, foe.poison - delta)
			if foe.hp <= 0: continue
		foe.frozen = maxf(0, foe.frozen - delta)
		foe.marked = maxf(0, foe.marked - delta)
		foe.slow = maxf(0, foe.slow - delta)
		foe.charm = maxf(0, foe.charm - delta)
		foe.fear = maxf(0, foe.fear - delta)
		foe.confusion = maxf(0, foe.confusion - delta)
		var offset := player - foe.pos
		if foe != boss and offset.length_squared() > 980.0 * 980.0:
			remove_foe(foe)
			continue
		if boss_opening and foe == boss:
			# The entrance marker is already on the ground; control cannot pause its fuse.
			var direction := foe.pos.direction_to(player)
			if direction != Vector2.ZERO: foe.aim = direction
			tick_boss(foe, delta)
			continue
		if foe.frozen > 0.0:
			continue
		var distance := offset.length()
		var direction := offset.normalized()
		if foe.kind == Kind.EYE and (foe.warn > 0.0 or foe.charge > 0.0):
			pass  # The beam angle is locked when the telegraph starts; do not track.
		elif foe.kind == Kind.BOSS and foe.charge > 0.0:
			foe.aim = foe.dash_dir
		elif direction != Vector2.ZERO and foe.bow_draw_left <= 0.0:
			foe.aim = direction
		if foe.charm > 0 or foe.fear > 0 or foe.confusion > 0:
			foe.bow_draw_left = 0
			if foe.charm > 0:
				var other := nearest(foe.pos, [foe])
				foe.bite -= delta
				if other == null: continue
				direction = foe.pos.direction_to(other.pos)
				if foe.pos.distance_to(other.pos) < foe.body + other.body + 3 and foe.bite <= 0:
					hit(other, 3.5)
					foe.bite = 0.5
			elif foe.fear > 0: direction = -direction
			else: direction = Vector2.from_angle(floorf((elapsed + foe.speed) * 2.0) * 2.4)
			move_foe(foe, foe.pos + direction * delta * foe.speed * (0.5 if foe.slow > 0 else 1.0))
			continue
		var skip_move := false
		match foe.kind:
			Kind.IMP:
				if foe.charge > 0.0:
					var dash_start := foe.pos
					move_foe(foe, foe.pos + foe.dash_dir * 400.0 * minf(delta, foe.charge))
					foe.charge -= delta
					if Geometry2D.get_closest_point_to_segment(player, dash_start, foe.pos).distance_to(player) < foe.body + 7.0:
						hurt(CONTACT_DAMAGE[Kind.IMP][stage - 1])
						if phase == Phase.DEFEAT: return
					if foe.charge <= 0.0:
						foe.rest = 0.8
					skip_move = true
				elif foe.warn > 0.0:
					foe.warn = maxf(0.0, foe.warn - delta)
					foe.flash = 0.12
					if foe.warn == 0.0:
						foe.charge = 0.4
					skip_move = true
				elif foe.rest > 0.0:
					foe.rest = maxf(0.0, foe.rest - delta)
					skip_move = true
				else:
					foe.skill -= delta
					if foe.skill <= 0.0 and distance < 320.0:
						foe.skill = 3.5
						foe.warn = 0.45
						foe.dash_dir = foe.pos.direction_to(player)
			Kind.EYE:
				foe.skill -= delta
				if foe.warn > 0.0:
					# Telegraph first: the aim line locks onto the player.
					foe.warn = maxf(0.0, foe.warn - delta)
					direction = Vector2.ZERO
					if foe.warn == 0.0:
						foe.charge = 0.2
				elif foe.charge > 0.0:
					# 0.2s wind-up right before the beam actually fires.
					foe.charge = maxf(0.0, foe.charge - delta)
					foe.flash = 0.08
					direction = Vector2.ZERO
					if foe.charge == 0.0:
						eye_beam(foe)
				elif foe.skill <= 0.0 and distance < 520.0:
					foe.skill = 2.5
					foe.warn = 0.6
					foe.aim = foe.pos.direction_to(player)
					if foe.aim.is_zero_approx(): foe.aim = Vector2.RIGHT
					direction = Vector2.ZERO
				if distance < 200.0:
					direction = -direction if distance > 0.0 else -foe.aim
				elif distance < 280.0:
					direction = Vector2.ZERO
			Kind.ARCHER:
				if foe.bow_draw_left > 0.0:
					foe.bow_draw_left = maxf(0.0, foe.bow_draw_left - delta)
					if foe.bow_draw_left == 0.0:
						enemy_arrow(foe.pos + foe.aim * 9.0, foe.aim)
						foe.skill = 2.1
				else:
					foe.skill -= delta
					if distance < 260.0 and foe.skill <= BOW_DRAW_TIME:
						foe.bow_draw_left = BOW_DRAW_TIME
				if distance < 102.0:
					direction *= -0.82
				elif distance < 151.0:
					direction = Vector2.ZERO
			Kind.BOSS:
				if tick_boss(foe, delta):
					continue
				if foe.boss_kind == 3:
					# A blink can change the distance during tick_boss.
					distance = foe.pos.distance_to(player)
					direction = foe.pos.direction_to(player)
					if distance < 130.0:
						direction = -direction if distance > 0.0 else -foe.aim
					elif distance <= 210.0:
						direction = Vector2.ZERO
		var separation := Vector2.ZERO
		for other in nearby_foes(foe.pos, foe.body + 4):
			if other == foe:
				continue
			var apart := foe.pos - other.pos
			var spacing := foe.body + other.body + 4.0
			var squared := apart.length_squared()
			if squared < spacing * spacing and squared > 0.001:
				separation += apart.normalized() * (1.0 - sqrt(squared) / spacing)
		if not skip_move and foe.bow_draw_left <= 0.0:
			move_foe(foe, foe.pos + (direction + separation * 1.35).limit_length(1.0) * foe.speed * delta * (0.5 if foe.slow > 0 else 1.0))
		if foe.pos.distance_to(player) < foe.body + 7.0:
			if unicorn_left > 0.0:
				hit(foe, damage() * 1.5)
				if phase != Phase.PLAY: return
				if has_foe(foe) and foe.kind != Kind.BOSS:
					move_foe(foe, foe.pos + player.direction_to(foe.pos) * 14.0)
			else:
				var touch: int = BOSS_CONTACT[stage - 1] if foe.kind == Kind.BOSS else CONTACT_DAMAGE[foe.kind][stage - 1]
				if touch > 0:
					hurt(touch)
				if phase == Phase.DEFEAT:
					return


func start_boss_windup(foe: Foe, seconds := BOSS_WINDUP_TIME) -> void:
	boss_mark = player
	boss_jump_from = foe.pos
	boss_windup = seconds
	boss_windup_total = seconds
	foe.skill = 2.55


func tick_boss(foe: Foe, delta: float) -> bool:
	if boss_windup > 0.0:
		boss_windup = maxf(0.0, boss_windup - delta)
		if boss_windup == 0.0:
			boss_opening = false
			if foe.boss_kind == 1:
				# 石喉兽 leaps onto the marked spot before slamming.
				move_foe(foe, boss_mark)
				foe.previous_pos = boss_mark
			var slam := foe.body + 30.0
			effect(&"blast", boss_mark, Vector2.ZERO, slam, 0.35)
			if player.distance_to(boss_mark) < slam:
				hurt(CONTACT_DAMAGE[Kind.BOSS][stage - 1])
			match foe.boss_kind:
				1:
					# 石喉兽: slam, then a fan of arrows at the player.
					var spread := foe.pos.direction_to(player)
					if spread.is_zero_approx(): spread = foe.aim
					for index in 12:
						enemy_arrow(foe.pos, spread.rotated((index - 5.5) * (PI / 4.0) / 5.5), 168.0)
				3:
					for index in 10:
						enemy_arrow(foe.pos, Vector2.from_angle(foe.aim.angle() + index * TAU / 10.0), 168.0)
				_:
					if stage >= 2:
						var count := 4 if stage == 2 else 8
						for index in count:
							enemy_arrow(foe.pos, Vector2.from_angle(foe.aim.angle() + index * TAU / count))
		return true
	match foe.boss_kind:
		1:
			return tick_jaw(foe, delta)
		2:
			return tick_brood(foe, delta)
		3:
			tick_warden(foe, delta)
			return false
	foe.skill -= delta
	if foe.skill <= 0.0 and player.distance_to(foe.pos) < 320.0:
		start_boss_windup(foe)
		return true
	return false


# Floor 1: 石喉兽 — slow chaser that telegraphs a ground slam and answers with a fan of arrows.
func tick_jaw(foe: Foe, delta: float) -> bool:
	foe.skill -= delta
	if foe.skill <= 0.0 and player.distance_to(foe.pos) < 360.0:
		start_boss_windup(foe, 0.9)
		foe.skill = 2.4 if foe.hp > foe.max_hp * 0.5 else 1.6
		return true
	return false


# Floor 2: 噬群母 — summons escorts, then telegraphs a straight charge.
func tick_brood(foe: Foe, delta: float) -> bool:
	if foe.charge > 0.0:
		var start := foe.pos
		move_foe(foe, foe.pos + foe.dash_dir * 500.0 * minf(delta, foe.charge))
		foe.charge -= delta
		var closest := Geometry2D.get_closest_point_to_segment(player, start, foe.pos)
		if closest.distance_to(player) < foe.body + 7.0:
			hurt(BOSS_CONTACT[stage - 1])
		if foe.charge <= 0.0:
			effect(&"blast", foe.pos, Vector2.ZERO, 30, 0.25)
			for index in 20:
				enemy_arrow(foe.pos, Vector2.from_angle(index * TAU / 20.0 + elapsed * 0.5), 152.0)
		return true
	if foe.warn > 0.0:
		foe.warn -= delta
		foe.flash = 0.12
		if foe.warn <= 0.0:
			foe.charge = 0.525
			foe.aim = foe.dash_dir
		return true
	foe.skill -= delta
	if foe.skill <= 0.0:
		foe.skill = 3.0
		summon_brood(foe)
		return true
	foe.summon -= delta
	if foe.summon <= 0.0 and player.distance_to(foe.pos) < 420.0:
		foe.summon = 2.5
		foe.warn = 0.3
		foe.dash_dir = foe.aim
		hazards.append({"kind": "dash", "pos": foe.pos, "dir": foe.dash_dir, "length": 262.5, "width": foe.body * 2.0, "life": 0.3, "duration": 0.3})
		return true
	foe.volley -= delta
	if foe.volley <= 0.0 and player.distance_to(foe.pos) < 380.0:
		foe.volley = 0.8
		var spread := foe.pos.direction_to(player)
		for index in 10:
			enemy_arrow(foe.pos, spread.rotated((index - 4.5) * 0.12), 152.0)
	return false


func summon_brood(foe: Foe) -> void:
	effect(&"blast", foe.pos, Vector2.ZERO, 34, 0.3)
	for index in 3:
		if foes.size() >= FOE_CAP:
			break
		var at := foe.pos + Vector2.from_angle(index * TAU / 3.0 + elapsed * 0.7) * 36.0
		var escort := Foe.new(at, Kind.ELITE, 30.0, 48.0 + stage * 4, 11)
		escort.xp_reward = 0
		add_foe(escort)


# Floor 3: 守门者 — keeps its distance, alternates a spiral barrage with a sweeping beam.
func tick_warden(foe: Foe, delta: float) -> void:
	if foe.sweep > 0.0:
		foe.sweep -= delta
		foe.warn -= delta
		if foe.warn <= 0.0:
			foe.warn = 0.1
			foe.spiral_dir = foe.spiral_dir.rotated(0.35)
			for arm in 3:
				var dir := foe.spiral_dir.rotated(arm * TAU / 3.0)
				enemy_arrow(foe.pos + dir * 12.0, dir, 168.0)
		return
	foe.skill -= delta
	if foe.skill <= 0.0:
		foe.skill = 3.2
		if randf() < 0.4:
			warden_blink(foe)
		if foe.sweep_next:
			cast_sweep(foe)
		else:
			foe.sweep = 2.2
			foe.spiral_dir = foe.pos.direction_to(player)
			if foe.spiral_dir.is_zero_approx(): foe.spiral_dir = foe.aim
			foe.aim = foe.spiral_dir
			foe.warn = 0.0
		foe.sweep_next = not foe.sweep_next


func warden_blink(foe: Foe) -> void:
	var angle := randf() * TAU
	var at := player + Vector2.from_angle(angle) * 170.0
	effect(&"blast", foe.pos, Vector2.ZERO, 26, 0.25)
	move_foe(foe, at)
	foe.previous_pos = at
	effect(&"blast", at, Vector2.ZERO, 26, 0.25)


func cast_sweep(foe: Foe) -> void:
	var angle := foe.pos.direction_to(player).angle()
	hazards.append({"kind": "aim", "pos": foe.pos, "angle": angle, "life": 0.35, "duration": 0.35})
	effect(&"shield", foe.pos, Vector2.ZERO, 34, 0.4)


func split_slime(foe: Foe) -> void:
	for index in 2:
		if foes.size() >= FOE_CAP:
			break
		var at := foe.pos + Vector2.from_angle(PI * index + randf() * 0.6) * 12.0
		var child := Foe.new(at, Kind.SLIME, maxf(1.0, foe.max_hp * 0.5), 138.0, 4)
		child.split_able = false
		child.xp_reward = maxi(1, roundi(foe.xp_reward * 0.3))
		add_foe(child)


func imp_burst(foe: Foe) -> void:
	effect(&"explode", foe.pos, Vector2.ZERO, 34, 0.22)
	var power := 8 + (stage - 1) * 2
	if player.distance_to(foe.pos) < 34.0:
		hurt(power)
		if phase != Phase.PLAY: return
	for other: Foe in nearby_foes(foe.pos, 34):
		if other != foe and other.pos.distance_to(foe.pos) <= 34 + other.body:
			hit(other, power)
			if phase != Phase.PLAY: return


func eye_beam(foe: Foe) -> void:
	var angle := foe.aim.angle()
	hazards.append({"kind": "eyebeam", "pos": foe.pos, "angle": angle, "life": 0.15, "duration": 0.15})
	var heading := Vector2.from_angle(angle)
	var point := Geometry2D.get_closest_point_to_segment(player, foe.pos, foe.pos + heading * 700.0)
	if point.distance_to(player) < 12.0:
		hurt(LEADER_DAMAGE[stage - 1])


func enemy_arrow(at: Vector2, dir: Vector2, speed := 142.0) -> void:
	var arrow := Shot.new(at, dir * speed, LEADER_DAMAGE[stage - 1])
	arrow.hostile = true
	arrow.life = 3.0
	shots.append(arrow)
