extends SceneTree
const Game = preload("res://watch.gd")
class DrawProbe extends "res://watch_art.gd":
	var draws := 0
	func _draw() -> void:
		draws += 1
		super._draw()

func _initialize() -> void:
	call_deferred("run")

func frame(art: DrawProbe) -> void:
	art._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw

func run() -> void:
	var game := Game.new()
	var art := DrawProbe.new()
	game.add_child(art)
	root.add_child(game)
	game.set_physics_process(false)
	art.set_process(false)
	game.phase = Game.Phase.PLAY
	game.menu_open = true
	await frame(art)
	var before := art.draws
	for i in 5: await frame(art)
	assert(art.draws == before,"unchanged inventory redraws")
	game.grant(51)
	await frame(art)
	assert(art.draws == before+1,"grant must redraw paused inventory")
	for id in Game.Items.CARDS: game.grant(id)
	await frame(art)
	before = art.draws
	game.inv_page = 1
	await frame(art)
	assert(art.draws == before+1,"page must redraw")
	game.dev_jump_to_boss(3)
	await frame(art)
	game.phase = Game.Phase.TITLE
	before = art.draws
	await frame(art)
	await frame(art)
	assert(art.draws == before+2,"title pulse must keep drawing")
	game.phase = Game.Phase.PLAY
	game.menu_open = true
	game.inv_page = 0
	await frame(art)
	root.get_texture().get_image().save_png("/tmp/rogue-performance-inventory.png")
	print("PASS: paused drawing cache, grant, page, boss jump and animated title")
	quit()
