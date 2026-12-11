extends AudioStreamPlayer

const Game = preload("res://watch.gd")
const ENTER_RATIO := 1.0 / 3.0
const EXIT_RATIO := 0.40

var low_health := false
@onready var game := get_parent() as Game


func _ready() -> void:
	for extension in ["ogg", "mp3", "wav"]:
		var path := "res://assets/rain_love." + str(extension)
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	set_physics_process(stream != null)


func _physics_process(_delta: float) -> void:
	if game.phase in [Game.Phase.BOSS_DEATH, Game.Phase.VICTORY]:
		if low_health and not playing: play()
		return
	var in_run := game.phase in [Game.Phase.PLAY, Game.Phase.LEVEL, Game.Phase.REWARD]
	var ratio := float(game.hp) / game.max_hp
	if not in_run or game.hp <= 0 or ratio >= EXIT_RATIO:
		low_health = false
	elif ratio <= ENTER_RATIO:
		low_health = true

	if not low_health:
		if playing or stream_paused: stop()
	elif game.menu_open or game.phase != Game.Phase.PLAY:
		if playing and not stream_paused: stream_paused = true
	else:
		if stream_paused: stream_paused = false
		if not playing:
			play()
