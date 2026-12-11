extends "res://balance/trial/game.gd"

# Keep combat statuses ticking, but hold targets still and disable their attacks.
func tick_foes(delta: float) -> void:
	for foe: Foe in foes:
		if foe.poison > 0:
			hit(foe, 1.5 * minf(delta, foe.poison))
			foe.poison = maxf(0, foe.poison - delta)
		foe.marked = maxf(0, foe.marked - delta)
		foe.frozen = maxf(0, foe.frozen - delta)
		foe.slow = maxf(0, foe.slow - delta)
		foe.charm = maxf(0, foe.charm - delta)
		foe.fear = maxf(0, foe.fear - delta)
		foe.confusion = maxf(0, foe.confusion - delta)
