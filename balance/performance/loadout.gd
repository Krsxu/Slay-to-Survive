extends RefCounted

const Game = preload("res://watch.gd")

# Cards are listed in build order. One weapon keeps the pistol, two replace it.
static func equip(game: Game, cards: Array) -> bool:
	var weapons := cards.filter(func(id): return Game.Items.WEAPONS.has(id))
	if weapons.size() > Game.Items.WEAPON_LIMIT:
		return false
	if weapons.size() < Game.Items.WEAPON_LIMIT:
		weapons.push_front(0)
	if weapons.size() == 2:
		game.grant(weapons[1])
	if weapons[0] != 0:
		game.phase = Game.Phase.LEVEL
		game.claim_card(weapons[0])
		game.replace_weapon(0)
	if game.weapon_cooldowns.keys() != weapons:
		return false
	for id in cards:
		if id in weapons: continue
		if not game.can_grant(id): return false
		game.grant(id)
	return true
