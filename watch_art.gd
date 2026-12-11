extends Node2D

const Game = preload("res://watch.gd")
const KATANA = preload("res://assets/duanyue-katana.png")
const KATANA_SCALE := 0.72
const KATANA_GRIP := Vector2(10,14)
const KATANA_TIP := (Vector2(76,5) - KATANA_GRIP) * KATANA_SCALE
const GUN_ATLAS = preload("res://assets/ranged-weapons.png")
const ART = preload("res://assets/dungeon.png")
const UI_SMALL = preload("res://assets/kenney/ui-small.png")
const UI_LARGE = preload("res://assets/kenney/ui-large.png")
const SPARK = preload("res://assets/pixelfx/impacts-hit-spark.png")
const SHIELD = preload("res://assets/pixelfx/impacts-shield-block.png")
const WARDEN_BURST = preload("res://assets/pixelfx/arcane-mana-burst.png")
const SLAM = preload("res://assets/pixelfx/impacts-ground-slam.png")
const SWORD_ARC = preload("res://assets/sword-arc/sword.png")
const COOKER_SEAL = preload("res://assets/cooker-seal.png")
const VIEW := Vector2(640, 384)
const PAPER := Color("#eef3f0")
const GRAY := Color("#a5b5c8")
const TEAL := Color("#8cf5e2")
const GUARD := Color("#f4d6a1")
const GOLD := Color("#ffc584")
const THRUST_CRIMSON := Color("#d32142")
const CARD_TITLE_SIZE := 24
const TIER_COLORS := [PAPER, Color("#8fcaff"), GOLD]
const RED := Color("#fb846f")
const LASER_HEIGHT := Vector2(0, -8)
const RING_TILE := Rect2(352, 96, 64, 64)
const COURT = preload("res://assets/windcourt.png")
# The last row packs monsters.png and Kenney tile 81 beside the dungeon sprites.
const MOB_ROW := 512
const FOE_SHADOW := Rect2(96, MOB_ROW, 16, 16)

@onready var game := get_parent() as Game
var camera := Vector2.ZERO
var last_draw_state: Array = []
var cjk := SystemFont.new()
var card_title_font := FontVariation.new()
var panel := StyleBoxTexture.new()
var card := StyleBoxTexture.new()
var selected := StyleBoxTexture.new()
var meter := StyleBoxTexture.new()


func _ready() -> void:
	cjk.font_names = PackedStringArray(["Hiragino Sans GB", "Heiti SC", "PingFang SC", "Microsoft YaHei"])
	card_title_font.base_font = cjk
	card_title_font.variation_embolden = 1.2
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
			game.kills, game.owned.size(), game.rage, game.hit_count, game.boss, game.boss_death_time,
			game.choices.duplicate(), game.pending_weapon, get_viewport().get_mouse_position(), get_viewport_rect().size]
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
	if game.dying_boss != null:
		var focus := smoothstep(0.0, Game.FINAL_HIT_TIME, game.boss_death_time)
		var boss_center := game.dying_boss.pos + Vector2(0, -48)
		camera = camera.lerp(boss_center - VIEW * 0.5, focus).round()
	draw_floor()
	if game.owned.has(331):
		var frame := floori(game.elapsed * 10.0) % 32
		var cell := Vector2(130, 130) # The 64 px ring has a 1 px margin.
		var tint := Color(Color.WHITE, lerpf(0.57, 1.0, game.cooker_glow))
		sprite_frame(COOKER_SEAL, sheet_frame(frame, 8, cell), game.player - camera, cell * (Game.COOKER_RADIUS / 64.0), tint)
	for zone in game.hazards:
		var pos: Vector2 = zone.pos - camera
		match zone.kind:
			"ring":
				pos += LASER_HEIGHT
				var blend := clampf((float(zone.life) - 0.76) / 0.14, 0, 1)
				pos += (Vector2(zone.get("visual_offset", LASER_HEIGHT)) - LASER_HEIGHT) * blend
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
	if game.dying_boss != null:
		draw_warden_death()
	elif game.phase != Game.Phase.PLAY:
		draw_overlay()
	elif game.menu_open:
		draw_hud()
		draw_inventory()
	else:
		draw_hud()


func draw_warden_death() -> void:
	var time := game.boss_death_time
	var focus := smoothstep(0.0, Game.FINAL_HIT_TIME, time)
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.035, 0.025, 0.10, 0.26 * focus))
	var progress := clampf((time - Game.FINAL_HIT_TIME) / Game.WARDEN_BURST_TIME, 0.0, 1.0)
	if progress < 0.35:
		draw_foe(game.dying_boss)
	if time >= Game.FINAL_HIT_TIME:
		var center := game.dying_boss.pos - camera + Vector2(0, -66)
		animate(WARDEN_BURST, Vector2(208, 150), 22, progress, center, Vector2(260, 188))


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
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color("#101922"))
	draw_style_box(panel, Rect2(10, 10, 620, 364))
	text(Vector2(27, 38), tr("状态与道具"), 18, PAPER)

	var labels := ["基础攻击力", "伤害加成", "攻速", "生命", "移速", "暴击率", "暴击伤害", "全能吸血"]
	var bonus := roundi(game.damage_bonus() * 100)
	var values := [
		String.num(game.base_damage(), 2), "%+d%%" % bonus if bonus else "0%",
		String.num(game.fire_rate(), 2), "%d / %d" % [game.hp, game.max_hp],
		"%.1f" % game.move_speed_ratio(), "%.0f%%" % (100 * game.crit_chance()),
		"%.0f%%" % (100 * Game.CRIT_MULTIPLIER), "0%"
	]
	for index in labels.size():
		var at := Vector2(28 + (index % 4) * 149, 59 + (index / 4) * 42)
		text(at, tr(labels[index]), 11, GRAY)
		text(at + Vector2(0, 21), values[index], 17, PAPER)

	var ids := game.owned.keys()
	const PER_PAGE := 5
	var pages := maxi(1, ceili(float(ids.size()) / PER_PAGE))
	game.inv_page = clampi(game.inv_page, 0, pages - 1)
	draw_line(Vector2(27, 136), Vector2(613, 136), Color(GRAY, 0.4))
	text(Vector2(28, 157), tr("已选升级"), 14, PAPER)
	if pages > 1:
		text(Vector2(574, 157), "%d / %d" % [game.inv_page + 1, pages], 11, GRAY)
	if ids.is_empty():
		text(Vector2(28, 189), tr("尚未选择升级"), 12, GRAY)
	var start := game.inv_page * PER_PAGE
	for row in mini(PER_PAGE, ids.size() - start):
		var id: int = ids[start + row]
		var y := 180 + row * 35
		text(Vector2(28, y), card_name(id), 13, TIER_COLORS[Game.Items.tier(id)])
		draw_multiline_string(cjk, Vector2(176, y), card_effect(id), HORIZONTAL_ALIGNMENT_LEFT, 436, 12, -1, PAPER)
	text(Vector2(28, 360), tr("Q / E 翻页　·　TAB 或 ESC 关闭") if pages > 1 else tr("Tab / Esc 关闭"), 11, GRAY)


func card_name(id: int) -> String:
	return tr("手枪") if id == 0 else tr(Game.Items.CARDS[id][0])


func card_effect(id: int) -> String:
	return tr("自动向附近的敌人射击。") if id == 0 else tr(Game.Items.CARDS[id][1])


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
	match foe.kind:
		Game.Kind.SLIME:
			source = Vector2((frame % 2) * 16, MOB_ROW)
			tint = Color("#bff0a8")
		Game.Kind.IMP:
			source = Vector2((2 + frame % 2) * 16, MOB_ROW)
			tint = Color("#ffb4a2")
		Game.Kind.EYE:
			source = Vector2((4 + frame % 2) * 16, MOB_ROW)
			tint = Color("#d8ecff")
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
	var shadow_size := Vector2.ONE * foe.body * (1.5 if foe.kind == Game.Kind.BOSS else 2.3)
	var collapse := 0.0
	if foe == game.dying_boss:
		collapse = smoothstep(Game.FINAL_HIT_TIME, Game.FINAL_HIT_TIME + Game.WARDEN_BURST_TIME * 0.35, game.boss_death_time)
		shadow_size *= 1.0 - collapse
		tint = PAPER.lerp(Color("#c4a3ff"), collapse)
		tint.a = 1.0 - collapse
	draw_texture_rect_region(ART, Rect2(at - shadow_size * 0.5, shadow_size), FOE_SHADOW, Color(0.23, 0.23, 0.28, 0.55))
	var facing := -1.0 if foe.aim.x < 0 else 1.0
	var zoom := 0.8 if foe.kind == Game.Kind.MINION else 1.0
	if foe.kind == Game.Kind.BOSS:
		zoom = 3.0 if foe.boss_kind <= 0 else [3.0, 7.0, 6.0][foe.boss_kind - 1]
	sprite(at + Vector2(0, 1 - lift - 48 * collapse), source, size, tint, facing, zoom * (1.0 - collapse))
	if foe == game.dying_boss: return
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
	if foe.cooker_gain_at != INF or foe.cooker_stacks > 0 or foe.cooker_flash_until > game.elapsed:
		var glow := Color("#f6a04f") if foe.cooker_gain_at != INF else Color("#b4805a")
		var pulse := clampf((foe.cooker_flash_until - game.elapsed) / 0.16, 0, 1)
		var ember := at + Vector2(0, 2)
		draw_circle(ember, 2 + mini(5, foe.cooker_stacks) * 0.35 + pulse, Color(glow, 0.55))
		draw_circle(ember, 1.5 + pulse, glow.lerp(PAPER, pulse))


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
	var thrust: Game.Effect
	for fx in game.effects:
		if fx.type == &"thrust": thrust = fx
	sprite(feet, Vector2(x + frame * 16, 4), Vector2(16, 28), tint, flip, 1.3)
	if not game.orbit_order.is_empty():
		for index in game.orbit_count():
			var orb := game.orbit_position(index) - camera
			if game.owned.has(57) and game.block_left <= 0.0:
				draw_arc(orb, Game.GUARD_BLOCK_RADIUS, 0, TAU, 24, Color(GUARD, 0.42), 1)
			draw_circle(orb, 6, GOLD)
			draw_circle(orb, 3, PAPER)
	for id: int in game.weapon_cooldowns:
		if Game.ORBIT_POWER.has(id): continue
		var hand := at + game.hand_offset(id)
		if Game.GUN_SPRITES.has(id):
			draw_gun(hand, id)
		elif id == 114 and thrust != null:
			draw_stab_pose(at, hand, thrust)
		else:
			if id == 114:
				katana(hand, game.aim.angle() - signf(game.aim.x) * 0.25)
			elif id == 579:
				draw_set_transform(hand, game.aim.angle())
				draw_line(Vector2(0,1), Vector2(19,1), PAPER,3)
				draw_line(Vector2(5,-3), Vector2(5,4), GOLD,2)
			draw_set_transform(Vector2.ZERO)
			draw_circle(hand, 2, Color("#efba91"))


func draw_gun(mount: Vector2, id: int) -> void:
	var dir := game.gun_dir(id)
	var recoil := game.gun_recoil(id)
	var sprite_info: Vector2i = Game.GUN_SPRITES[id]
	var grip := mount - dir * recoil
	# Keep sights on top and grips underneath when aiming left.
	var mirror := -1.0 if dir.x < 0 else 1.0
	draw_set_transform(grip, dir.angle(), Vector2(1, mirror))
	draw_texture_rect_region(GUN_ATLAS, Rect2(-8, -10, 40, 24), Rect2(sprite_info.x * 40, 0, 40, 24))
	if recoil > 0.02:
		var tip := Vector2(sprite_info.y, 0)
		var color := RED if id == 118 else GOLD if id in [0, 69, 149, 395] else TEAL
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -2), tip + Vector2(3 * recoil, 0),
			tip + Vector2(0, 2)]), Color(color, recoil / 2.5))
	draw_set_transform(Vector2.ZERO)
	draw_circle(grip + Vector2.DOWN * 2, 2.2, Color("#efba91"))
	if game.weapon_is_charged(id) and (id != 118 or game.burst_left == 0):
		var charge: float = 1.0 - game.weapon_cooldowns[id] / game.weapon_interval(id)
		bar(Rect2(mount + Vector2(-10, -12), Vector2(20, 3)), charge, 73)


func limb(a: Vector2,b: Vector2,c: Vector2,shade: Color,width: float) -> void:
	var chain := PackedVector2Array([a.round(),b.round(),c.round()])
	draw_polyline(chain,Color("#262427"),width+2)
	draw_polyline(chain,shade,width)


func draw_stab_pose(at: Vector2, hand: Vector2, fx: Game.Effect) -> void:
	var dir := fx.vector
	var age := fx.duration - fx.life
	var peak := clampf(age / Game.THRUST_PEAK,0,1)
	var pushed := peak*peak * (1.0-smoothstep(0.077,0.198,age))
	var tucked := 1.0 - peak
	var shoulder:=hand+Vector2(-signf(hand.x-at.x)*3,-4)+dir*(1.4*pushed-1.2*tucked)
	var wrist:=hand+dir*(lerpf(4.0,19.0,pushed)-9.0*tucked)
	var elbow := shoulder.lerp(wrist,.46)+Vector2(0,lerpf(5.0,0.8,pushed))-dir*2*tucked
	limb(shoulder+dir*1.5,elbow,wrist,Color("#648f55"),3.1)
	var pole := dir.angle()
	var cant := -KATANA_TIP.angle()
	var angle := pole+cant
	var tip := wrist + KATANA_TIP.rotated(angle)
	# The light exits the physical tip only when the arm is committed.
	if age >= 0.016 and age < Game.THRUST_DURATION:
		var flash := 1.0-smoothstep(Game.THRUST_PEAK+0.01,Game.THRUST_DURATION,age)
		var fraction := smoothstep(0.016,Game.THRUST_PEAK,age)
		for lane in fx.directions:
			var root := tip if lane == dir else at + lane * 9
			spirit_edge(root, root.lerp(at + lane * Game.THRUST_LENGTH, fraction), flash)
	katana(wrist,angle)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(wrist.round()-Vector2(2,1),Vector2(4,3)),Color("#efba91"))


func katana(hand: Vector2, angle: float) -> void:
	# The steel sprite always has the same grip, tip and scale.
	draw_set_transform(hand,angle)
	draw_texture_rect(KATANA,Rect2(-KATANA_GRIP*KATANA_SCALE,KATANA.get_size()*KATANA_SCALE),false)


func spirit_edge(start: Vector2, end: Vector2, fade: float) -> void:
	var axis := end-start
	var len := axis.length()
	if len < 3.0 or fade < 0.01: return
	var red := Color("#ff3656",fade)
	var light := Color("#ffb0ad",fade)
	var side := start.direction_to(end).orthogonal()
	var root := start.lerp(end, 0.035)
	draw_colored_polygon(PackedVector2Array([root, start + axis * 0.18 + side * 2.4, end,
		start + axis * 0.44 - side * 1.4]), red)
	draw_line(start + axis * 0.12, end, light, 1.0, true)
	draw_line(start + axis * 0.16 + side * 4, start + axis * 0.67 + side * 2.5, Color(red, 0.48 * fade), 1, true)
	draw_line(start + axis * 0.56 - side * 3, start + axis * 0.89 - side * 1.7, Color("#a21840", 0.65 * fade), 1, true)


func draw_shot(shot: Game.Shot) -> void:
	var at: Vector2 = shot.pos - camera + shot.visual_offset * clampf(1.0-(4.0-shot.life)/0.14,0,1)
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
	if shot.weapon_id == 579:
		draw_set_transform(at, direction.angle(), Vector2.ONE * (Game.WAVE_RADIUS / 9.0))
		var edge := PackedVector2Array([Vector2(-8,-9), Vector2(0,-6), Vector2(4,0), Vector2(0,6), Vector2(-8,9), Vector2(-3,4), Vector2(-1,0), Vector2(-3,-4)])
		draw_colored_polygon(edge, Color("#8de9ff"))
		draw_polyline(PackedVector2Array([Vector2(-5,-7), Vector2(0,-4), Vector2(2,0), Vector2(0,4), Vector2(-5,7)]), PAPER, 1.4, true)
		draw_line(Vector2(-12,-3), Vector2(-4,-2), Color(TEAL,0.45), 1.2, true)
		draw_line(Vector2(-12,3), Vector2(-4,2), Color(TEAL,0.45), 1.2, true)
		draw_set_transform(Vector2.ZERO)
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
			if fx.gun >= 0:
				var shot_dir := fx.pos.direction_to(fx.vector)
				var latest := fx.emitted == float(game.gun_time.get(fx.gun, -1.0))
				if not latest: return
				if fx.gun == 68:
					at = (game.player - camera).round() + game.muzzle_offset(68, game.gun_dir(68))
				elif fx.duration - fx.life < 0.068:
					at = game.player - camera + game.muzzle_offset(fx.gun, shot_dir)
				else:
					at = fx.muzzle - camera
				if (end - at).dot(shot_dir) <= 0: return
			var tint := Color("#ff4a66") if fx.type == &"blood" else Color("#47dff8")
			var fade := 1.0 - progress * progress
			var width := fx.radius * lerpf(2.2, 0.8, progress)
			draw_line(at, end, Color(tint, 0.12 * fade), width * 3.2, true)
			draw_line(at, end, Color(tint, 0.4 * fade), width * 1.65, true)
			draw_line(at, end, Color(tint, fade), width, true)
			draw_line(at, end, Color(PAPER, fade), maxf(1.0, width * 0.32), true)
			draw_circle(at, width * (0.42 if fx.gun>=0 else 0.85), Color(tint, fade))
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
		&"orbit_hit":
			draw_arc(at, fx.radius, fx.vector.angle() - 1.2, fx.vector.angle() + 1.2, 8, Color(GOLD, 1.0 - progress), 1.5)
			var tip := at + fx.vector * (fx.radius + 5 * progress)
			draw_line(tip - fx.vector * 4, tip, Color(GOLD, 1.0 - progress), 1.5)
		&"thrust_hit":
			var fade := 1.0 - progress
			var axis := fx.vector.rotated(-1.05)
			var width := fx.radius * fade
			draw_line(at - axis * width, at + axis * width, Color("#ff9a9e", fade), 1.6, true)
			draw_line(at - fx.vector * width * 0.5, at + fx.vector * width * 0.5, Color(THRUST_CRIMSON, fade), 1, true)
		&"sword_arc":
			var angle := fx.vector.angle()
			var origin := (Game.SWORD_CELL * 0.5 - Game.SWORD_PIVOT) * Game.SWORD_SCALE
			# Start on the full cut because melee damage lands on release.
			animate(SWORD_ARC, Game.SWORD_CELL, 9, lerpf(3.0 / 9.0, 1.0, progress),
				at + origin.rotated(angle), Game.SWORD_CELL * Game.SWORD_SCALE, Color.WHITE, angle)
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
		names.append(card_name(id))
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


func card_title_size(title: String, available_width: float) -> int:
	var size := CARD_TITLE_SIZE
	while card_title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > available_width and size > 1:
		size -= 1
	return size


func draw_choice_card(rect: Rect2, id: int) -> void:
	var hover := rect.has_point(get_viewport().get_mouse_position())
	var tint: Color = PAPER if id == 0 else TIER_COLORS[Game.Items.tier(id)]
	draw_rect(rect, Color("#263444") if hover else Color("#18232f"))
	draw_rect(rect, tint, false, 2)
	var at := rect.position + Vector2(13, 31)
	var title := card_name(id)
	var size := card_title_size(title, rect.size.x - 26)
	draw_string(card_title_font, at + Vector2(0, 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
	text(at + Vector2(0, 22), tr("武器" if id == 0 else Game.Items.type_label(id)), 11, GRAY)
	draw_multiline_string(cjk, at + Vector2(0, 50), card_effect(id), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 26, 12, -1, PAPER)


func draw_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.025, 0.038, 0.065, 0.84))
	if game.phase in [Game.Phase.LEVEL, Game.Phase.REWARD]:
		var reward := game.phase == Game.Phase.REWARD
		var swapping := game.pending_weapon != -1
		var heading := tr("首领奖励") if reward else tr("升级")
		var detail := tr("第 %d 层已清除") % game.stage if reward else tr("第 %d 层　·　回复 %d HP") % [game.stage, Game.LEVEL_HEAL]
		if swapping:
			heading = tr("选择要换下的武器")
			detail = tr("装上%s") % card_name(game.pending_weapon)
		elif reward and game.choices.is_empty():
			detail = tr("可领取的传说道具已领完，跳过以继续")
		text(Vector2(320, 76), heading, 24, PAPER, true)
		text(Vector2(320, 103), detail, 13, GRAY, true)
		var shown := game.displayed_choices()
		for index in shown.size():
			draw_choice_card(game.card_rect(index), shown[index])
		if swapping or reward:
			var button := game.skip_rect()
			draw_style_box(selected if button.has_point(get_viewport().get_mouse_position()) else card, button)
			text(button.get_center() + Vector2(0, 5), tr("返回  [Esc]") if swapping else tr("跳过奖励  [X]"), 12, PAPER, true)
		return
	var won: bool = game.phase == Game.Phase.VICTORY
	draw_style_box(panel, Rect2(117, 83, 406, 223))
	text(Vector2(320, 132), tr("通关") if won else tr("阵亡"), 29, GOLD if won else PAPER, true)
	var seconds := floori(game.elapsed)
	var minute := floori(seconds / 60.0)
	var summary: String
	if won:
		summary = tr("存活 %02d:%02d    ·    击退 %d") % [minute, seconds % 60, game.kills]
	else:
		summary = tr("存活 %02d:%02d    ·    击退 %d    ·    第 %d 层    ·    道具 %d") % [minute, seconds % 60, game.kills, game.stage, game.owned.size()]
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


func sprite(at: Vector2, source: Vector2, size: Vector2, tint: Color, facing := 1.0, zoom := 1.0) -> void:
	var scaled := size * zoom
	# A negative width mirrors the sprite without changing the canvas transform.
	var dest := Rect2(at - Vector2(scaled.x * 0.5, scaled.y), Vector2(scaled.x * facing, scaled.y))
	draw_texture_rect_region(ART, dest, Rect2(source, size), tint)


func text(at: Vector2, value: String, size: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= cjk.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(cjk, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, Color("#1a2026"))
	draw_string(cjk, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
