extends Node2D

enum Phase { PLAY, LEVEL, VICTORY, DEFEAT }
enum Kind { MELEE, ARCHER, ELITE, BOSS }

const RUN_LENGTH := 75.0
const BOW_DRAW_TIME := 0.36
const DASH_TIME := 0.17
const DASH_COOLDOWN := 1.55
const SHIELD_DISTANCE := 430.0
const ULT_THRESHOLD := 4
const HERO_SCREEN := Vector2(320, 204)
const START_HEALTH := 100
const CONTACT_DAMAGE := 8
const ARROW_DAMAGE := 12
const HEAVY_CONTACT_DAMAGE := 16
const BOSS_BLAST_DAMAGE := 24
const LEVEL_HEAL := 10
const VITALITY_BONUS := 15
const UPGRADES := [
	["疾行", "移动速度 +14%"],
	["长锋", "剑刃与风的范围 +17%"],
	["快剑", "自动攻击间隔 −14%"],
	["锐刃", "斩击、风和突进伤害 +1"],
	["引晶", "经验拾取范围 +35%"],
	["护身", "生命上限 +15，额外回 15 HP"],
]

class Foe:
	var pos: Vector2
	var kind: Kind
	var hp: int
	var max_hp: int
	var speed: float
	var body: float
	var aim := Vector2.DOWN
	var skill := 0.0
	var lift := 0.0
	var flash := 0.0
	var dash_hit := -1
	var bow_draw_left := 0.0

	func _init(at: Vector2, type: Kind, health: int, pace: float, radius: float) -> void:
		pos = at
		kind = type
		hp = health
		max_hp = health
		speed = pace
		body = radius
		skill = 1.1 if type == Kind.ARCHER else 3.0

class Shot:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var wind: bool
	var hit: Array[Foe] = []

	func _init(at: Vector2, velocity: Vector2, duration: float, is_wind: bool) -> void:
		pos = at
		vel = velocity
		life = duration
		wind = is_wind

class Gem:
	var pos: Vector2
	var value: int
	var attracted := false

	func _init(at: Vector2, worth: int) -> void:
		pos = at
		value = worth

class Effect:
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
var elapsed := 0.0
var player := Vector2.ZERO
var facing := Vector2.RIGHT
var moving := false
var speed := 123.0
var attack_rate := 0.65
var attack_left := 0.28
var reach := 72.0
var damage := 2
var wind_stacks := 0
var dash_left := 0.0
var dash_cooldown := 0.0
var dash_vector := Vector2.RIGHT
var dash_id := 0
var shield_charge := 0.0
var immunity := 0.0
var hp := START_HEALTH
var max_hp := START_HEALTH
var xp := 0
var level := 1
var pickup_range := 51.0
var choices: Array[int] = []
var kills := 0
var ultimates := 0
var ultimate_left := 0.0
var ultimate_cooldown := 0.0
var boss: Foe
var boss_mark := Vector2.ZERO
var boss_windup := 0.0
var spawn_left := 0.25
var spawn_count := 0
var foes: Array[Foe] = []
var shots: Array[Shot] = []
var gems: Array[Gem] = []
var effects: Array[Effect] = []
var sound_bank := {
	&"slash": preload("res://assets/slash.wav"),
	&"slash_hit": preload("res://assets/slash_hit.wav"),
	&"wind_ready": preload("res://assets/wind_ready.wav"),
	&"wind": preload("res://assets/wind.wav"),
	&"dash": preload("res://assets/dash.wav"),
	&"ultimate": preload("res://assets/ultimate.wav"),
	&"hurt": preload("res://assets/hurt.wav"),
	&"level": preload("res://assets/level.wav"),
}
var sound_players := {}


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		for sound in sound_bank:
			var audio := AudioStreamPlayer.new()
			audio.stream = sound_bank[sound]
			add_child(audio)
			sound_players[sound] = audio
	# The first few enemies are already on patrol when the run begins.
	for at: Vector2 in [Vector2(106, -43), Vector2(-105, 94), Vector2(135, 64)]:
		foes.append(Foe.new(at, Kind.MELEE, 3, 37.0, 6.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				if phase == Phase.PLAY:
					start_dash(read_direction())
			KEY_R:
				if phase in [Phase.VICTORY, Phase.DEFEAT]:
					get_tree().reload_current_scene()
			KEY_1, KEY_2, KEY_3:
				choose(event.physical_keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := get_viewport().get_mouse_position()
		if phase == Phase.LEVEL:
			for index in choices.size():
				if card_rect(index).has_point(mouse):
					choose(index)
					return
		elif phase in [Phase.VICTORY, Phase.DEFEAT] and restart_rect().has_point(mouse):
			get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if phase == Phase.PLAY:
		var direction := read_direction()
		if elapsed > 0.0 or direction != Vector2.ZERO or dash_left > 0.0:
			step(delta, direction)


func step(delta: float, direction: Vector2) -> void:
	elapsed += delta
	immunity = maxf(0.0, immunity - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	ultimate_cooldown = maxf(0.0, ultimate_cooldown - delta)
	tick_effects(delta)
	tick_player(delta, direction)
	if phase != Phase.PLAY:
		return
	tick_spawns(delta)
	tick_foes(delta)
	if phase != Phase.PLAY:
		return
	tick_shots(delta)
	if phase != Phase.PLAY:
		return
	check_ultimate()
	tick_gems(delta)


func read_direction() -> Vector2:
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	return Vector2(float(right) - float(left), float(down) - float(up)).normalized()


func start_dash(direction: Vector2) -> void:
	if dash_cooldown > 0.0 or ultimate_left > 0.0:
		return
	dash_vector = direction if direction != Vector2.ZERO else facing
	dash_left = DASH_TIME
	dash_cooldown = DASH_COOLDOWN
	dash_id += 1
	facing = dash_vector
	# A charged swing can be buffered into the current dash.
	if wind_stacks == 2:
		attack_left = minf(attack_left, DASH_TIME * 0.52)
	play_sound(&"dash", -9.0)


func tick_player(delta: float, direction: Vector2) -> void:
	if ultimate_left > 0.0:
		ultimate_left = maxf(0.0, ultimate_left - delta)
		if ultimate_left == 0.0:
			for foe: Foe in foes.duplicate():
				if foe.pos.distance_to(player) <= 113.0 + foe.body:
					hit(foe, 12 + damage)
		return
	moving = direction != Vector2.ZERO or dash_left > 0.0
	if dash_left > 0.0:
		var from := player
		player += dash_vector * 720.0 * minf(delta, dash_left)
		effect(&"trail", from, player, 0, 0.17)
		for foe: Foe in foes.duplicate():
			var nearest := Geometry2D.get_closest_point_to_segment(foe.pos, from, player)
			if foe.dash_hit != dash_id and foe.pos.distance_to(nearest) <= 12.0 + foe.body:
				foe.dash_hit = dash_id
				hit(foe, damage)
		dash_left = maxf(0.0, dash_left - delta)
	elif direction != Vector2.ZERO:
		facing = direction
		var distance := speed * delta
		player += direction * distance
		shield_charge = minf(SHIELD_DISTANCE, shield_charge + distance)
	attack_left = maxf(0.0, attack_left - delta)
	if attack_left == 0.0 and phase == Phase.PLAY:
		auto_attack()


func auto_attack() -> void:
	attack_left = attack_rate
	var charged := wind_stacks == 2
	var radius := reach if not charged else 440.0
	var target: Foe
	var best := INF
	for foe in foes:
		var distance := player.distance_to(foe.pos)
		if distance <= radius + foe.body and distance < best:
			target = foe
			best = distance
	var aim := facing
	if target != null and player.distance_squared_to(target.pos) > 0.001:
		aim = player.direction_to(target.pos)
	if charged:
		if dash_left > 0.0:
			cast_ring()
		else:
			cast_wind(aim)
		return
	var landed := false
	for foe: Foe in foes.duplicate():
		var offset := foe.pos - player
		if offset.length() <= reach + foe.body and (offset.length_squared() < 144.0 or aim.dot(offset.normalized()) >= 0.33):
			landed = true
			hit(foe, damage)
	effect(&"slash", player, aim, reach, 0.24)
	wind_stacks = wind_stacks + 1 if landed else 0
	play_sound(&"slash", -20.0)
	if landed:
		play_sound(&"slash_hit", -13.0)
		if wind_stacks == 2:
			play_sound(&"wind_ready", -15.0)


func cast_wind(aim: Vector2) -> void:
	wind_stacks = 0
	shots.append(Shot.new(player + aim * 8.0, aim * 338.0, 1.4, true))
	effect(&"gust", player, aim, 37.0, 0.26)
	play_sound(&"wind", -8.0)


func cast_ring() -> void:
	wind_stacks = 0
	var radius := reach * 1.37
	effect(&"ring", player, Vector2.ZERO, radius, 0.44)
	for foe: Foe in foes.duplicate():
		if foe.pos.distance_to(player) <= radius + foe.body:
			launch(foe)
	play_sound(&"wind", -5.0)


func launch(foe: Foe) -> void:
	foe.lift = 1.28
	foe.bow_draw_left = 0.0
	hit(foe, damage)


func check_ultimate() -> void:
	if ultimate_cooldown > 0.0 or ultimate_left > 0.0:
		return
	var airborne: Array[Foe] = []
	for foe in foes:
		if foe.lift > 0.0:
			airborne.append(foe)
	if airborne.size() < ULT_THRESHOLD:
		return
	var target := airborne[0]
	var best := 0
	for candidate in airborne:
		var nearby := 0
		for other in airborne:
			if candidate.pos.distance_squared_to(other.pos) <= 113.0 * 113.0:
				nearby += 1
		if nearby > best:
			target = candidate
			best = nearby
	var from := player
	player = target.pos
	ultimate_left = 0.55
	ultimate_cooldown = 7.5
	dash_left = 0.0
	ultimates += 1
	effect(&"dash_flash", from, player, 0, 0.27)
	effect(&"ultimate", player, Vector2.ZERO, 113, 0.72)
	play_sound(&"ultimate", -8.0)


func tick_spawns(delta: float) -> void:
	if elapsed >= RUN_LENGTH and boss == null:
		boss = Foe.new(spawn_position(0.0), Kind.BOSS, 66, 39.0, 16.0)
		foes.append(boss)
	spawn_left -= delta
	if spawn_left > 0.0:
		return
	var interval := 0.78
	if elapsed >= 62.0:
		interval = 0.45
	elif elapsed >= 47.0:
		interval = 0.61
	elif elapsed >= 32.0:
		interval = 0.41
	elif elapsed >= 16.0:
		interval = 0.59
	spawn_left = interval
	if foes.size() >= 90:
		return
	spawn_count += 1
	var at := spawn_position(randf_range(0.0, TAU))
	if elapsed >= 47.0 and spawn_count % 6 == 0:
		foes.append(Foe.new(at, Kind.ELITE, 13, 42.0, 11.0))
	elif elapsed >= 16.0 and spawn_count % 8 == 0:
		foes.append(Foe.new(at, Kind.ARCHER, 5, 39.0, 6.0))
	else:
		foes.append(Foe.new(at, Kind.MELEE, 3 + int(elapsed >= 27.0) + int(elapsed >= 54.0), 38.0 + elapsed * 0.23, 6.0))


func spawn_position(angle: float) -> Vector2:
	var direction := Vector2.from_angle(angle)
	var distance := minf(345.0 / maxf(absf(direction.x), 0.001), 232.0 / maxf(absf(direction.y), 0.001))
	return player + direction * distance


func tick_foes(delta: float) -> void:
	for foe: Foe in foes.duplicate():
		foe.flash = maxf(0.0, foe.flash - delta)
		foe.lift = maxf(0.0, foe.lift - delta)
		var offset := player - foe.pos
		if foe != boss and offset.length_squared() > 980.0 * 980.0:
			foes.erase(foe)
			continue
		if foe.lift > 0.0:
			continue
		var distance := offset.length()
		var direction := offset.normalized()
		if direction != Vector2.ZERO and foe.bow_draw_left <= 0.0:
			foe.aim = direction
		match foe.kind:
			Kind.ARCHER:
				if foe.bow_draw_left > 0.0:
					foe.bow_draw_left = maxf(0.0, foe.bow_draw_left - delta)
					if foe.bow_draw_left == 0.0:
						shots.append(Shot.new(foe.pos + foe.aim * 9.0, foe.aim * 142.0, 3.0, false))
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
		var separation := Vector2.ZERO
		for other in foes:
			if other == foe:
				continue
			var apart := foe.pos - other.pos
			var spacing := foe.body + other.body + 4.0
			var squared := apart.length_squared()
			if squared < spacing * spacing and squared > 0.001:
				separation += apart.normalized() * (1.0 - sqrt(squared) / spacing)
		if foe.bow_draw_left <= 0.0:
			foe.pos += (direction + separation * 1.35).limit_length(1.0) * foe.speed * delta
		if foe.pos.distance_to(player) < foe.body + 7.0:
			hurt(HEAVY_CONTACT_DAMAGE if foe.kind in [Kind.ELITE, Kind.BOSS] else CONTACT_DAMAGE)
			if phase == Phase.DEFEAT:
				return


func tick_boss(foe: Foe, delta: float) -> bool:
	if boss_windup > 0.0:
		boss_windup = maxf(0.0, boss_windup - delta)
		if boss_windup == 0.0:
			effect(&"blast", boss_mark, Vector2.ZERO, 52, 0.35)
			if player.distance_to(boss_mark) < 52.0:
				hurt(BOSS_BLAST_DAMAGE)
		return true
	foe.skill -= delta
	if foe.skill <= 0.0 and player.distance_to(foe.pos) < 320.0:
		boss_mark = player
		boss_windup = 0.90
		foe.skill = 2.55
		return true
	return false


func tick_shots(delta: float) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot := shots[index]
		var previous := shot.pos
		shot.pos += shot.vel * delta
		shot.life -= delta
		if shot.wind:
			for foe: Foe in foes.duplicate():
				if foe in shot.hit:
					continue
				var point := Geometry2D.get_closest_point_to_segment(foe.pos, previous, shot.pos)
				if point.distance_to(foe.pos) <= reach * 0.36 + foe.body:
					shot.hit.append(foe)
					launch(foe)
					if phase == Phase.VICTORY:
						return
		else:
			var point := Geometry2D.get_closest_point_to_segment(player, previous, shot.pos)
			if point.distance_to(player) < 9.0:
				hurt(ARROW_DAMAGE)
				shot.life = 0.0
		if shot.life <= 0.0:
			shots.remove_at(index)
		if phase == Phase.DEFEAT:
			return


func hit(foe: Foe, amount: int) -> void:
	foe.hp -= amount
	foe.flash = 0.14
	if foe.hp > 0:
		return
	foes.erase(foe)
	kills += 1
	effect(&"fall", foe.pos, Vector2.ZERO, foe.body + 8.0, 0.28)
	if foe == boss:
		phase = Phase.VICTORY
		return
	var worth := 1
	if foe.kind == Kind.ARCHER:
		worth = 2
	elif foe.kind == Kind.ELITE:
		worth = 4
	gems.append(Gem.new(foe.pos, worth))


func hurt(amount: int) -> void:
	if immunity > 0.0 or dash_left > 0.0 or ultimate_left > 0.0:
		return
	immunity = 0.73
	if shield_charge >= SHIELD_DISTANCE:
		shield_charge = 0.0
		effect(&"shield", player, Vector2.ZERO, 25.0, 0.55)
	else:
		hp = maxi(0, hp - amount)
		effect(&"hurt", player, Vector2.ZERO, 25.0, 0.29)
	play_sound(&"hurt", -11.0)
	if hp == 0:
		phase = Phase.DEFEAT


func xp_target() -> int:
	return 5 + (level - 1) * 10


func tick_gems(delta: float) -> void:
	for index in range(gems.size() - 1, -1, -1):
		var gem := gems[index]
		var distance := player.distance_to(gem.pos)
		if distance < pickup_range:
			gem.attracted = true
		if distance <= 9.0:
			xp += gem.value
			gems.remove_at(index)
		elif gem.attracted:
			gem.pos = gem.pos.move_toward(player, delta * (185.0 + distance * 1.9))
	if xp >= xp_target():
		open_cards()


func open_cards() -> void:
	xp -= xp_target()
	phase = Phase.LEVEL
	if level == 1:
		choices.assign([0, 1, 2])
	else:
		var pool := range(UPGRADES.size())
		pool.shuffle()
		choices.assign(pool.slice(0, 3))
	play_sound(&"level", -9.0)


func choose(index: int) -> void:
	if phase != Phase.LEVEL or index < 0 or index >= choices.size():
		return
	match choices[index]:
		0: speed *= 1.14
		1: reach *= 1.17
		2: attack_rate *= 0.86
		3: damage += 1
		4: pickup_range *= 1.35
		5:
			max_hp += VITALITY_BONUS
			hp += VITALITY_BONUS
	hp = mini(max_hp, hp + LEVEL_HEAL)
	immunity = maxf(immunity, 0.85)
	level += 1
	phase = Phase.PLAY
	if xp >= xp_target():
		open_cards()


func tick_effects(delta: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].life -= delta
		if effects[index].life <= 0.0:
			effects.remove_at(index)


func effect(type: StringName, at: Vector2, vector: Vector2, radius: float, duration: float) -> void:
	effects.append(Effect.new(type, at, vector, radius, duration))


func play_sound(sound: StringName, volume: float) -> void:
	var audio: AudioStreamPlayer = sound_players.get(sound)
	if audio != null:
		audio.volume_db = volume
		audio.play()


func card_rect(index: int) -> Rect2:
	return Rect2(77 + index * 164, 156, 158, 89)


func restart_rect() -> Rect2:
	return Rect2(254, 249, 132, 33)
