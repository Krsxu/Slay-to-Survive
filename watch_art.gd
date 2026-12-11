extends Node2D

const Game = preload("res://watch.gd")
const ART = preload("res://assets/dungeon.png")
const UI_SMALL = preload("res://assets/kenney/ui-small.png")
const UI_LARGE = preload("res://assets/kenney/ui-large.png")
const SPIN = preload("res://assets/pixelfx/melee-spin-slash.png")
const SPARK = preload("res://assets/pixelfx/impacts-hit-spark.png")
const SHIELD = preload("res://assets/pixelfx/impacts-shield-block.png")
const SLAM = preload("res://assets/pixelfx/impacts-ground-slam.png")
const VIEW := Vector2(640, 384)
const PAPER := Color("#eef3f0")
const GRAY := Color("#a5b5c8")
const TEAL := Color("#8cf5e2")
const GUARD := Color("#f4d6a1")
const GOLD := Color("#ffc584")
const RED := Color("#fb846f")
const LASER_HEIGHT := Vector2(0, -8)
const RING_TILE := Rect2(352, 96, 64, 64)
const COURT = preload("res://assets/windcourt.png")
const MOBS = preload("res://assets/monsters.png")

@onready var game := get_parent() as Game
var camera := Vector2.ZERO
var last_draw_state: Array = []
var cjk := SystemFont.new()
var panel := StyleBoxTexture.new()
var card := StyleBoxTexture.new()
var selected := StyleBoxTexture.new()
var meter := StyleBoxTexture.new()


func _ready() -> void:
	cjk.font_names = PackedStringArray(["Hiragino Sans GB", "Heiti SC", "PingFang SC", "Microsoft YaHei"])
	style(panel, 16, Color("#515f74"))
	style(card, 29, Color("#647e9f"))
	style(selected, 22, Color("#84b2cb"))
	meter.texture = UI_SMALL
	meter.region_rect = small_tile(69).grow(-2.0)
	meter.modulate_color = Color("#7791ad")
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		meter.set_texture_margin(side, 2.0)


func style(box: StyleBoxTexture, tile: int, tint: Color) -> void:
	box.texture = UI_LARGE
	box.region_rect = Rect2(Vector2(tile % 13, tile / 13) * 32.0, Vector2(32, 32))
	box.modulate_color = tint
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 8.0)


func _process(_delta: float) -> void:
	if game == null: return
	# Canvas commands remain valid between physics ticks and while menus are paused.
	# The title alone animates from wall-clock time rather than game time.
	if game.phase != Game.Phase.TITLE:
		var state := [TranslationServer.get_locale(), game.elapsed, game.phase, game.menu_open, game.inv_page, game.player,
			game.hp, game.max_hp, game.xp, game.level, game.stage, game.floor_levels,
			game.kills, game.owned.size(), game.rage, game.hit_count, game.boss,
			game.choices.duplicate(), Input.is_key_pressed(KEY_SHIFT), get_viewport().get_mouse_position(), get_viewport_rect().size]
		if state == last_draw_state: return
		last_draw_state = state
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	if game.phase == Game.Phase.TITLE:
		draw_title()
		return
	camera = (game.player - Game.HERO_SCREEN).round()
	draw_floor()
	for zone in game.hazards:
		var pos: Vector2 = zone.pos - camera
		match zone.kind:
			"ring":
				pos += LASER_HEIGHT
				var radius := 10 + (0.9 - float(zone.life)) * 38
				var tint := RED if game.owned.has(118) else TEAL
				draw_arc(pos, radius, 0, TAU, 48, Color(tint, 0.16), 8, true)
				draw_arc(pos, radius, 0, TAU, 48, tint, 3, true)
				var angle := game.elapsed * 5.0
				for i in 3:
					draw_arc(pos, radius, angle, angle + 0.65, 10, PAPER, 1.25, true)
					angle += TAU / 3
			"bomb": draw_circle(pos, 5, GOLD)
			"fire": draw_circle(pos, 18, Color(RED, 0.35))
			"dash":
				var lane_end := pos + Vector2(zone.dir) * float(zone.length)
				var lane_width: float = float(zone.get("width", 46.0))
				draw_line(pos, lane_end, Color(RED, 0.30), lane_width)
			"eyebeam":
				var ebeam := Vector2.from_angle(float(zone.angle))
				draw_line(pos, pos + ebeam * 700.0, Color("#9fd8ff", 0.30), 14.0)
				draw_line(pos, pos + ebeam * 700.0, PAPER, 4.0)
			"aim":
				var aim_dir := Vector2.from_angle(float(zone.angle))
				var pulse := 0.25 + 0.2 * sin(game.elapsed * 18.0)
				var tip := pos + aim_dir * Game.SWEEP_LENGTH
				draw_line(pos, tip, Color(RED, pulse * 0.4), Game.SWEEP_WIDTH)
				draw_line(pos, tip, Color(RED, pulse), 10.0)
			"sweep":
				var beam_dir := Vector2.from_angle(float(zone.angle))
				var tip := pos + beam_dir * Game.SWEEP_LENGTH
				draw_line(pos, tip, Color(RED, 0.22), Game.SWEEP_WIDTH)
				draw_line(pos, tip, Color("#ff5a6e", 0.9), 20.0)
				draw_line(pos, tip, PAPER, 7.5)
	for fx in game.effects:
		if fx.type in [&"trail", &"blast"]:
			draw_effect(fx)
	if game.boss_windup > 0.0:
		var at: Vector2 = game.boss_mark - camera
		var slam := (game.boss.body if game.boss != null else 16.0) + 30.0
		sprite_frame(UI_LARGE, RING_TILE, at, Vector2.ONE * slam * 2.0, RED)
		var radius := lerpf(9.0, slam * 2.0, 1.0 - game.boss_windup / maxf(0.01, game.boss_windup_total))
		sprite_frame(UI_LARGE, RING_TILE, at, Vector2.ONE * radius, Color(GOLD, 0.48))
	for foe in game.foes:
		draw_foe(foe)
	draw_hero()
	for shot in game.shots:
		if not shot.hostile: draw_shot(shot)
	for fx in game.effects:
		if fx.type not in [&"trail", &"blast"]:
			draw_effect(fx)
	for shot in game.shots:
		if shot.hostile: draw_shot(shot)
	if game.boss != null and not Rect2(13, 70, 614, 263).has_point(game.boss.pos - camera):
		var direction := game.player.direction_to(game.boss.pos)
		var distance := minf(296.0 / maxf(absf(direction.x), 0.001), 120.0 / maxf(absf(direction.y), 0.001))
		icon(8, Game.HERO_SCREEN + direction * distance, 21.0, GOLD, direction.angle() + PI / 2.0)
	if game.phase != Game.Phase.PLAY:
		draw_overlay()
	elif game.menu_open:
		draw_hud()
		draw_inventory()
	else:
		draw_hud()


func draw_title() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color("#0a0f16"))
	draw_texture_rect(COURT, Rect2(0, VIEW.y - 96, VIEW.x, 96), true, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(0, 0, VIEW.x, VIEW.y), Color(0.02, 0.04, 0.07, 0.35))
	text(Vector2(320, 158), "Slay to Survive", 52, PAPER, true)
	draw_line(Vector2(212, 184), Vector2(428, 184), Color(GOLD, 0.5), 1)
	var glow := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 320.0)
	text(Vector2(320, 246), tr("按任意键开始"), 18, Color(GOLD, glow), true)
	text(Vector2(320, 352), tr("WASD 移动　空格突进　TAB 状态"), 11, Color(GRAY, 0.6), true)


func draw_inventory() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.035, 0.06, 0.97))
	draw_style_box(panel, Rect2(10, 10, 620, 364))
	text(Vector2(320, 34), tr("状态与道具"), 16, PAPER, true)

	text(Vector2(24, 58), tr("生命 %d / %d") % [game.hp, game.max_hp], 12, PAPER)
	text(Vector2(150, 58), tr("攻击力 %.2f") % game.base_damage(), 12, PAPER)
	text(Vector2(246, 58), tr("射速 %.2f") % game.fire_rate(), 12, PAPER)
	text(Vector2(344, 58), tr("移速 %d") % roundi(game.move_speed()), 12, PAPER)
	text(Vector2(438, 58), tr("等级 %d") % game.level, 12, PAPER)
	text(Vector2(520, 58), tr("击杀 %d") % game.kills, 12, PAPER)

	text(Vector2(24, 78), tr("第 %d / 3 层　·　本层升级 %d / %d") % [game.stage, game.floor_levels, game.floor_upgrade_target()], 11, GRAY)

	var names := PackedStringArray([tr("手枪")])
	for id: int in game.weapon_cooldowns:
		if id != 0:
			names.append(tr(Game.Items.CARDS[id][0]))
	text(Vector2(24, 98), tr("武器 %d/%d：%s") % [names.size(), Game.Items.WEAPON_LIMIT, " · ".join(names)], 11, GOLD)

	text(Vector2(24, 116), tr("攻击力 %.2f × (1 + 通用增伤 %.0f%%) = %.2f；专项增伤同区相加") % [game.base_damage(), game.damage_bonus() * 100, game.damage()], 10, TEAL)
	var weapon_row := 0
	for id: int in game.weapon_cooldowns:
		text(Vector2(24, 133 + weapon_row * 15), fit(weapon_damage_text(id), 10, 590), 10, PAPER)
		weapon_row += 1
	text(Vector2(24, 177), tr("主攻击暴击 ×2；同轮同敌首中触发特效，回程与碎片无命中特效"), 9, GRAY)

	var ids: Array = game.owned.keys()
	ids.sort_custom(func(a, b):
		var ta := Game.Items.tier(a)
		var tb := Game.Items.tier(b)
		return ta < tb if ta != tb else a < b)
	var counts := [0, 0, 0]
	for id: int in ids:
		var rank := Game.Items.tier(id)
		if rank >= 0:
			counts[rank] += 1
	var per_page := 20
	var pages := maxi(1, ceili(float(ids.size()) / per_page))
	game.inv_page = clampi(game.inv_page, 0, pages - 1)
	var start := game.inv_page * per_page
	text(Vector2(24, 190), tr("道具 %d 件　普通 %d · 稀有 %d · 传说 %d") % [ids.size(), counts[0], counts[1], counts[2]], 11, TEAL)
	if pages > 1:
		var page_text := "%d / %d" % [game.inv_page + 1, pages]
		var page_width := cjk.get_string_size(page_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		text(Vector2(616 - page_width, 190), page_text, 11, GRAY)

	var shown := mini(per_page, ids.size() - start)
	for index in shown:
		var id: int = ids[start + index]
		var column := index / 10
		var row := index % 10
		var x := 24 + column * 300
		var y := 200 + row * 15
		var rank := Game.Items.tier(id)
		var tint: Color = [PAPER, Color("#8fcaff"), GOLD][rank] if rank >= 0 else PAPER
		draw_rect(Rect2(x, y - 8, 4, 4), tint)
		var title := tr(Game.Items.CARDS[id][0])
		text(Vector2(x + 8, y), title, 11, tint)
		var data: Array = Game.Items.CARDS[id]
		var parts := PackedStringArray()
		for line in data.slice(1):
			parts.append(tr(line))
		var effect := tr("，").join(parts)
		var title_width := cjk.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		text(Vector2(x + 14 + title_width, y), fit(effect, 9, 288 - title_width), 9, GRAY)

	text(Vector2(24, 362), tr("Q / E 翻页　·　TAB 或 ESC 关闭"), 10, GRAY)


func weapon_damage_text(id: int) -> String:
	var title := tr("手枪") if id == 0 else tr(Game.Items.CARDS[id][0])
	var power: float = game.damage(id) * game.weapon_multiplier(id)
	var count: int = game.multishot()
	var interval: float = game.weapon_interval(id)
	var detail := ""
	if Game.ORBIT_POWER.has(id):
		detail = tr("每次接触 %.2f；每颗对同敌间隔 ≥0.50 秒") % power
	elif id in [68,118]:
		if id == 118 and game.weapon_is_charged(id):
			detail = tr("每段 %.2f × %d 束；蓄力 %.2f 秒 + 9 段喷射") % [power,count,interval]
		else:
			detail = tr("每次 %.2f × %d 束；间隔 %.2f 秒") % [power,count,interval]
	elif id == 395:
		detail = tr("每跳 %.2f～%.2f × %d 环；蓄力 %.2f 秒") % [power*0.75,power*1.5,count,interval]
	elif id in [114,579]:
		detail = tr("挥砍 %.2f × %d 段；间隔 %.2f 秒%s") % [power,count,interval,tr("，另发剑气") if id == 579 else ""]
	else:
		detail = tr("每发 %.2f × %d 发；间隔 %.2f 秒") % [power,count,interval]
	return title + tr("：") + detail


func fit(value: String, size: int, width: float) -> String:
	if width <= 8.0:
		return ""
	if cjk.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return value
	var cut := value
	while cut.length() > 1 and cjk.get_string_size(cut + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		cut = cut.substr(0, cut.length() - 1)
	return cut + "…"


func draw_floor() -> void:
	var size := COURT.get_size()
	var origin := -(camera + Vector2(320, 224)).posmodv(size)
	for y in range(int(origin.y), int(VIEW.y), int(size.y)):
		for x in range(int(origin.x), int(VIEW.x), int(size.x)):
			draw_texture(COURT, Vector2(x, y))


func draw_foe(foe: Game.Foe) -> void:
	var at: Vector2 = (foe.pos - camera).round()
	var lift := 0.0
	if foe.kind == Game.Kind.BOSS and foe == game.boss and foe.boss_kind == 1 and game.boss_windup > 0.0:
		var t := 1.0 - game.boss_windup / maxf(0.01, game.boss_windup_total)
		at = (game.boss_jump_from.lerp(game.boss_mark, t) - camera).round()
		lift = sin(t * PI) * 56.0
	if not Rect2(Vector2.ZERO, VIEW).grow(160.0).has_point(at):
		return
	var frame := floori(game.elapsed * (8.0 if foe.kind == Game.Kind.BOSS else 10.0) + foe.speed) % 4
	var size := Vector2(16, 16)
	var source := Vector2(432 + frame * 16, 88)
	var tint := Color("#afbed8")
	var sheet: Texture2D = ART
	match foe.kind:
		Game.Kind.SLIME:
			source = Vector2((frame % 2) * 16, 0)
			tint = Color("#bff0a8")
			sheet = MOBS
		Game.Kind.IMP:
			source = Vector2((2 + frame % 2) * 16, 0)
			tint = Color("#ffb4a2")
			sheet = MOBS
		Game.Kind.EYE:
			source = Vector2((4 + frame % 2) * 16, 0)
			tint = Color("#d8ecff")
			sheet = MOBS
		Game.Kind.MINION:
			tint = Color("#9ba995")
		Game.Kind.ARCHER:
			source = Vector2(432 + frame * 16, 40)
			tint = Color("#f5cb97")
			if foe.bow_draw_left > 0.0:
				source.x = 432
				tint = RED
		Game.Kind.ELITE:
			size = Vector2(16, 23)
			source = Vector2(432 + frame * 16, 273)
			tint = Color("#dbb7fa")
		Game.Kind.BOSS:
			match foe.boss_kind:
				1:
					size = Vector2(32, 36)
					source = Vector2(16 + frame * 32, 428)
					tint = Color("#ff9b8a")
				2:
					size = Vector2(14, 21)
					source = Vector2(449 + frame * 16, 273)
					tint = Color("#d8a6ff")
				_:
					size = Vector2(15, 20)
					source = Vector2(128 + frame * 16, 140)
					tint = Color("#bfe6ff")
	if foe.flash > 0.0:
		tint = PAPER
	if foe.frozen > 0: tint = TEAL
	elif foe.poison > 0: tint = Color("#9ac56d")
	elif foe.charm > 0: tint = Color("#e9a6c9")
	icon(81, at, foe.body * (1.5 if foe.kind == Game.Kind.BOSS else 2.3), Color(0.23, 0.23, 0.28, 0.55))
	var facing := -1.0 if foe.aim.x < 0 else 1.0
	var zoom := 0.8 if foe.kind == Game.Kind.MINION else 1.0
	if foe.kind == Game.Kind.BOSS:
		zoom = 3.0 if foe.boss_kind <= 0 else [3.0, 7.0, 6.0][foe.boss_kind - 1]
	sprite(at + Vector2(0, 1 - lift), source, size, tint, facing, zoom, sheet)
	if foe.kind == Game.Kind.ARCHER:
		if foe.bow_draw_left > 0.0:
			var pull := 1.0 - foe.bow_draw_left / Game.BOW_DRAW_TIME
			draw_set_transform(at, foe.aim.angle())
			var nock := Vector2(3 - roundf(5 * pull), 0)
			draw_polyline(PackedVector2Array([Vector2(5, -9), Vector2(9, -5), Vector2(11, 0), Vector2(9, 5), Vector2(5, 9)]), GOLD, 2)
			draw_polyline(PackedVector2Array([Vector2(5, -9), nock, Vector2(5, 9)]), PAPER)
			draw_line(nock, Vector2(17, 0), PAPER)
			draw_colored_polygon(PackedVector2Array([Vector2(20, 0), Vector2(15, -2), Vector2(15, 2)]), RED)
			draw_set_transform(Vector2.ZERO)
		else:
			sprite(at + Vector2(6 * facing, 0), Vector2(289, 195), Vector2(14, 26), tint, facing, 0.55)
	if foe.kind == Game.Kind.EYE:
		var eye_center := at + Vector2(0, -8)
		var eye_dir := Vector2.from_angle(foe.aim.angle())
		if foe.warn > 0.0:
			draw_line(eye_center, eye_center + eye_dir * 700.0, Color("#9fd8ff", 0.35), 4.0)
		if foe.charge > 0.0:
			var charge_t := 1.0 - foe.charge / 0.2
			# Wind-up: the line thickens and a hot core grows until the beam fires.
			draw_line(eye_center, eye_center + eye_dir * 700.0, Color("#9fd8ff", 0.18 + 0.55 * charge_t), 4.0 + 8.0 * charge_t)
			draw_arc(eye_center, 9.0 + charge_t * 14.0, 0, TAU, 20, Color("#9fd8ff", 0.6 + 0.35 * charge_t), 2.0 + 1.5 * charge_t)
			draw_circle(eye_center, 3.0 + 4.0 * charge_t, Color(1.0, 1.0, 1.0, 0.35 + 0.5 * charge_t))
	if foe.kind == Game.Kind.ELITE:
		bar(Rect2(at + Vector2(-9, -26), Vector2(18, 4)), float(foe.hp) / foe.max_hp, 73)
	if foe.kind == Game.Kind.BOSS:
		if foe.boss_kind == 2:
			draw_arc(at, foe.body + 9, 0, TAU, 28, Color("#d8a6ff", 0.35), 1)
		elif foe.boss_kind == 3:
			var spin := game.elapsed * 1.6
			for index in 3:
				draw_arc(at, foe.body + 8, spin + index * TAU / 3.0, spin + index * TAU / 3.0 + 0.7, 8, Color(GOLD, 0.55), 1.5)


func draw_hero() -> void:
	if game.shield_left > 0.0 or game.unicorn_left > 0.0:
		var ring := Color(1.0, 1.0, 1.0, 0.5 if game.unicorn_left > 0.0 else 0.35)
		draw_arc((game.player - camera).round(), 20.0, 0, TAU, 24, ring, 2.0)
	var at: Vector2 = (game.player - camera).round()
	icon(81, at, 20.0, Color(0.23, 0.23, 0.28, 0.64))
	var tint := Color("#c8fded")
	if game.immunity > 0.0 and floori(game.elapsed * 22.0) % 2 == 0:
		tint = RED
	var frame := floori(game.elapsed * (12.0 if game.moving else 5.0)) % 4
	var x := 192 if game.moving else 128
	var flip := -1.0 if game.facing.x < 0.0 else 1.0
	var feet := at + Vector2(0, 2)
	sprite(feet, Vector2(x + frame * 16, 4), Vector2(16, 28), tint, flip, 1.3)
	if not game.orbit_order.is_empty():
		for index in game.orbit_count():
			var orb := game.orbit_position(index) - camera
			if game.owned.has(57) and game.block_left <= 0.0:
				draw_arc(orb, Game.GUARD_BLOCK_RADIUS, 0, TAU, 24, Color(GUARD, 0.42), 1)
			draw_circle(orb, 6, GOLD)
			draw_circle(orb, 3, PAPER)
	var drawn := 0
	for id: int in game.weapon_cooldowns:
		if Game.ORBIT_POWER.has(id): continue
		var offset := Vector2(0, ceilf(drawn / 2.0) * (-6 if drawn % 2 == 1 else 6)).rotated(game.aim.angle())
		var hand := feet - Vector2(0, 11) + offset
		draw_set_transform(hand, game.aim.angle())
		match id:
			114, 579:
				draw_line(Vector2(3, 1), Vector2(19, 1), PAPER, 3)
				draw_line(Vector2(5, -3), Vector2(5, 4), GOLD, 2)
				if id == 114 and game.owned.has(245):
					draw_line(Vector2(3, -6), Vector2(19, -6), PAPER, 3)
			0:
				draw_rect(Rect2(2, -3, 12, 4), PAPER)
				draw_rect(Rect2(2, 1, 4, 4), GOLD)
			_:
				draw_rect(Rect2(2, -3, 12, 6), GRAY)
				draw_rect(Rect2(12, -2, 4, 4), RED if id in [118, 149] else TEAL)
		draw_set_transform(Vector2.ZERO)
		if id in [69, 149, 118, 395] and game.weapon_cooldowns[id] > 0:
			bar(Rect2(at + Vector2(-11, -35 - drawn * 4), Vector2(22, 3)), 1 - game.weapon_cooldowns[id] / game.weapon_interval(id), 73)
		drawn += 1
	if game.owned.has(331): draw_arc(at, game.aura_radius(), 0, TAU, 48, Color(GOLD, 0.42), 1)


func draw_shot(shot: Game.Shot) -> void:
	var at: Vector2 = shot.pos - camera
	var direction := shot.vel.normalized()
	if shot.hostile:
		draw_set_transform(at, direction.angle())
		draw_line(Vector2(-9, 0), Vector2(4, 0), PAPER)
		draw_colored_polygon(PackedVector2Array([Vector2(7, 0), Vector2(2, -2), Vector2(2, 2)]), RED)
		draw_set_transform(Vector2.ZERO)
		return
	if shot.shard:
		draw_circle(at, 2, TEAL)
		return
	draw_line(at - direction * 6, at, TEAL, 2)
	draw_circle(at, 3 if game.owned.has(330) else 4, GOLD if shot.explosive else TEAL)
	draw_circle(at, 1.5, PAPER)


func draw_effect(fx: Game.Effect) -> void:
	var at := fx.pos - camera
	var progress := 1.0 - fx.life / fx.duration
	match fx.type:
		&"laser", &"blood":
			at += LASER_HEIGHT
			var end := fx.vector - camera + LASER_HEIGHT
			var tint := Color("#ff4a66") if fx.type == &"blood" else Color("#47dff8")
			var fade := 1.0 - progress * progress
			var width := fx.radius * lerpf(2.2, 0.8, progress)
			draw_line(at, end, Color(tint, 0.12 * fade), width * 3.2, true)
			draw_line(at, end, Color(tint, 0.4 * fade), width * 1.65, true)
			draw_line(at, end, Color(tint, fade), width, true)
			draw_line(at, end, Color(PAPER, fade), maxf(1.0, width * 0.32), true)
			draw_circle(at, width * 0.85, Color(tint, fade))
			draw_line(at.lerp(end, progress), at.lerp(end, minf(1.0, progress + 0.08)), Color(Color.WHITE, fade), width * 0.6, true)
		&"laser_hit", &"blood_hit":
			at += LASER_HEIGHT
			var tint := RED if fx.type == &"blood_hit" else TEAL
			var fade := 1.0 - progress
			draw_circle(at, fx.radius * (2.0 + progress), Color(tint, 0.16 * fade))
			draw_circle(at, fx.radius * fade, Color(PAPER, fade))
			for side: float in [-1.0, 1.0]:
				var spark := fx.vector.rotated(side * 0.95)
				draw_line(at + spark * progress * 7, at + spark * (4 + progress * 7), Color(tint, fade), 1.4, true)
		&"laser_return":
			at += LASER_HEIGHT
			var end := fx.vector - camera + LASER_HEIGHT
			draw_circle(at.lerp(end, progress), fx.radius, Color(PAPER, 1.0 - progress))
		&"beam":
			draw_line(at, fx.vector - camera, TEAL, fx.radius * 2)
			draw_line(at, fx.vector - camera, PAPER, 1)
		&"explode":
			draw_arc(at, maxf(1, fx.radius * progress), 0, TAU, 24, GOLD, 2)
		&"ring":
			animate(SPIN, Vector2(208, 104), 11, progress, at, Vector2(3.15, 3.2) * fx.radius)
		&"blast":
			animate(SLAM, Vector2(288, 208), 39, progress * 0.77, at - Vector2(0, 22), Vector2(155, 112), RED)
		&"shield":
			if progress < 0.65:
				animate(SHIELD, Vector2(148, 104), 14, progress / 0.65, at - Vector2(0, 10), Vector2(88, 62), GUARD)
		&"hurt", &"fall":
			var tint := RED if fx.type == &"hurt" else Color("#dde3fa")
			animate(SPARK, Vector2(136, 80), 7, progress, at, Vector2(59, 35), tint)
		&"trail":
			var end := fx.vector - camera
			var frame := floori(game.elapsed * 14.0) % 4
			var x := 192 + frame * 16
			var facing := -1.0 if end.x < at.x else 1.0
			sprite(at + Vector2(0, 2), Vector2(x, 4), Vector2(16, 28), Color(TEAL, 0.48 * (1.0 - progress)), facing, 1.3)
func equipment_text() -> String:
	var names := PackedStringArray()
	for id: int in game.weapon_cooldowns:
		names.append(tr("手枪") if id == 0 else tr(Game.Items.CARDS[id][0]))
	return tr("武器 %d/%d　%s") % [names.size(), Game.Items.WEAPON_LIMIT, " · ".join(names)]


func draw_hud() -> void:
	bar(Rect2(8, 8, 82, 10), float(game.hp) / game.max_hp, 71)
	text(Vector2(96, 17), "%d / %d" % [game.hp, game.max_hp], 12, PAPER)
	bar(Rect2(8, 22, 82, 6), float(game.xp) / game.xp_target(), 73)
	var level_label := tr("等级 %d") % game.level
	if game.boss == null and game.xp >= game.xp_target() and game.elapsed < game.next_level_pick:
		level_label += tr("　%.1f 秒后选卡") % (ceilf((game.next_level_pick - game.elapsed) * 10.0) / 10.0)
	text(Vector2(96, 30), level_label, 10, GRAY)

	text(Vector2(8, 45), tr("%s　·　道具 %d") % [equipment_text(), game.owned.size()], 11, TEAL)
	text(Vector2(540, 18), tr("第 %d / 3 层") % game.stage, 14, GOLD)
	if game.boss != null:
		var title: String = game.boss_title()
		var title_width := cjk.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		text(Vector2(540 - title_width - 6, 36), title, 11, RED)
		bar(Rect2(540, 28, 88, 8), game.boss.hp / game.boss.max_hp, 71)
	else:
		text(Vector2(540, 35), tr("升级 %d / %d") % [game.floor_levels, game.floor_upgrade_target()], 11, GRAY)

	if game.dash_cooldown > 0.0:
		var track := Rect2(Game.HERO_SCREEN + Vector2(-9, 5), Vector2(18, 3))
		draw_rect(track, Color("#182029"))
		bar(track, 1.0 - game.dash_cooldown / Game.DASH_COOLDOWN, 79)
	text(Vector2(8, 378), tr("TAB 状态与道具"), 9, Color(GRAY, 0.75))


# Card text in the inventory describes an owned item. Only offers show a before/after.
func offer_lines(id: int) -> Array:
	var lines: Array = Game.Items.CARDS[id].slice(1).map(func(line): return tr(line))
	if id in [104, 224]:
		var other := 224 if id == 104 else 104
		if game.owned.has(other):
			lines[0] = tr("半伤碎片 %d → 4 枚") % (3 if other == 224 else 2)
			lines[1] = tr("激光和近战对周围敌人造成 150% 伤害")
		return lines
	if id not in [1, 28, 51, 245, 358, 2, 153, 330]: return lines
	# Project only deterministic stat cards. Keep gameplay and its RNG untouched.
	var preview := Game.new()
	preview.owned = game.owned.duplicate()
	preview.owned[id] = true
	preview.max_hp = game.max_hp
	preview.hp = mini(game.hp + Game.LEVEL_HEAL, game.max_hp) if game.phase == Game.Phase.LEVEL else game.hp
	preview.rage = game.rage
	preview.hit_count = game.hit_count
	preview.treatment = game.treatment
	match id:
		1:
			lines.append(tr("手枪每秒 %.2f → %.2f 次攻击") % [game.fire_rate(), preview.fire_rate()])
		28:
			lines.append(tr("每秒移动 %d → %d 像素") % [roundi(game.move_speed()), roundi(preview.move_speed())])
		51:
			lines.append(tr("当前攻击力 %.2f → %.2f") % [game.base_damage(), preview.base_damage()])
		245, 358, 2, 153:
			lines[0] = tr("手枪每次 %d → %d 发") % [game.multishot(), preview.multishot()]
		330:
			lines[1] = tr("通用增伤 %+.0f%% → %+.0f%%") % [100 * game.damage_bonus(), 100 * preview.damage_bonus()]
			if game.owned.has(118):
				lines.append(tr("血线蓄力 %.2f → %.2f 秒") % [game.charge_time(118), preview.charge_time(118)])
	preview.free()
	return lines


func draw_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.025, 0.038, 0.065, 0.84))
	if game.phase in [Game.Phase.LEVEL, Game.Phase.REWARD]:
		var reward := game.phase == Game.Phase.REWARD
		text(Vector2(320, 92), tr("首领奖励") if reward else tr("升级 · 选择道具"), 24, GOLD if reward else PAPER, true)
		var detail := tr("第 %d 层已清除") % game.stage if reward else tr("第 %d 层　·　回复 %d HP") % [game.stage, Game.LEVEL_HEAL]
		if reward and game.choices.is_empty(): detail = tr("可领取的传说道具已领完，跳过以继续")
		text(Vector2(320, 117), detail, 12, GRAY, true)
		text(Vector2(320, 136), equipment_text(), 11, TEAL, true)
		for index in game.choices.size():
			var rect := game.card_rect(index)
			var id := game.choices[index]
			var data: Array = Game.Items.CARDS[id]
			var rank := Game.Items.tier(id)
			var tint: Color = [PAPER, Color("#8fcaff"), GOLD][rank]
			draw_style_box(selected if rect.has_point(get_viewport().get_mouse_position()) else card, rect)
			draw_line(rect.position + Vector2(9, 6), rect.position + Vector2(189, 6), tint, 2)
			text(rect.position + Vector2(12, 24), "[%d]  %s" % [index + 1, tr(Game.Items.TIERS[rank])], 11, tint)
			var label := Game.Items.type_label(id).rsplit(" · ", true, 1)[-1] as String
			label = "" if label == "取舍" else tr(label)
			var label_width := cjk.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			text(Vector2(rect.end.x - 12 - label_width, rect.position.y + 24), label, 12, TEAL)
			text(rect.position + Vector2(12, 47), tr(data[0]), 18, PAPER)
			var lines := offer_lines(id)
			for line in lines.size():
				var line_width := cjk.get_string_size(str(lines[line]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var font_size := clampi(floori(12.0 * 174.0 / maxf(174.0, line_width)), 8, 12)
				text(rect.position + Vector2(12, 66 + line * 15), fit(str(lines[line]), font_size, 174), font_size, PAPER)
		var hint := Rect2(425, 261, 196, 24)
		text(Vector2(523, 277), tr("命中规则  [按住 Shift]"), 10, TEAL, true)
		if hint.has_point(get_viewport().get_mouse_position()) or Input.is_key_pressed(KEY_SHIFT):
			text(Vector2(320, 311), tr("一次攻击打中同一敌人多次，只在第一下判定命中特效和暴击。"), 11, PAPER, true)
			text(Vector2(320, 330), tr("碎片避开原目标。回程对每个敌人最多打一次。两者都不暴击，也不触发命中特效。"), 11, PAPER, true)
			text(Vector2(320, 349), tr("同一次攻击的同种爆炸、雷链或溅射只伤同一敌人一次。火焰重叠时取最高伤害。"), 11, PAPER, true)
		if reward:
			draw_style_box(card, game.skip_rect())
			text(Vector2(320, 286), tr("跳过奖励  [X]"), 12, PAPER, true)
		return
	var won: bool = game.phase == Game.Phase.VICTORY
	draw_style_box(panel, Rect2(117, 83, 406, 223))
	text(Vector2(320, 132), tr("通关") if won else tr("阵亡"), 29, GOLD if won else PAPER, true)
	var seconds := floori(game.elapsed)
	var minute := floori(seconds / 60.0)
	var summary := tr("存活 %02d:%02d    ·    击退 %d    ·    第 %d 层    ·    道具 %d") % [minute, seconds % 60, game.kills, game.stage, game.owned.size()]
	text(Vector2(320, 201), summary, 13, GRAY, true)
	var button: Rect2 = game.restart_rect()
	var hover := button.has_point(get_viewport().get_mouse_position())
	draw_style_box(selected if hover else card, button)
	text(Vector2(320, 270), tr("再来一局  [R]"), 12, PAPER, true)


func bar(rect: Rect2, value: float, tile: int) -> void:
	if rect.size.y >= 6.0:
		draw_style_box(meter, rect)
	if value <= 0.0:
		return
	var interior := rect.grow(-2.0) if rect.size.y >= 6.0 else rect
	interior.size.x *= clampf(value, 0.0, 1.0)
	var fill := Rect2(small_tile(tile).position + Vector2(6, 4), Vector2(4, 8))
	draw_texture_rect_region(UI_SMALL, interior, fill)


func icon(tile: int, at: Vector2, size: float, tint: Color, rotation := 0.0) -> void:
	sprite_frame(UI_SMALL, small_tile(tile), at, Vector2.ONE * size, tint, rotation)


func small_tile(tile: int) -> Rect2:
	return sheet_frame(tile, 23, Vector2(16, 16))


func sheet_frame(index: int, columns: int, cell: Vector2) -> Rect2:
	return Rect2(Vector2(index % columns, index / columns) * cell, cell)


func animate(texture: Texture2D, cell: Vector2, frames: int, progress: float, at: Vector2, size: Vector2, tint := Color.WHITE, rotation := 0.0) -> void:
	var index := mini(floori(progress * frames), frames - 1)
	var columns := floori(texture.get_width() / cell.x)
	sprite_frame(texture, sheet_frame(index, columns, cell), at, size, tint, rotation)


func sprite_frame(texture: Texture2D, source: Rect2, at: Vector2, size: Vector2, tint := Color.WHITE, rotation := 0.0) -> void:
	draw_set_transform(at, rotation)
	draw_texture_rect_region(texture, Rect2(-size * 0.5, size), source, tint)
	draw_set_transform(Vector2.ZERO)


func sprite(at: Vector2, source: Vector2, size: Vector2, tint: Color, facing := 1.0, zoom := 1.0, sheet: Texture2D = ART) -> void:
	draw_set_transform(at, 0.0, Vector2(facing, 1.0) * zoom)
	draw_texture_rect_region(sheet, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(source, size), tint)
	draw_set_transform(Vector2.ZERO)


func text(at: Vector2, value: String, size: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= cjk.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(cjk, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, Color("#1a2026"))
	draw_string(cjk, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
