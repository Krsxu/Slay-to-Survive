extends SceneTree
const Game = preload("res://watch.gd")

func _initialize() -> void:
	call_deferred("preview")

func preview() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game := current_scene as Game
	game.set_physics_process(false)
	for id in [118,68,245,224,182,618,48,5]: game.grant(id)
	game.phase = Game.Phase.PLAY
	game.menu_open = true
	var art = game.get_node("Art")
	for id in Game.Items.CARDS:
		for line in Game.Items.CARDS[id].slice(1):
			assert(art.cjk.get_string_size(str(line),HORIZONTAL_ALIGNMENT_LEFT,-1,8).x <= 174)
		if game.owned.has(id): continue
		for line in art.offer_lines(id):
			assert(art.cjk.get_string_size(str(line),HORIZONTAL_ALIGNMENT_LEFT,-1,8).x <= 174, "Card text truncates: %d" % id)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/rogue-damage-inventory.png")
	game.menu_open = false
	game.phase = Game.Phase.LEVEL
	game.choices.assign([330,104,2])
	assert(art.offer_lines(2)[0] == "手枪每次 2 → 4 发")
	assert(art.offer_lines(330)[1] == "通用增伤 +60% → +10%")
	assert(art.offer_lines(104)[0] == "半伤碎片 3 → 4 枚")
	assert(art.offer_lines(330).size() == 3)
	assert(not game.owned.has(330) and game.owned.size() == 8)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/rogue-damage-cards.png")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/rogue-card-rules.png")
	print("PREVIEW PASSED")
	quit()
