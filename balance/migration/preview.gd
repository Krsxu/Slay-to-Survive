extends SceneTree

const Game = preload("res://watch.gd")


func _initialize() -> void:
	call_deferred("preview")


func capture(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func preview() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game := current_scene as Game
	var art = game.get_node("Art")
	game.set_physics_process(false)
	for id in [118,68,245,224,182,618,48,5]: game.grant(id)
	for locale in ["zh", "en"]:
		TranslationServer.set_locale(locale)
		for id: int in [0] + Game.Items.CARDS.keys():
			var size: int = art.card_title_size(art.card_name(id), game.card_rect(0).size.x - 26)
			assert(size > 18, "Card name too small: %s %d" % [locale, id])
			var width: float = art.card_title_font.get_string_size(art.card_name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			assert(width <= game.card_rect(0).size.x - 26, "Card name overflows: %s %d (%s)" % [locale, id, width])
			var effect: String = art.card_effect(id)
			assert(id == 0 or effect == tr(Game.Items.CARDS[id][1]))
			var height: float = art.cjk.get_multiline_string_size(effect, HORIZONTAL_ALIGNMENT_LEFT, 172, 12).y
			assert(height <= 146 - 66 - 8, "Card text overflows: %s %d (%s)" % [locale, id, height])
			height = art.cjk.get_multiline_string_size(effect, HORIZONTAL_ALIGNMENT_LEFT, 436, 12).y
			assert(height <= 35, "Inventory text overflows: %s %d" % [locale, id])
		game.phase = Game.Phase.PLAY
		game.menu_open = true
		game.inv_page = 0
		await capture("/tmp/rogue-inventory-%s.png" % locale)
		game.menu_open = false
		game.phase = Game.Phase.LEVEL
		game.choices.assign([149,579,51])
		await capture("/tmp/rogue-cards-%s.png" % locale)
		game.choose(0)
		await capture("/tmp/rogue-replacement-%s.png" % locale)
		game.pending_weapon = -1
	print("PREVIEW PASSED: all effects fit in both languages")
	quit()
