# Damage Rules

## 1. Direct damage

`Attack × weapon coefficient × max(0.1, 1 + sum of applicable damage bonuses) × critical multiplier × target vulnerability`

Fixed-damage effects use their own values.

### Base attack

Base attack starts at 3.5 and has a minimum of 0.1. Add the following modifiers together.

| Source | Attack modifier |
| --- | --- |
| Stone Seal, Stonecap, Ascendance | +1 each |
| Halo Stone | +0.2 |
| Feathercap | −0.4 |
| Battle Scars | +0.5 each time you take damage, up to +6 per run |
| Blood Debt | +0.4 for every full 17 HP missing |
| Blast Shot | +40 for this weapon only |

### Additive damage bonuses

| Source | Bonus |
| --- | --- |
| Dark Omen, Rich Soil | +30% each |
| Ascendance | +60% |
| Titan Grip | +70% |
| Last Stand | +40% at or below 30% of max HP |
| Combo | +5% for the first primary hit on each target per volley, up to +50%. Taking damage resets the bonus. |

Dark Omen and Rich Soil together give a 1.6× multiplier. Repeated hits on the same target during a volley, secondary attacks, and bonus damage do not build Combo.

### Trade-offs, critical hits, and vulnerability

| Source | Rule |
| --- | --- |
| Downpour | Doubles attack speed and subtracts 50 percentage points from the damage bonus. Blood Beam still has to charge. |
| Twin Eyes | Adds one shot direction and multiplies attack speed by 0.8. Damage per shot stays the same. |
| Sunder | A primary attack has a 15% chance to deal double direct damage. Roll once per target and use the result throughout the volley. |
| Hunter's Mark | The first primary hit marks its target for 3 seconds. A marked target takes 1.2× damage from all hits. |

The first hit deals damage before applying Hunter's Mark. Effects that resolve later in the same attack can benefit from the new mark. If the target was already marked, the first hit also gets the bonus.

### Weapon coefficients and synergies

| Source | Rule |
| --- | --- |
| Pistol, Blood Beam, Side Cannon | 1× base coefficient |
| Sunbeam | 0.6× |
| Power Shot | 3.5× |
| Cleave | 3.25× per hit |
| Windblade | 2× for the slash, 1× for the blade wave |
| Orbit Stone, Warden Orb, Binding Orb, Ritual Dagger, Twin Stars | Base coefficients of 6/3.5, 2/3.5, 4/3.5, 8/3.5, and 5/3.5, respectively |
| Sun Ring | Contact damage grows from about 0.75× to 1.5× over the ring's lifetime. |
| Piercing Arrow | +15% additive damage for Sunbeam, Blood Beam, Sun Ring, and orbiting weapons. |
| Boomerang | +10% additive damage for Cleave, Windblade, and orbiting weapons. Return hits deal half damage, once per target per volley. |
| Blood Beam with Sunbeam | +30% additive damage for Blood Beam. |
| Blood Beam with Power Shot | +30% additive damage for Blood Beam. |
| Sun Ring with Blood Beam | +30% additive damage for Sun Ring. |

You can equip two weapons, and you can replace the starting pistol.

## 2. Bonus damage and on-hit effects

In the tables below, **P** is the attack's damage at release, including its weapon coefficient and applicable stat bonuses. Piercing shots lose power as they travel through enemies, and Sun Ring changes power over its lifetime. Critical hits, Execution, and target vulnerability are applied separately. Each target's vulnerability applies to the bonus damage it receives.

A **first hit** is the first primary hit on a given target in one volley.

| Effect | Rule |
| --- | --- |
| Venom Dust | First hit has a 35% chance to poison for 3 base damage over 2 seconds. Reapplying poison refreshes its duration. |
| Smite | First hit has a 10% chance to deal 3.5 extra damage. |
| Blast Core | First hit has a 20% chance to deal 1.5P within a 28-pixel radius. The original target is included if it survived. |
| Sticky Bomb | First hit has a 20% chance to plant a bomb. After 0.55 seconds it deals 1.5P within a 28-pixel radius. |
| Embers | First hit has a 15% chance to leave a fire patch for 2 seconds. It deals 0.4P every 0.4 seconds within a 20-pixel radius. Overlapping patches share a timer per target, and only the strongest patch deals damage on each tick. |
| Chain Lightning | After the first hit, lightning jumps to up to two other enemies. Each jump searches within 85 pixels and deals P. It skips the original target and previous targets. Chain damage can hit each enemy once per volley. |
| Execution | First hit has a 15% chance to kill a regular or elite enemy instantly. Bosses are immune. |
| Titan Grip | A direct kill transfers excess damage to the nearest enemy. The recipient's vulnerability applies. Each recipient can take overflow damage once per volley. |
| Side Cannon | Fires an extra laser every second using normal attack damage and on-hit effects. It uses no weapon slot. |
| Pressure Cooker | An enemy touching the 64-pixel aura gains one burn stack per full second inside. Each stack deals 2% of your maximum HP per second. A new stack refreshes the 2-second burn on all stacks. The burn ticks once at each scheduled time. |
| Blast Shot | On a direct hit, nearby enemies take splash damage equal to the projectile's damage. The original target takes the direct hit only. |
| Blast Shot with Sunbeam or Cleave | Sunbeam or Cleave hits also deal 1.5 fixed area damage. |
| Cleave with Blood Beam | While an enemy is on screen, fire three half-damage shards at Cleave's attack interval. The shards have their own timer. The thrust waits for an enemy to enter its reach. |

Poison, Smite, Pressure Cooker, and the fixed 1.5-damage explosion use their own damage values. Target vulnerability still applies. Percentage-based bonus damage uses P before critical hits or Execution.

## 3. Shards and splash

| Effect | Shatter | Starburst | Both |
| --- | ---: | ---: | ---: |
| Shards per regular projectile | 2 | 3 | Up to 4 |
| Damage per shard | 0.5P | 0.5P | 0.5P |
| Splash from lasers, Sun Ring, Side Cannon, or melee | 0.5P | 1.0P | 1.5P |

- Only the first primary hit on a target can trigger a split in a volley. Each regular parent projectile can split once. Its shards always skip the original target, including on return.
- Shards cannot crit, execute, apply status effects, build Combo, transfer overflow damage, or trigger more on-hit effects. Their kills still grant experience and can trigger Dark Omen and Frostfall.
- Splash has a 24-pixel radius. Sunbeam, Blood Beam, Sun Ring, Side Cannon, Cleave, and Windblade all exclude the target that triggered it. Each type of bonus damage can hit a target once per volley.
- Each Blood Beam ray deals direct damage on each of its nine pulses. All rays and pulses share critical rolls, on-hit rolls, and bonus-hit records. Rings from the same Sun Ring volley also share records.
- Each valid contact by an orbiting weapon counts as a separate primary attack and can produce shards.

## 4. Attack speed, shot count, and trajectories

| Source | Rule |
| --- | --- |
| Twin Eyes, Crooked Eye, Third Eye, Fourth Eye | Add 1, 1, 2, and 3 shot directions, respectively. With all four, a volley has eight directions. |
| Multishot with melee | One attack thrusts or slashes in several directions at once. Each direction checks hits separately. Windblade sends a blade wave along each slash. |
| Multishot with orbiting weapons | The number of visible orbiters stays fixed (two for Twin Stars). On contact, strikes land simultaneously at evenly spaced points around the orbit. Each point checks for enemies separately. |
| Multishot against one target | Shots prefer distinct targets. Extra shots spread at fixed offsets of ±12°, ±24°, and so on, regardless of target size. Direct hits can overlap. |
| Boomerang with lasers | A surviving target hit on the outward pass can take one return hit for 0.5P. All rays and pulses share the return-hit record. Return hits cannot crit or trigger on-hit effects. |
| Boomerang with projectiles | At the screen edge, the projectile turns toward the player, halves its damage, and clears its outward hit list. It can hit each target once on return. Damage lost to piercing stays lost. |
| Boomerang with Sun Ring | The ring turns toward the player halfway through its lifetime. It deals half damage on return, once per target per volley, with no on-hit effects. |
| Piercing Arrow with projectiles | Each pierce multiplies the projectile's remaining damage by 0.85. Explosive shots still disappear on first impact. |
| Ricochet Stone with lasers | A laser can refract toward one additional target. The beam path skips targets it has already hit. |
| Ricochet Stone with projectiles or Sun Ring | A projectile can bounce off a wall once. Sun Ring can redirect toward another target once. |
| Blood Beam | Charges, locks its aim, then fires nine pulses. Downpour shortens the charge. Aim and pulse spacing stay fixed. |

Start with `clamp(2.73 + flat attack speed bonuses, 0.5, 5)`. Wind Charm adds 0.7 and Feathercap adds 1.7. Halo Stone, Tidecaller, and Rich Soil each add 0.5.

Then multiply by each equipped modifier: Downpour ×2, Twin Eyes ×0.8, Third Eye ×0.51, Fourth Eye ×0.42, and Titan Grip ×0.6. Final attack speed is capped at 120.

Attack speed shortens firing intervals and charge times. Charge time scales between 0.25× and 3× its base value. Blood Beam pulses remain 0.6/9 seconds apart, and Side Cannon fires once per second. Each orbiter can deal contact damage to a given target every 0.5 seconds. Attack speed affects how fast it orbits.

## 5. Status and kill effects

| Source | Rule |
| --- | --- |
| Tar | First hit has a 35% chance to slow the target by 50% for 3 seconds. |
| Mind Spike | First hit has a 25% chance to confuse the target for 2 seconds. |
| Charm Veil | First hit has a 20% chance to charm the target for 2 seconds. A charmed enemy deals 3.5 base contact damage to other enemies every 0.5 seconds. |
| Dread Incense | First hit has a 20% chance to frighten the target for 2 seconds. |
| Frostfall | A kill freezes other non-boss enemies within 40 pixels for 2 seconds. |
| Binding Orb | Contact slows the target for 0.8 seconds. |
| Tidecaller | First hit pushes a surviving target back 4 pixels. |
| Dark Omen | Each kill has a 25% chance to restore 5 HP. |

Bosses are immune to slow, confusion, charm, fear, and freeze. Tidecaller's push still applies.

## 6. How hits are tracked

- Each volley creates an `Attack` record. It tracks critical rolls, first hits, and targets already hit by each bonus effect. Projectiles, Blood Beam pulses, Sun Ring, and delayed bombs from one volley share that record. Different weapons and volleys use separate records.
- `strike()` resolves primary attacks. Secondary projectiles deal their damage and return immediately. Returning lasers and rings call `hit()` directly.
- `additional_hit()` and `additional_area()` check each effect's target list before calling `hit()`. Bonus damage bypasses `strike()`.
- `hit()` applies vulnerability and HP loss, resolves kills, and awards experience. It removes a defeated enemy immediately, so a later hit cannot claim the same kill.
- Kill effects restore HP or freeze nearby enemies. Neither those effects nor bonus damage starts a new primary attack, so they cannot create a trigger loop.
