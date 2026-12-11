extends "res://watch.gd"

var staged_hp := false
var locked_rapid := false
var damage_events: Array = []
var wave_records: Array = []

func make_leader(at: Vector2) -> Foe:
	var foe := super.make_leader(at)
	if staged_hp:
		var scale: float = [1.0, 1.3, 1.6][mini(floor_levels, 2)]
		foe.hp *= scale
		foe.max_hp = foe.hp
	return foe

func weapon_is_charged(id: int) -> bool:
	return true if locked_rapid and id == 118 else super.weapon_is_charged(id)

func tick_blood_burst() -> void:
	if not locked_rapid or not owned.has(330):
		super.tick_blood_burst()
		return
	if burst_timer > 0: return
	fire_beams(damage() * weapon_multiplier(118), 118, burst_directions)
	burst_left -= 1
	burst_timer += 0.6 / 9 * clampf(2.73 / fire_rate(), 0.25, 3.0)
	if burst_left == 0: burst_directions.clear()

func hurt(amount: int) -> void:
	var effective := phase == Phase.PLAY and immunity <= 0 and shield_left <= 0 and unicorn_left <= 0
	var before := hp
	super.hurt(amount)
	if effective:
		damage_events.append([stage,elapsed,amount,before,hp,boss != null])

func tick_spawns(delta: float) -> void:
	var before := foes.size()
	super.tick_spawns(delta)
	if foes.size() > before:
		wave_records.append([stage,elapsed,foes.slice(before),-1.0])

func step(delta: float, direction: Vector2) -> void:
	super.step(delta,direction)
	for wave in wave_records:
		if wave[3] < 0 and wave[2].all(func(foe):return foe.hp <= 0):
			wave[3] = elapsed - wave[1]
