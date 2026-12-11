# Slay to Survive

A top-down survival game. Your weapons fire automatically. Dodge enemies, dash through crowds, and choose an upgrade each time you level up. Defeat the Gatekeeper on the third floor to win.

Open [project.godot](project.godot) in Godot 4 and press **F5** to play.

[Gameplay](#gameplay) · [Enemies](#enemies) · [Bosses](#bosses) · [Weapons](#weapons) · [Upgrades](#upgrades)

## Controls

- Move with **WASD** or the **arrow keys**. Press **Space** to dash.
- Press **1**, **2**, or **3**, or click a card to choose an upgrade.
- Press **Tab** to view your stats and upgrades, or **F2** to open the developer panel.
- Press **R** on the results screen to play again.

## Gameplay

You start with a pistol and 100 HP. Dashing makes you briefly invulnerable.

Defeating enemies earns experience. When you level up, combat pauses. Choose one of three cards and recover 17 HP. Cards grant weapons or upgrades. Their color shows their rarity.

You can carry two weapons, and each attacks independently. New weapons can still appear when both slots are full. Pick one to replace either weapon, including your starting pistol.

## Enemies

You start with three melee enemies on the field. Until your first upgrade, one more arrives per wave. After that, squads approach from different directions. A full wave brings 6 enemies on the first floor, 15 on the second, and 20 on the third. Regular spawns stop when 135 enemies are on the field.

| Enemy | Floor 1 HP | Floor 2 HP | Floor 3 HP | Behavior |
| --- | ---: | ---: | ---: | --- |
| Melee fighter | 10 | 30 | 60 | Chases you and deals damage on contact. |
| Archer | 10 | 30 | 60 | Fires arrows from a distance and backs away when you approach. |
| Elite | 40 | 120 | 240 | Chases you and deals heavy contact damage. |
| Escort | 4 | 12 | 24 | Enters alongside a squad leader and approaches from the flanks. |
| Slime | 10 | 30 | 60 | Splits into up to two small slimes on death. Killing it while frozen prevents the split. |
| Small slime | 5 | 15 | 30 | Moves 15% faster than your starting walking speed. It cannot split again. |
| Horned imp | — | 24 | 48 | Winds up and charges in a straight line. Its death explosion hits you and nearby enemies. |
| Floating eye | — | — | 30 | Keeps its distance, then fires a laser along its aiming line. |

Each ordinary melee squad leader has a chance to spawn as a special enemy. Slimes replace 20% of these leaders on floor 1 and 12% on floors 2 and 3. Horned imps replace 20% on floor 2 and 15% on floor 3. Floating eyes appear only on floor 3, with a 15% chance.

## Bosses

After your third regular upgrade on each floor, the boss appears and regular waves stop.

| Floor | Boss | HP | Attacks |
| --- | --- | ---: | --- |
| 1 | Stonejaw | 500 | Marks the ground beneath you, leaps onto it, then fires a fan of arrows. |
| 2 | Broodmother | 1,500 | Summons up to three elite escorts at a time. Each has 30 HP and grants no experience. Charges along a marked line, then fires arrows in all directions. |
| 3 | Gatekeeper | 3,500 | Teleports and alternates between a spiral barrage and a laser. |

After either of the first two bosses, take a legendary card or skip the reward. You keep your weapons and upgrades on the next floor, but your experience resets. Defeat the Gatekeeper to win.

## Weapons

| Name | Effect |
| --- | --- |
| Pistol (starting weapon) | Automatically fire at nearby foes. |
| Sunbeam | Fire a piercing laser with a base interval of 0.2s. |
| Power Shot | Charge for a base 0.75s to fire a shot for 3.5× damage. |
| Blast Shot | Charge to fire an explosive round. This weapon gains 40 base attack. |
| Blood Beam | Charge, then release 9 laser pulses in a locked direction. |
| Sun Ring | Charge to release an expanding ring that damages foes at its edge. |
| Windblade | Slash forward and launch a blade wave. |
| Cleave | Thrust forward and pierce foes in a line for 3.25× damage per strike. |
| Orbit Stone | A stone circles close, dealing 6 base contact damage. |
| Binding Orb | Orbits for 4 base contact damage and slows by 50% for 0.8s. Bosses are immune to the slow. |
| Ritual Dagger | A dagger circles the outer orbit, dealing 8 base contact damage. |
| Warden Orb | Your orbitals can block 1 enemy arrow per second in total. |
| Twin Stars | Two orbiting stars strike foes, drawing in or spreading out to reach them. |

## Upgrades

Max HP upgrades also heal you by the amount gained. A percentage increase uses your max HP before the pick and rounds to the nearest whole HP.

| Name | Effect |
| --- | --- |
| Stone Seal | Base attack +1. |
| Wind Charm | Attack speed +0.7. |
| Earthheart | Gain 30% max HP and heal by the same amount. |
| Feathercap | Attack speed +1.7, move speed +0.3, base attack −0.4. |
| Stonecap | Max HP +30%, base attack +1, move speed −0.2. |
| Tallow Jar | Max HP +66, move speed −0.2. |
| Halo Stone | Max HP +30%, base attack +0.2, move speed +0.3, attack speed +0.5. |
| Rich Soil | Damage bonus +30%, max HP +30%, move speed +0.3, attack speed +0.5. |
| Ascendance | Base attack +1, damage bonus +60%, max HP +30%. |
| Downpour | Double attack speed. Reduce damage bonus by 50 percentage points. |
| Sunder | Main attack crit chance +15%. |
| Last Stand | At or below 30% of max HP, damage bonus +40% and move speed +0.3. |
| Battle Scars | Gain 0.5 base attack when hit, up to +6 per run. |
| Blood Debt | Gain 0.4 base attack per 17 missing HP. |
| Combo | Hits grant +5% damage bonus, up to +50%. Resets when hurt. |
| Titan Grip | Damage bonus +70%, attack speed −40%. On kill, excess damage hits the nearest foe. |
| Dark Omen | Damage bonus +30%. Kills have a 25% chance to heal 5 HP. |
| Inch Strike | Main hits deal double damage up close, falling to half at long range. |
| Stone Skin | Take half damage. |
| Heart Scale | Damage per hit is capped at 15% of max HP, rounded up. |
| Afterglow | Gain a 2 s shield after taking damage. Cooldown 8 s. |
| Rebirth | Revive once with 50 HP. |
| Bedrock | Ignore stat penalties from items. |
| Arrow Ward | Block one arrow from the direction you aim every 0.5 s. |
| White Horn | Gain 1 s of invulnerability every 12 s. Contact damages foes while active. |
| Piercing Arrow | Bullets pierce, losing 15% damage per hit. Laser and orbital damage bonus +15%. |
| Ricochet Stone | Bullets bounce, lasers refract, melee pushes farther and orbitals reach farther. |
| Boomerang | Shots and lasers return for half damage. Melee and orbital damage bonus +10%. |
| Twin Eyes | +1 attack direction. Attack speed −20%. |
| Crooked Eye | +1 attack direction. When aiming twice at one foe, the second direction veers 45°. |
| Third Eye | +2 attack directions. Attack speed −49%. |
| Fourth Eye | +3 attack directions. Attack speed −58%. |
| Tidecaller | Attack speed +0.5. Hits knock foes back. |
| Shatter | Hits split into 2 half-damage shards. Lasers and melee deal half-damage splash instead. |
| Starburst | Hits split into 3 half-damage shards. Lasers and melee deal full-damage splash instead. |
| Rear Eye | Fire one half-damage shot backward per weapon volley. |
| Hover Dart | Shots hover for 0.35 s, then launch toward the nearest foe. |
| Loop | Shots can wrap to the opposite screen edge twice. |
| Venom Dust | Hits have a 35% chance to poison for 3 damage over 2s. |
| Tar | Hits have a 35% chance to slow foes by 50% for 3s. Bosses are immune. |
| Mind Spike | Hits have a 25% chance to confuse foes for 2s. Bosses are immune. |
| Charm Veil | Hits have a 20% chance to turn foes on their allies for 2s. Bosses are immune. |
| Dread Incense | Hits have a 20% chance to make foes flee for 2s. Bosses are immune. |
| Hunter's Mark | Mark foes on hit. Marked foes take 20% more damage for 3s. |
| Frost Touch | Hits have a 10% chance to freeze for 1.5 s. Bosses are immune. |
| Frostfall | Kills freeze nearby foes for 2s. Bosses are immune. |
| Execution | Hits have a 15% chance to instantly kill a normal or elite foe. |
| Smite | Hits have a 10% chance to deal 3.5 extra holy damage. |
| Blast Core | Hits have a 20% chance to explode for 150% of the hit's damage. |
| Sticky Bomb | Hits have a 20% chance to plant a bomb. After 0.55s it blasts for 150% of the hit's damage. |
| Embers | Hits have a 15% chance to leave fire for 2s. It deals 40% of the hit's damage every 0.4s. |
| Chain Lightning | Hits chain lightning to up to 2 more foes for 100% of the hit's damage each. |
| Cross Ray | 25% chance on hit to fire four half-damage shots in a cross. |
| Side Cannon | Fire an extra laser every second. |
| Ring Burst | Fire 10 shots in a ring every 6 s. Each deals 80% damage. |
| Pressure Cooker | Nearby foes gain a burn stack each second. Each deals 2% of your max HP/s for 2s. Stacks refresh duration. |

## Asset credits

[0x72](https://0x72.itch.io/dungeontileset-ii) · [Pixor](https://pixor.art/library/elements/tornado/) · [pixelfx](assets/pixelfx/NOTICE.md) · [Kenney](assets/kenney/LICENSE.txt) · [tbbk](assets/sword-arc/NOTICE.md)
