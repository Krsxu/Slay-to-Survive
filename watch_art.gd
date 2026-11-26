extends Node2D

const Game = preload("res://watch.gd")
const ART = preload("res://assets/dungeon.png")
const UI_SMALL = preload("res://assets/kenney/ui-small.png")
const UI_LARGE = preload("res://assets/kenney/ui-large.png")
const TORNADO = preload("res://assets/pixor/tornado-selout-48.png")
const SLASH = preload("res://assets/pixelfx/melee-sword-slash.png")
const DOUBLE_SLASH = preload("res://assets/pixelfx/melee-double-slash.png")
const SPIN = preload("res://assets/pixelfx/melee-spin-slash.png")
const SPARK = preload("res://assets/pixelfx/impacts-hit-spark.png")
const SHIELD = preload("res://assets/pixelfx/impacts-shield-block.png")
const SLAM = preload("res://assets/pixelfx/impacts-ground-slam.png")
const GEM = preload("res://assets/pixelfx/pickups-gem-spin.png")
const BURST = preload("res://assets/pixelfx/arcane-mana-burst.png")
const VIEW := Vector2(640, 384)
const PAPER := Color("#eef3f0")
const GRAY := Color("#a5b5c8")
const TEAL := Color("#8cf5e2")
const GOLD := Color("#ffc584")
const RED := Color("#fb846f")
const RING_TILE := Rect2(352, 96, 64, 64)
const UPGRADE_ICONS := [8, 16, 54, 78, 76, 55]
const FLOOR := [
	Vector2(16, 64), Vector2(32, 64), Vector2(48, 64), Vector2(16, 80),
	Vector2(32, 80), Vector2(48, 80), Vector2(16, 96), Vector2(32, 96),
]

@onready var game := get_parent() as Game
var camera := Vector2.ZERO
var cjk := SystemFont.new()
var panel := StyleBoxTexture.new()
var card := StyleBoxTexture.new()
var selected := StyleBoxTexture.new()
var meter := StyleBoxTexture.new()


func _ready() -> void:
	cjk.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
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
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	camera = (game.player - Game.HERO_SCREEN).round()
	draw_floor()
	for gem in game.gems:
		draw_gem(gem)
	for fx in game.effects:
		if fx.type in [&"trail", &"dash_flash", &"blast"]:
			draw_effect(fx)
	if game.boss_windup > 0.0:
		var at: Vector2 = game.boss_mark - camera
		sprite_frame(UI_LARGE, RING_TILE, at, Vector2(108, 108), RED)
		var radius := lerpf(9.0, 99.0, 1.0 - game.boss_windup / 0.9)
		sprite_frame(UI_LARGE, RING_TILE, at, Vector2.ONE * radius, Color(GOLD, 0.48))
	for foe in game.foes:
		draw_foe(foe)
	draw_hero()
	for shot in game.shots:
		draw_shot(shot)
	for fx in game.effects:
		if fx.type not in [&"trail", &"dash_flash", &"blast"]:
			draw_effect(fx)
	if game.boss != null and not Rect2(13, 70, 614, 263).has_point(game.boss.pos - camera):
		var direction := game.player.direction_to(game.boss.pos)
		var distance := minf(296.0 / maxf(absf(direction.x), 0.001), 120.0 / maxf(absf(direction.y), 0.001))
		icon(8, Game.HERO_SCREEN + direction * distance, 21.0, GOLD, direction.angle() + PI / 2.0)
	if game.elapsed == 0.0:
		text(Game.HERO_SCREEN + Vector2(0, 33), "移动后怪潮开始", 12, PAPER, true)
	draw_hud()
	if game.phase != Game.Phase.PLAY:
		draw_overlay()


func draw_floor() -> void:
	var origin := Vector2i((camera / 16).floor())
	for row in 25:
		for col in 41:
			var cell := origin + Vector2i(col, row)
			var noise := posmod(cell.x * 47 + cell.y * 23 + cell.x * cell.y * 11, 83)
			var source: Vector2 = FLOOR[0 if noise > 25 else noise % FLOOR.size()]
			var at := Vector2(cell) * 16 - camera
			var tint := Color("#788199") if noise % 6 != 0 else Color("#8992a8")
			draw_texture_rect_region(ART, Rect2(at, Vector2(16, 16)), Rect2(source, Vector2(16, 16)), tint)
			if posmod(cell.x, 16) == 0 and posmod(cell.y, 11) == 0:
				sprite(at + Vector2(8, 12), Vector2(288, 432), Vector2(16, 16), Color("#63748b"))


func draw_gem(gem: Game.Gem) -> void:
	var at: Vector2 = (gem.pos - camera).round()
	if not Rect2(Vector2.ZERO, VIEW).grow(8.0).has_point(at):
		return
	var size := 29.0 if gem.value == 1 else 37.0
	var frame := posmod(floori(game.elapsed * 13.0 + gem.pos.x), 29)
	sprite_frame(GEM, sheet_frame(frame, 6, Vector2(64, 64)), at - Vector2(0, 4), Vector2.ONE * size)


func draw_foe(foe: Game.Foe) -> void:
	var at: Vector2 = (foe.pos - camera).round()
	if not Rect2(Vector2.ZERO, VIEW).grow(42.0).has_point(at):
		return
	var frame := floori(game.elapsed * (8.0 if foe.kind == Game.Kind.BOSS else 10.0) + foe.speed) % 4
	var size := Vector2(16, 16)
	var source := Vector2(432 + frame * 16, 88)
	var tint := Color("#afbed8")
	match foe.kind:
		Game.Kind.ARCHER:
			source = Vector2(432 + frame * 16, 40)
			tint = Color("#f5cb97") if foe.skill > 0.36 else RED
		Game.Kind.ELITE:
			size = Vector2(16, 23)
			source = Vector2(432 + frame * 16, 273)
			tint = Color("#dbb7fa")
		Game.Kind.BOSS:
			size = Vector2(32, 36)
			source = Vector2(144 + frame * 32, 428)
			tint = GOLD
	if foe.flash > 0.0:
		tint = PAPER
	var lift := 0.0
	icon(81, at, foe.body * 2.3, Color(0.23, 0.23, 0.28, 0.55))
	if foe.lift > 0.0:
		lift = 10.0 + sin(game.elapsed * 11.0 + foe.pos.x) * 2.0
		sprite_frame(UI_LARGE, RING_TILE, at, Vector2(foe.body + 5, foe.body + 4) * 2.0, TEAL)
	var facing := -1.0 if foe.aim.x < 0 else 1.0
	sprite(at + Vector2(0, 1 - lift), source, size, tint, facing)
	if foe.kind == Game.Kind.ARCHER:
		sprite(at + Vector2(6 * facing, -lift), Vector2(289, 195), Vector2(14, 26), tint, facing, 0.55)
	if foe.kind == Game.Kind.ELITE:
		bar(Rect2(at + Vector2(-9, -26 - lift), Vector2(18, 4)), float(foe.hp) / foe.max_hp, 73)


func draw_hero() -> void:
	var at: Vector2 = (game.player - camera).round()
	icon(81, at, 20.0, Color(0.23, 0.23, 0.28, 0.64))
	var tint := Color("#c8fded")
	if game.immunity > 0.0 and floori(game.elapsed * 22.0) % 2 == 0:
		tint = RED
	var frame := floori(game.elapsed * (12.0 if game.moving else 5.0)) % 4
	var x := 192 if game.moving else 128
	var flip := -1.0 if game.facing.x < 0.0 else 1.0
	var airborne := 13.0 if game.ultimate_left > 0.0 else 0.0
	sprite(at + Vector2(0, 2 - airborne), Vector2(x + frame * 16, 4), Vector2(16, 28), tint, flip, 1.3)
	if game.shield_charge >= Game.SHIELD_DISTANCE:
		sprite_frame(UI_LARGE, RING_TILE, at - Vector2(0, 9), Vector2(40, 40), Color(TEAL, 0.67))
	for index in 2:
		var fill := TEAL if game.wind_stacks > index else Color("#535c70")
		icon(53, at + Vector2(-5 + index * 10, 11), 12.0, fill)


func draw_shot(shot: Game.Shot) -> void:
	var at: Vector2 = shot.pos - camera
	var direction := shot.vel.normalized()
	if not shot.wind:
		sprite_frame(ART, Rect2(324, 202, 7, 21), at, Vector2(7, 18), GOLD, direction.angle() + PI / 2.0)
		return
	var frame := floori((1.4 - shot.life) * 14.0) % 6
	var side := posmod(roundi((PI / 2.0 - direction.angle()) / (PI / 4.0)), 8)
	var size := 73.0 * game.reach / 72.0
	sprite_frame(TORNADO, Rect2(frame * 48, side * 48, 48, 48), at - Vector2(0, size * 0.24), Vector2.ONE * size, Color("#c2ffef"))


func draw_effect(fx: Game.Effect) -> void:
	var at := fx.pos - camera
	var progress := 1.0 - fx.life / fx.duration
	match fx.type:
		&"slash", &"gust":
			var angle := fx.vector.angle()
			var offset := fx.vector * fx.radius * 0.54
			var size := Vector2(136, 104) * fx.radius / 67.0
			animate(SLASH, Vector2(136, 104), 10, progress, at + offset, size, Color.WHITE, angle)
		&"ring":
			animate(SPIN, Vector2(208, 104), 11, progress, at, Vector2(3.15, 3.2) * fx.radius)
		&"blast":
			animate(SLAM, Vector2(288, 208), 39, progress * 0.77, at - Vector2(0, 22), Vector2(155, 112), RED)
		&"shield":
			if progress < 0.65:
				animate(SHIELD, Vector2(148, 104), 14, progress / 0.65, at - Vector2(0, 10), Vector2(88, 62))
			text(at - Vector2(0, 36 + progress * 11.0), "护盾挡伤", 11, Color(TEAL, 1.0 - progress * 0.75), true)
		&"hurt", &"fall":
			var tint := RED if fx.type == &"hurt" else Color("#dde3fa")
			animate(SPARK, Vector2(136, 80), 7, progress, at, Vector2(59, 35), tint)
		&"trail":
			var end := fx.vector - camera
			var frame := floori(game.elapsed * 14.0) % 4
			var x := 192 + frame * 16
			var facing := -1.0 if end.x < at.x else 1.0
			sprite(at + Vector2(0, 2), Vector2(x, 4), Vector2(16, 28), Color(TEAL, 0.48 * (1.0 - progress)), facing, 1.3)
		&"dash_flash":
			animate(BURST, Vector2(208, 150), 23, progress, at - Vector2(0, 10), Vector2(100, 72))
		&"ultimate":
			animate(SPIN, Vector2(208, 104), 11, progress, at, Vector2(3.15, 3.2) * fx.radius)
			for index in 3:
				var t := progress * 1.45 - index * 0.2
				if t >= 0.0 and t < 1.0:
					animate(DOUBLE_SLASH, Vector2(164, 108), 11, t, at, Vector2(3.15, 2.25) * fx.radius, Color("#c4edff"), index * TAU / 3.0)
			text(at + Vector2(0, -36), "断空", 21, TEAL, true)
		&"boss_arrives":
			draw_style_box(panel, Rect2(219, 76, 202, 38))
			text(Vector2(320, 101), "首领  ·  裂脊守卫", 16, GOLD, true)


func draw_hud() -> void:
	draw_style_box(panel, Rect2(3, 2, 634, 57))
	text(Vector2(16, 34), "长风", 26, PAPER)
	text(Vector2(78, 33), "GALEBOUND", 10, TEAL)
	text(Vector2(181, 22), "生命  %d / %d" % [game.hp, game.max_hp], 11, PAPER)
	bar(Rect2(181, 31, 104, 8), float(game.hp) / game.max_hp, 71)
	text(Vector2(311, 22), "护盾就绪" if game.shield_charge >= Game.SHIELD_DISTANCE else "行走蓄盾", 11, PAPER)
	bar(Rect2(311, 31, 89, 8), game.shield_charge / Game.SHIELD_DISTANCE, 75)
	text(Vector2(423, 22), "击退  %d" % game.kills, 11, PAPER)
	text(Vector2(423, 39), "等级  %d" % game.level, 11, GRAY)
	var time_left := maxi(0, ceili(Game.RUN_LENGTH - game.elapsed))
	var clock := "击败首领" if game.boss != null else "首领 %02d:%02d" % [floori(time_left / 60.0), time_left % 60]
	text(Vector2(524, 23), clock, 11, GOLD)
	if game.boss != null:
		bar(Rect2(524, 31, 95, 8), float(game.boss.hp) / game.boss.max_hp, 71)
	else:
		bar(Rect2(524, 31, 95, 8), game.elapsed / Game.RUN_LENGTH, 73)
	draw_style_box(panel, Rect2(3, 340, 634, 42))
	bar(Rect2(16, 348, 608, 7), float(game.xp) / game.xp_target(), 73)
	text(Vector2(16, 370), "WASD / 方向键 移动     空格 突进", 11, GRAY)
	var wind := "满风  ·  空格接环风" if game.wind_stacks == 2 else "攒风  %d / 2" % game.wind_stacks
	text(Vector2(262, 370), wind, 11, TEAL if game.wind_stacks == 2 else PAPER)
	var dash := "突进就绪" if game.dash_cooldown <= 0.0 else "突进  %.1f s" % game.dash_cooldown
	text(Vector2(434, 370), dash, 11, GOLD if game.dash_cooldown <= 0.0 else GRAY)
	text(Vector2(548, 370), "断空  %d 次" % game.ultimates, 11, GRAY)


func draw_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.025, 0.038, 0.065, 0.84))
	if game.phase == Game.Phase.LEVEL:
		text(Vector2(320, 121), "选择一道强化", 24, PAPER, true)
		text(Vector2(320, 141), "点击或按 1 / 2 / 3 选择    ·    升级回复 10 HP", 11, GRAY, true)
		for index in game.choices.size():
			var rect: Rect2 = game.card_rect(index)
			var hover := rect.has_point(get_viewport().get_mouse_position())
			var upgrade: Array = Game.UPGRADES[game.choices[index]]
			draw_style_box(selected if hover else card, rect)
			icon(UPGRADE_ICONS[game.choices[index]], rect.position + Vector2(127, 31), 20.0, GOLD)
			text(rect.position + Vector2(12, 22), "0%d" % (index + 1), 10, TEAL)
			text(rect.position + Vector2(12, 49), upgrade[0], 19, PAPER)
			text(rect.position + Vector2(12, 73), upgrade[1], 10, GRAY)
		return
	var won: bool = game.phase == Game.Phase.VICTORY
	draw_style_box(panel, Rect2(117, 83, 406, 223))
	text(Vector2(320, 132), "首领已倒下" if won else "倒在怪潮中", 29, GOLD if won else PAPER, true)
	var seconds := floori(game.elapsed)
	var minute := floori(seconds / 60.0)
	var summary := "存活 %02d:%02d    ·    击退 %d    ·    等级 %d    ·    断空 %d" % [minute, seconds % 60, game.kills, game.level, game.ultimates]
	text(Vector2(320, 201), summary, 13, GRAY, true)
	var button: Rect2 = game.restart_rect()
	var hover := button.has_point(get_viewport().get_mouse_position())
	draw_style_box(selected if hover else card, button)
	text(Vector2(320, 270), "再来一局  [R]", 12, PAPER, true)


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
	draw_set_transform(at, 0.0, Vector2(facing, 1.0) * zoom)
	draw_texture_rect_region(ART, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(source, size), tint)
	draw_set_transform(Vector2.ZERO)


func text(at: Vector2, value: String, size: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= cjk.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string(cjk, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
