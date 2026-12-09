extends SceneTree
const Game = preload("res://watch.gd")

func _initialize() -> void:
	call_deferred("preview")

func preview() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game := current_scene as Game
	game.set_physics_process(false)
	for id in [118,68,330,245,104,150,182,618,48,5,1]: game.grant(id)
	game.phase = Game.Phase.PLAY
	game.menu_open = true
	var art = game.get_node("Art")
	for id in Game.Items.CARDS:
		for line in Game.Items.CARDS[id].slice(1):
			assert(art.cjk.get_string_size(str(line),HORIZONTAL_ALIGNMENT_LEFT,-1,8).x <= 174, "Card text truncates: %d" % id)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/rogue-damage-inventory.png")
	game.menu_open = false
	game.phase = Game.Phase.LEVEL
	game.choices.assign([330,104,150])
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/rogue-damage-cards.png")
	print("PREVIEW PASSED")
	quit()
