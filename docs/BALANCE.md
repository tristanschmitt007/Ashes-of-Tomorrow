# Ashes of Tomorrow: weapons, armor and damage balance

Owner of this document: the weapons and damage rules (`scripts/core/rules.gd`, `data/items/weapons.json`, `armor.json`,
`ammo.json`, `data/affixes.json`). The tables below are generated from the JSON files; `tests/t_rules.gd` checks the
bounds named here (`timeout 120 ~/tools/godot --headless --path . -- --test=t_rules`, add `--table` for one line per
weapon with hit chances and damage against an unarmored and a fully armored target).

## 1. The formulas (as implemented)

**Hit chance** `Rules.hit_chance(att, def, dist, part, ctx)`, clamped to 5..95:

```
skill + weapon acc + to_hit
melee:   +15 + to_hit_melee
ranged:  - range penalty + to_hit_ranged - cover
         - 10 at distance 1 for long guns (range > 12, not a pistol, no flag "close")
- 6 per point of Strength missing for the weapon ("str")
- target Armor Class (Agility + armor)
- body part penalty (torso 0, legs 20, arms 25, head/hands 35, eyes 55), reduced by aim_pct
- darkness (unless night vision), - bright_penalty in daylight
+ 20 against a stunned or knocked-down target, - 15 against a defending one
```

Range penalty: free distance = Perception + 2 + range / 4; beyond it each hex costs `48 / range` points (never less
than 1.5, never more than 4). A 9mm pistol (range 16) is free to 11 hexes for Perception 5 and loses 3 per hex after
that; a hunting rifle (range 28) is free to 14 and loses 1.7 per hex. The flag `scoped` halves the penalty.

**Damage** `Rules.roll_damage(att, def, part, ctx)`:

```
base   = random(dmg min..max)  (+ Strength above 5 + melee_dmg for melee and unarmed weapons)
mult   = 1 + dmg_pct + dmg_pct_<skill> + weapon "vs" bonus for the target's tags + dmg_vs_<tag> + sneak (+50% + sneak_dmg_pct)
       * body part (head 1.5, eyes 1.4, torso 1.0, arms/legs 0.85, hands 0.7)
crit   : chance = Luck + crit mods + weapon crit + part bonus (+25 from stealth); damage x (1.75 + crit_mult), +30% penetration
armor  : threshold DT and resistance DR of the damage type, both reduced by penetration (weapon pen + crit)
         after = max(dmg - DT, 20% of dmg) * (1 - DR)      DR is capped at 85%, weakness goes down to -100%
         then * (1 + taken_pct_<type> + taken_pct)          never below 1 point
status : body part status first, then the weapon's statuses (each with its own chance), then crit knockdown / stun
```

Each round of a burst is rolled separately; combat gives the second and later rounds -10 to hit each.

### Changes made during the review (and why)

| Change | Reason |
|---|---|
| Range penalty depends on the weapon's range (was a flat 4 per hex beyond Perception + 2) | With the flat rule a rifle at its own maximum range lost 84 points: long range was useless and pistols were as good as rifles. |
| Point-blank penalty only for long guns | The sawn-off ("lethal at one") and every pistol lost 10 points at distance 1. |
| Blunt damage uses the armor's physical values unless the armor names blunt itself | `dr_normal` did nothing against clubs, so every club ignored all existing armor. A source with `dr_blunt` / `dt_blunt` uses that value instead (riot gear is better against blunt, scrap plate worse). |
| Machines cannot bleed or be poisoned | A robot "bleeding" from a machete made no sense; applies to everything with the flag `mechanical` or the tag `robot`. |
| Several weapon statuses stack as separate chances | An affix status used to overwrite the weapon's own status and add its chance to it. |
| Affixes cannot push an attack below 2 AP | "Quick" on a 2 AP shiv gave 1 AP attacks. It also no longer rolls on such weapons. |
| Missing Strength costs 6 to hit per point | `str` was only checked when equipping (two points of grace); now the grace has a price. |
| Negative penetration counts (down to -50) | The downside of `hollow_point` was clamped away: armor now stops more of such rounds (resistance at most 90%). |
| `ctx.force_crit` | Clean switch for combat's decisive shot (the +1000 crit trick still works too). |
| `fixed` items keep their rarity in `make_item` | A fixed story item could be "upgraded" to rare by a loot table without getting affixes. |

New keys the rules understand (all implemented in `rules.gd`):

- weapon definition: `blast` (radius; combat applies the area damage), `vs: {tag: pct}`, `leech` (percent of damage healed
  to the attacker, not from machines), `crit_mult`, `str` (accuracy penalty), `mods` (modifiers for the wielder while the
  weapon is in the main hand), flags `thrown` (used up per attack, stacks, never rolls affixes), `scoped`, `close`.
- affix `weapon` block: `mag_pct`, `burst`, `vs`, `leech`, `crit_mult`, stacking `status` + `status_chance`.
- affix top level: `weight_pct` (`Rules.item_weight(inst)`), `group` (string or list: two affixes of one group never
  meet), `not` (opposite of `only`), `mods` on weapon affixes (act on the wielder); `only` / `not` words: `melee`, `ranged`,
  `ammo`, `burst`, a weapon skill id, or the armor slot `armor` / `head`.
- character modifiers: `leech` (lifesteal from armor), `dmg_vs_<tag>` with the tags of `Rules.VS_TAGS`
  (`human, beast, mutant, machine, living`; `Rules.has_tag` treats `animal` as `beast`, `robot`/`mechanical` as `machine`,
  a character without tags as `human`).

## 2. Reference numbers

| | Level 1 | Level 10 | Level 20 |
|---|---|---|---|
| Player health (Strength 5, Endurance 5 / 8) | 34 / 42 | 70 / 96 | 110 / 156 |
| Action points (Agility 5 / 8 / 10) | 7 / 9 / 10 | | |
| Weapon skill, tagged, no points spent (attributes 5) | pistols 45, rifles 40, melee 60, unarmed 70, energy 35, heavy 35 | | |
| Typical weapon skill of a specialist | 45-60 | 90-120 | 150+ |

Anchor measured by the test: a level 1 character with tagged Pistols and the 9mm service pistol hits an unarmored
target at 5 hexes 40% of the time and needs about 8 shots for an Ash Hound (22 health, Armor Class 7). With the
watchman background (+10) that becomes 50% and, by calculation, about 6.5 shots. Early fights are meant to be won by position, not by trading shots.

## 3. Damage per action point by tier

"Dmg/AP" = average weapon damage per AP before skill, criticals and armor. Bursts count 85% of a 3-round burst, 78%
of 4, 70% of 5 and 55% of 8 (later rounds lose accuracy); single-shot weapons (magazine 1) include the 2 AP reload.

| Tier | What it is | Target Dmg/AP | Typical value | Where it should appear |
|---|---|---|---|---|
| 0 | junk and improvised (pipe guns, nail board, shiv) | 1.1 - 2.75 | under 100 | start, rats, poor raiders |
| 1 | common pre-war civilian arms, good hand tools | 1.9 - 3.5 (shotguns to 4.75 at 9 hexes) | 100 - 350 | first region, town guards |
| 2 | police and militia arms, first energy weapons | 2.75 - 4.8 | 350 - 1000 | faction soldiers, mid dungeons |
| 3 | military arms, lasers, arc projector, chainblade | 3.4 - 5.0, with armor penetration | 1000 - 2500 | elite enemies, tier 3-4 dungeons |
| 4 | heavy weapons, plasma, coil weapons, powered melee | 4.4 - 6.5, penetration 30-60 or blast | 2500+ | bosses, end game, never in shops before the late regions |
| U | uniques (fixed, never roll affixes) | about one tier above where they are found, plus one special rule | 1400 - 9000 | hand placed, one each |

Rules of thumb used for the numbers:

- A faster weapon (3 AP) gets less damage per AP than a slow one of the same tier but wastes fewer AP at the end of a turn.
- Melee and unarmed weapons sit at the lower end per AP because Strength above 5 is added to every hit and they need no ammunition.
- Range, penetration and accuracy are paid for with damage: the sniper rifle (3.8) is below the assault rifle (4.8) on paper.
- Bursts are the best damage per AP and the worst per round of ammunition, and each round is stopped separately by armor thresholds.
- Energy weapons are not stronger than firearms of their tier; they are valuable because little armor resists `energy` and `electric`.
- Elemental affixes (`incendiary`, `galvanic`, `of_storms`, `of_frost`) switch the damage type and therefore lose 10-20% damage.

## 4. Weapons

All weapons of `data/items/core.json` and `data/items/weapons.json`, sorted by tier, skill and damage per AP.

### Tier 0

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `pipe` | Lead Pipe | melee | 4-10 | 4 | 1 | - | 1.8 |  |
| `club_nail` | Nail Board | melee | 4-10 | 4 | 1 | - | 1.8 | bleeding 20% |
| `knife` | Knife | melee | 3-8 | 3 | 1 | - | 1.8 | crit +5 |
| `shiv` | Glass Shiv | melee | 2-6 | 2 | 1 | - | 2.0 | crit +8 |
| `wrench` | Pipe Wrench | melee | 5-11 | 4 | 1 | - | 2.0 | blunt, +30% vs machine |
| `tire_iron` | Tire Iron | melee | 5-12 | 4 | 1 | - | 2.1 | blunt |
| `cleaver` | Butcher's Cleaver | melee | 6-13 | 4 | 1 | - | 2.4 | bleeding 30% |
| `rebar` | Rebar Club | melee | 8-16 | 5 | 1 | - | 2.4 | blunt, knockdown 8%, STR 6 |
| `baton` | Riot Truncheon | melee | 5-10 | 3 | 1 | - | 2.5 | blunt, acc +5 |
| `spear` | Rebar Spear | melee | 7-15 | 4 | 2 | - | 2.8 | pen 10 |
| `pistol_makeshift` | Pipe Pistol | pistols | 4-9 | 4 | 10 | 9mm (1) | 1.1 | acc -8 |
| `pistol_flare` | Flare Pistol | pistols | 5-12 | 4 | 10 | flare (1) | 1.4 | fire, acc -4, burning 45% |
| `pistol_22` | Sparrow .22 Target Pistol | pistols | 4-8 | 3 | 14 | 22 (10) | 2.0 | crit +4, acc +6 |
| `nail_driver` | Nail Driver | pistols | 5-10 | 3 | 7 | nail (20) | 2.5 | acc -4, bleeding 20% |
| `rifle_pipe` | Pipe Rifle | rifles | 8-16 | 5 | 18 | rifle (1) | 1.7 | acc -6 |
| `shotgun_pipe` | Slam-Fire Shotgun | rifles | 9-20 | 4 | 6 | shells (1) | 2.4 | acc -5, close |
| `knuckles` | Brass Knuckles | unarmed | 4-9 | 3 | 1 | - | 2.2 | blunt |

### Tier 1

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `arc_pistol` | Spark Pistol | energy | 6-12 | 4 | 8 | cell (6) | 2.2 | electric, +40% vs machine |
| `flamer_makeshift` | Weed Burner | heavy | 8-16 | 5 | 4 | fuel (6) | 2.4 | fire, burning 40%, close |
| `machete` | Machete | melee | 6-14 | 4 | 1 | - | 2.5 | bleeding 25% |
| `knife_combat` | Trench Knife | melee | 5-11 | 3 | 1 | - | 2.7 | pen 10, crit +8 |
| `mace_gear` | Cogwheel Mace | melee | 11-20 | 5 | 1 | - | 3.1 | blunt, pen 10, STR 5 |
| `sword_scrap` | Leaf-Spring Sabre | melee | 9-17 | 4 | 1 | - | 3.2 | crit +6, bleeding 25% |
| `axe_fire` | Fire Axe | melee | 9-18 | 4 | 1 | - | 3.4 | crit +4, bleeding 20%, STR 5 |
| `sledgehammer` | Sledgehammer | melee | 14-28 | 6 | 1 | - | 3.5 | blunt, knockdown 20%, STR 7 |
| `spear_boar` | Boar Pike | melee | 10-19 | 4 | 2 | - | 3.6 | pen 15, +25% vs beast, STR 5 |
| `pistol_silenced` | Whisper 9mm | pistols | 6-11 | 4 | 14 | 9mm (10) | 2.1 | crit +8, wielder sneak_dmg_pct +35 |
| `pistol_9mm` | 9mm Service Pistol | pistols | 6-12 | 4 | 16 | 9mm (12) | 2.2 |  |
| `revolver` | Constable's Revolver | pistols | 8-14 | 4 | 16 | 357 (6) | 2.8 | crit +5 |
| `smg_makeshift` | Pipe Rattler | pistols | 4-8 | 5 | 9 | 9mm (15) | 3.1 | burst 3, acc -10 |
| `crossbow` | Scrap Crossbow | rifles | 9-18 | 5 | 16 | bolt (1) | 1.9 | crit +8, wielder sneak_dmg_pct +30 |
| `rifle_22` | Varmint Rifle | rifles | 5-11 | 4 | 22 | 22 (8) | 2.0 | acc +8 |
| `rifle_hunting` | Hunting Rifle | rifles | 10-20 | 5 | 28 | rifle (5) | 3.0 | pen 15, acc +6, STR 5 |
| `shotgun_sawn` | Sawn-off Shotgun | rifles | 12-24 | 4 | 7 | shells (2) | 4.5 |  |
| `shotgun_double` | Coach Gun | rifles | 13-25 | 4 | 9 | shells (2) | 4.8 | close |
| `knuckles_spiked` | Spiked Knuckles | unarmed | 6-12 | 3 | 1 | - | 3.0 | bleeding 20% |

### Tier 2

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `laser_pistol` | Laser Pistol | energy | 9-15 | 4 | 18 | cell (12) | 3.0 | energy, acc +6 |
| `laser_cutter` | Industrial Cutter | energy | 10-18 | 4 | 3 | cell (10) | 3.5 | energy, pen 35, close |
| `rivet_gun` | Rivet Cannon | heavy | 12-22 | 5 | 12 | nail (10) | 3.4 | pen 25, STR 6 |
| `shock_baton` | Shock Baton | melee | 8-14 | 4 | 1 | - | 2.8 | electric, stunned 15%, +40% vs machine |
| `revolver_long` | Long-Barrel Revolver | pistols | 11-20 | 5 | 20 | 357 (6) | 3.1 | pen 10, crit +6, acc +4 |
| `pistol_heavy` | Halden .45 Sidearm | pistols | 9-16 | 4 | 16 | 45 (8) | 3.1 | pen 10 |
| `pistol_machine` | Stutter Pistol | pistols | 5-9 | 5 | 12 | 9mm (18) | 3.6 | burst 3, acc -6 |
| `smg_9mm` | Kessel Submachine Gun | pistols | 5-10 | 5 | 14 | 9mm (30) | 3.8 | burst 3 |
| `smg_45` | Trench Sweeper | pistols | 7-12 | 5 | 14 | 45 (24) | 4.8 | burst 3, pen 5 |
| `rifle_carbine` | Militia Carbine | rifles | 9-16 | 4 | 24 | 556 (15) | 3.1 | pen 10 |
| `rifle_lever` | Lever-Action Carbine | rifles | 9-17 | 4 | 22 | 357 (7) | 3.2 |  |
| `shotgun_pump` | Pump Shotgun | rifles | 14-26 | 5 | 10 | shells (5) | 4.0 | knockdown 8%, close |
| `claw_glove` | Hound-Claw Gauntlet | unarmed | 7-14 | 3 | 1 | - | 3.5 | crit +6, bleeding 35% |

### Tier 3

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `arc_projector` | Arc Projector | energy | 12-22 | 5 | 10 | cell (10) | 3.4 | electric, stunned 20%, +50% vs machine |
| `laser_rifle` | Laser Rifle | energy | 14-24 | 5 | 30 | cell (16) | 3.8 | energy, pen 10, acc +8 |
| `plasma_pistol` | Plasma Pistol | energy | 14-26 | 5 | 14 | core (6) | 4.0 | energy, pen 20, burning 15% |
| `laser_carbine` | Pulse Carbine | energy | 7-11 | 5 | 22 | cell (24) | 4.6 | burst 3, energy, acc +4 |
| `launcher_grenade` | Thumper | heavy | 22-40 | 6 | 22 | 40mm (1) | 3.9 | explosive, blast 2, STR 5 |
| `flamer` | Flamethrower | heavy | 14-26 | 5 | 6 | fuel (10) | 4.0 | fire, burning 60%, STR 6, close |
| `machinegun_light` | Light Support Gun | heavy | 7-12 | 6 | 24 | 556 (40) | 4.9 | burst 4, pen 10, STR 6 |
| `chainblade` | Chainblade | melee | 16-30 | 5 | 1 | - | 4.6 | pen 20, bleeding 45%, STR 6 |
| `rifle_battle` | Bastion Battle Rifle | rifles | 13-24 | 5 | 30 | rifle (10) | 3.7 | pen 20, STR 6 |
| `rifle_sniper` | Marksman's Rifle | rifles | 16-30 | 6 | 40 | rifle (5) | 3.8 | pen 25, crit +10, acc +10, STR 5, scoped |
| `rifle_assault` | Grenzwacht Assault Rifle | rifles | 7-12 | 5 | 24 | 556 (24) | 4.8 | burst 3, pen 15, STR 5 |
| `shotgun_combat` | Riot Autoloader | rifles | 14-26 | 4 | 12 | shells (8) | 5.0 | knockdown 8%, STR 5, close |
| `shock_glove` | Shock Glove | unarmed | 9-16 | 3 | 1 | - | 4.2 | electric, stunned 15%, +40% vs machine |

### Tier 4

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `coil_pistol` | Coil Pistol | energy | 13-22 | 4 | 20 | coil (8) | 4.4 | pen 50 |
| `plasma_caster` | Plasma Thrower | energy | 24-42 | 6 | 20 | core (8) | 5.5 | energy, pen 30, burning 30%, STR 6 |
| `coil_rifle` | Coil Rifle | energy | 22-38 | 5 | 36 | coil (6) | 6.0 | pen 60, crit +8, STR 5, scoped |
| `launcher` | Rocket Launcher | heavy | 35-70 | 7 | 30 | rocket (1) | 5.8 | explosive, pen 30, blast 2, +25% vs machine, STR 7 |
| `minigun` | Rotary Cannon | heavy | 7-12 | 7 | 22 | 762 (120) | 6.0 | burst 8, pen 10, acc -8, STR 8 |
| `machinegun` | Belt-Fed Machine Gun | heavy | 8-14 | 6 | 26 | 762 (50) | 6.4 | burst 5, pen 15, acc -5, STR 7 |
| `hammer_power` | Piston Hammer | melee | 24-42 | 6 | 1 | - | 5.5 | blunt, pen 20, knockdown 30%, STR 7 |
| `blade_mono` | Whetless Blade | melee | 17-30 | 4 | 1 | - | 5.9 | pen 45, crit +10 |
| `rifle_amr` | Anti-Materiel Rifle | rifles | 28-48 | 7 | 44 | 50 (3) | 5.4 | pen 50, crit +10, +25% vs machine, STR 7, scoped |
| `power_fist` | Piston Fist | unarmed | 16-28 | 4 | 1 | - | 5.5 | blunt, pen 15, knockdown 25%, STR 6 |

### Thrown (used up, stack, never roll affixes)

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `molotov` | Fire Bottle | explosives | 10-20 | 4 | 8 | - | 3.8 | fire, acc +20, blast 1, burning 70%, thrown |
| `grenade_frag` | Fragmentation Grenade | explosives | 20-38 | 4 | 8 | - | 7.2 | explosive, acc +20, blast 2, thrown |
| `grenade_emp` | Static Charge | explosives | 24-44 | 4 | 8 | - | 8.5 | electric, acc +20, blast 2, +100% vs machine, -90% vs living, thrown |
| `dynamite` | Blasting Bundle | explosives | 30-55 | 5 | 6 | - | 8.5 | explosive, pen 20, acc +15, blast 3, thrown |
| `knife_throwing` | Throwing Knife | melee | 5-11 | 3 | 8 | - | 2.7 | crit +8, thrown |

### Uniques

| id | Name | Skill | Damage | AP | Range | Ammo (mag) | Dmg/AP | Special |
|---|---|---|---|---|---|---|---|---|
| `u_last_patrol` | Last Patrol | pistols | 8-14 | 3 | 18 | 9mm (15) | 3.7 | crit +8, acc +8, wielder sequence +4, wielder sight +2 |
| `u_ten_ducks` | Ten Ducks | rifles | 8-14 | 3 | 22 | 22 (10) | 3.7 | crit +15, acc +30, wielder aim_pct +40 |
| `u_halden_lance` | Pattern Zero | energy | 18-28 | 5 | 34 | cell (20) | 4.6 | energy, pen 25, crit +6, acc +14, scoped |
| `u_footnote` | Footnote | energy | 16-26 | 4 | 24 | coil (8) | 5.2 | pen 65, crit +10, +30% vs machine, wielder skill_science +8 |
| `alien_emitter` | Stillness Emitter | energy | 28-46 | 5 | 24 | - | 7.4 | energy, pen 60, crit +10, acc +10, stunned 20% |
| `u_cinder_psalm` | Cinder Psalm | heavy | 18-30 | 5 | 7 | fuel (12) | 4.8 | fire, burning 85%, STR 5, close, wielder dr_fire +30 |
| `u_thornmother` | Thornmother | melee | 11-20 | 4 | 2 | - | 3.9 | pen 15, poisoned 60%, +40% vs machine |
| `u_nest_tooth` | Nest Tooth | melee | 8-16 | 3 | 1 | - | 4.0 | pen 20, crit +10, bleeding 30%, leech 25% |
| `u_registrar_stamp` | The Registrar's Stamp | melee | 18-32 | 5 | 1 | - | 5.0 | blunt, pen 15, knockdown 40%, crit dmg +40%, STR 6 |
| `u_grudge` | Grudge | melee | 22-40 | 6 | 1 | - | 5.2 | blunt, knockdown 45%, +25% vs human, STR 8 |
| `u_three_seventeen` | 03:17 | rifles | 18-32 | 5 | 42 | rifle (5) | 5.0 | pen 30, crit +17, acc +12, crit dmg +50%, STR 5, scoped |
| `u_kingmaker` | Kingmaker | rifles | 16-30 | 4 | 11 | shells (6) | 5.8 | knockdown 25%, +20% vs human, close, wielder skill_intimidation +10 |
| `u_handshake` | Handshake | unarmed | 11-19 | 3 | 1 | - | 5.0 | electric, stunned 35%, +50% vs machine, wielder skill_trading +10 |


### Rare weapons (one variant of every normal weapon)

`data/items/rare_weapons.json`, 82 items. "base" names the normal weapon, "special" its one special property from
`data/specials.json` (written like an affix), "tier" the dungeon tier it belongs to. All deal about 25% more damage than
the normal weapon, have one more value raised, and give an attribute bonus while they are in the main hand. Their names
carry a star. `scripts/systems/rare_weapons.gd` hands each out once in a game: 6% + half a percent per point of Luck that
a normal weapon rolled in a container is its rare variant, 15-35% per dungeon reward by tier, 75% with a boss. Loot
tables, and with them shops, never contain one.

| Property | Effect |
|---|---|
| Twin Shot | Every shot fires 1 additional projectile at 60% damage, for the same ammunition. |
| Volley | Every shot fires 3 additional projectiles at 25% damage each, for the same ammunition. |
| Rapid Fire | 26% higher rate of fire: every shot has a 26% chance to be followed by another at no action point cost. |
| Flurry | 26% higher attack speed: every blow has a 26% chance to be followed by another at no action point cost. |
| Lucky Strike | +15% critical chance. |
| Ruinous | Critical hits deal 100% more damage, +5% critical chance. |
| First Blood | +60% damage to targets that are unhurt. |
| Finisher | +50% damage to targets below half health. |
| Last Stand | The less health you have, the more damage it deals: up to +75%. |
| Relentless | Every enemy brought down gives back 3 action points. |
| Building Fury | Every hit in a row on the same target adds 15% damage, up to +75%. |
| Armor Breaker | Ignores a further 35% of armor. |
| Bottomless | The magazine holds twice as many rounds. |
| Marksman | Aimed attacks cost 1 action point less and lose 40% less accuracy. |
| Sentinel | You take 15% less damage while you hold it. |
| Swift | +2 action points every turn while you hold it. |
| Vampiric | Heals you for 15% of the damage dealt to living targets. |
| Wounding | A further 40% chance to cause bleeding. |
| Hunter | +50% damage to beasts. |
| Exterminator | +50% damage to mutants. |
| Assassin | +40% damage to humans. |
| Scrapper | +60% damage to machines. |
| Wide Blast | The blast reaches 1 hex further. |
| Returning | 50% chance that a throw does not use it up. |

| id | Name | Normal weapon | Tier | Damage (normal) | Property | Attribute |
|---|---|---|---|---|---|---|
| `r_pistol_9mm` | ★ Night Clerk | 9mm Service Pistol | 2 | 8-15 (6-12) | Lucky Strike | PER +1 |
| `r_pistol_makeshift` | ★ Second Opinion | Pipe Pistol | 1 | 5-11 (4-9) | Twin Shot | LCK +1 |
| `r_rifle_hunting` | ★ Widow Brandt | Hunting Rifle | 3 | 13-25 (10-20) | Hunter | PER +2 |
| `r_shotgun_sawn` | ★ Short Goodbye | Sawn-off Shotgun | 2 | 15-30 (12-24) | Volley | CHA +1 |
| `r_knife` | ★ Bread and Butter | Knife | 1 | 4-10 (3-8) | Flurry | AGI +1 |
| `r_pipe` | ★ Water Rights | Lead Pipe | 1 | 5-13 (4-10) | Building Fury | STR +1 |
| `r_machete` | ★ Green Season | Machete | 2 | 8-18 (6-14) | Wounding | END +1 |
| `r_e2_crowbar` | ★ Shift's End | Fitter's Crowbar | 1 | 5-11 (4-9) | Scrapper | STR +1 |
| `r_bat_baseball` | ★ Ninth Inning | Ash Bat | 1 | 8-16 (6-13) | Lucky Strike | LCK +1 |
| `r_club_wood` | ★ Grandfather | Knotted Cudgel | 1 | 6-12 (4-9) | Sentinel | WIL +1 |
| `r_grenade_plasma` | ★ Bottled Dawn | Glow Flask | 3 | 43-73 (34-58) | Wide Blast | INT +2 |
| `r_grenade_smoke` | ★ Polite Exit | Smoke Canister | 1 | 2-3 (1-2) | Returning | AGI +1 |
| `r_pistol_22` | ★ Little Sister | Sparrow .22 Target Pistol | 1 | 5-10 (4-8) | Rapid Fire | AGI +1 |
| `r_pistol_flare` | ★ Last Ferry | Flare Pistol | 1 | 6-15 (5-12) | Twin Shot | LCK +1 |
| `r_revolver` | ★ Sunday Constable | Constable's Revolver | 2 | 10-18 (8-14) | Lucky Strike | CHA +1 |
| `r_pistol_silenced` | ★ Lullaby | Whisper 9mm | 3 | 8-14 (6-11) | First Blood | AGI +2 |
| `r_pistol_heavy` | ★ Paperweight | Halden .45 Sidearm | 3 | 11-20 (9-16) | Armor Breaker | STR +2 |
| `r_revolver_long` | ★ Straight Answer | Long-Barrel Revolver | 3 | 14-25 (11-20) | Marksman | PER +2 |
| `r_pistol_machine` | ★ Chatterbox | Stutter Pistol | 3 | 6-11 (5-9) | Rapid Fire | AGI +2 |
| `r_nail_driver` | ★ Coffin Trade | Nail Driver | 1 | 6-13 (5-10) | Wounding | END +1 |
| `r_smg_makeshift` | ★ Tin Choir | Pipe Rattler | 2 | 5-10 (4-8) | Bottomless | LCK +1 |
| `r_smg_9mm` | ★ Kessel Number Nine | Kessel Submachine Gun | 3 | 6-13 (5-10) | Rapid Fire | AGI +2 |
| `r_smg_45` | ★ Broom of Kolb Street | Trench Sweeper | 4 | 9-15 (7-12) | Relentless | STR +2 |
| `r_rifle_22` | ★ Rat Tax | Varmint Rifle | 2 | 6-14 (5-11) | First Blood | PER +1 |
| `r_rifle_pipe` | ★ Plumber's Mate | Pipe Rifle | 1 | 10-20 (8-16) | Twin Shot | INT +1 |
| `r_crossbow` | ★ Quiet Neighbour | Scrap Crossbow | 2 | 11-23 (9-18) | First Blood | AGI +1 |
| `r_rifle_lever` | ★ Seven Good Reasons | Lever-Action Carbine | 3 | 11-21 (9-17) | Rapid Fire | CHA +2 |
| `r_rifle_carbine` | ★ Standing Order | Militia Carbine | 3 | 11-20 (9-16) | Last Stand | END +2 |
| `r_rifle_assault` | ★ Border Weather | Grenzwacht Assault Rifle | 4 | 9-15 (7-12) | Rapid Fire | PER +2 |
| `r_rifle_battle` | ★ Cornerstone | Bastion Battle Rifle | 4 | 16-30 (13-24) | Sentinel | STR +2 |
| `r_rifle_sniper` | ★ Long Division | Marksman's Rifle | 4 | 20-38 (16-30) | Ruinous | PER +2 |
| `r_rifle_amr` | ★ Cathedral | Anti-Materiel Rifle | 5 | 35-60 (28-48) | Armor Breaker | WIL +3 |
| `r_shotgun_pipe` | ★ Door Money | Slam-Fire Shotgun | 1 | 11-25 (9-20) | Volley | CHA +1 |
| `r_shotgun_double` | ★ Mail Coach | Coach Gun | 3 | 16-31 (13-25) | Volley | LCK +2 |
| `r_shotgun_pump` | ★ House Rules | Pump Shotgun | 3 | 18-33 (14-26) | Relentless | END +2 |
| `r_shotgun_combat` | ★ Riot of One | Riot Autoloader | 4 | 18-33 (14-26) | Rapid Fire | AGI +2 |
| `r_rivet_gun` | ★ Shipwright | Rivet Cannon | 3 | 15-28 (12-22) | Twin Shot | STR +2 |
| `r_flamer_makeshift` | ★ Controlled Burn | Weed Burner | 2 | 10-20 (8-16) | Bottomless | END +1 |
| `r_flamer` | ★ Mother Lantern | Flamethrower | 4 | 18-33 (14-26) | Exterminator | WIL +2 |
| `r_machinegun_light` | ★ Second Shift | Light Support Gun | 4 | 9-15 (7-12) | Bottomless | STR +2 |
| `r_machinegun` | ★ Long Sermon | Belt-Fed Machine Gun | 5 | 10-18 (8-14) | Building Fury | END +3 |
| `r_minigun` | ★ Harvester | Rotary Cannon | 5 | 9-15 (7-12) | Assassin | STR +3 |
| `r_launcher_grenade` | ★ Post Office | Thumper | 4 | 28-50 (22-40) | Twin Shot | INT +2 |
| `r_launcher` | ★ Final Notice | Rocket Launcher | 5 | 44-88 (35-70) | Wide Blast | PER +3 |
| `r_arc_pistol` | ★ Static Cling | Spark Pistol | 3 | 8-15 (6-12) | Scrapper | INT +2 |
| `r_laser_cutter` | ★ Fine Print | Industrial Cutter | 3 | 13-23 (10-18) | Armor Breaker | INT +2 |
| `r_laser_pistol` | ★ Red Pencil | Laser Pistol | 3 | 11-19 (9-15) | Lucky Strike | PER +2 |
| `r_laser_carbine` | ★ Metronome | Pulse Carbine | 4 | 9-14 (7-11) | Rapid Fire | AGI +2 |
| `r_laser_rifle` | ★ Clear Conscience | Laser Rifle | 4 | 18-30 (14-24) | Marksman | PER +2 |
| `r_arc_projector` | ★ Thunder on Loan | Arc Projector | 5 | 15-28 (12-22) | Swift | INT +3 |
| `r_plasma_pistol` | ★ Little Sun | Plasma Pistol | 5 | 18-33 (14-26) | Twin Shot | INT +3 |
| `r_coil_pistol` | ★ Needle's Eye | Coil Pistol | 5 | 16-28 (13-22) | Lucky Strike | PER +3 |
| `r_plasma_caster` | ★ Glassblower | Plasma Thrower | 5 | 30-53 (24-42) | Exterminator | END +3 |
| `r_coil_rifle` | ★ Distant Relative | Coil Rifle | 5 | 28-48 (22-38) | Ruinous | PER +3 |
| `r_shiv` | ★ Window Seat | Glass Shiv | 1 | 3-8 (2-6) | Vampiric | LCK +1 |
| `r_cleaver` | ★ Best Before | Butcher's Cleaver | 1 | 8-16 (6-13) | Finisher | STR +1 |
| `r_knife_combat` | ★ Trench Letter | Trench Knife | 2 | 6-14 (5-11) | Last Stand | WIL +1 |
| `r_sword_scrap` | ★ Officer Material | Leaf-Spring Sabre | 2 | 11-21 (9-17) | Assassin | CHA +1 |
| `r_axe_fire` | ★ Station Four | Fire Axe | 2 | 11-23 (9-18) | Finisher | END +1 |
| `r_chainblade` | ★ Slow Waltz | Chainblade | 4 | 20-38 (16-30) | Vampiric | AGI +2 |
| `r_blade_mono` | ★ Clean Break | Whetless Blade | 5 | 21-38 (17-30) | Flurry | AGI +3 |
| `r_club_nail` | ★ Notice Board | Nail Board | 1 | 5-13 (4-10) | Wounding | CHA +1 |
| `r_wrench` | ★ Night Fitter | Pipe Wrench | 1 | 6-14 (5-11) | Scrapper | INT +1 |
| `r_tire_iron` | ★ Roadside Assistance | Tire Iron | 1 | 6-15 (5-12) | Flurry | LCK +1 |
| `r_rebar` | ★ Load Bearing | Rebar Club | 1 | 10-20 (8-16) | First Blood | END +1 |
| `r_baton` | ★ Crowd Favourite | Riot Truncheon | 1 | 6-13 (5-10) | Swift | CHA +1 |
| `r_mace_gear` | ★ Quarter Past | Cogwheel Mace | 2 | 14-25 (11-20) | Building Fury | WIL +1 |
| `r_shock_baton` | ★ Bedside Manner | Shock Baton | 3 | 10-18 (8-14) | Swift | INT +2 |
| `r_sledgehammer` | ★ Wall Street | Sledgehammer | 2 | 18-35 (14-28) | First Blood | STR +1 |
| `r_hammer_power` | ★ Cold Appeal | Piston Hammer | 5 | 30-53 (24-42) | Ruinous | STR +3 |
| `r_spear` | ★ Long Spoon | Rebar Spear | 1 | 9-19 (7-15) | Sentinel | PER +1 |
| `r_spear_boar` | ★ Old Bristleback | Boar Pike | 2 | 13-24 (10-19) | Hunter | END +1 |
| `r_knuckles` | ★ Four Brothers | Brass Knuckles | 1 | 5-11 (4-9) | Building Fury | STR +1 |
| `r_knuckles_spiked` | ★ Rose Garden | Spiked Knuckles | 2 | 8-15 (6-12) | Flurry | CHA +1 |
| `r_claw_glove` | ★ Good Dog | Hound-Claw Gauntlet | 3 | 9-18 (7-14) | Vampiric | AGI +2 |
| `r_shock_glove` | ★ Live Wire | Shock Glove | 4 | 11-20 (9-16) | Flurry | AGI +2 |
| `r_power_fist` | ★ Open Door Policy | Piston Fist | 5 | 20-35 (16-28) | Relentless | STR +3 |
| `r_knife_throwing` | ★ Homing Pigeons | Throwing Knife | 1 | 6-14 (5-11) | Returning | AGI +1 |
| `r_molotov` | ★ Aunt Hedwig's Reserve | Fire Bottle | 1 | 13-25 (10-20) | Wide Blast | LCK +1 |
| `r_grenade_frag` | ★ Exact Change | Fragmentation Grenade | 1 | 25-48 (20-38) | Lucky Strike | LCK +1 |
| `r_grenade_emp` | ★ Lights Out | Static Charge | 2 | 30-55 (24-44) | Wide Blast | INT +1 |
| `r_dynamite` | ★ Quarry Anthem | Blasting Bundle | 2 | 38-69 (30-55) | Wide Blast | END +1 |


## 5. Ammunition

| id | Name | Used by |
|---|---|---|
| `ammo_22` | .22 rounds | Sparrow pistol, Varmint Rifle, Ten Ducks |
| `ammo_9mm` (core) | 9mm rounds | service and pipe pistols, Whisper, Stutter Pistol, Pipe Rattler, Kessel SMG, Last Patrol |
| `ammo_357` | .357 rounds | both revolvers, Lever-Action Carbine |
| `ammo_45` | .45 rounds | Halden sidearm, Trench Sweeper |
| `ammo_556` | 5.56 rounds | Militia Carbine, Grenzwacht rifle, Light Support Gun |
| `ammo_rifle` (core) | .308 rounds | Hunting, Pipe, Battle and Marksman's rifles, 03:17 |
| `ammo_762` | 7.62 belt | Belt-Fed Machine Gun, Rotary Cannon |
| `ammo_50` | .50 rounds | Anti-Materiel Rifle |
| `ammo_shells` (core) | Shotgun shells | all shotguns, Kingmaker |
| `ammo_bolt` | Crossbow bolts | Scrap Crossbow |
| `ammo_nail` | Framing nails | Nail Driver, Rivet Cannon |
| `ammo_flare` | Signal flares | Flare Pistol |
| `ammo_fuel` | Burner fuel | Weed Burner, Flamethrower, Cinder Psalm |
| `ammo_40mm` | 40mm grenades | Thumper |
| `ammo_rocket` | Rockets | Rocket Launcher |
| `ammo_cell` | Energy cells | Spark Pistol, Industrial Cutter, lasers, Arc Projector, Pattern Zero |
| `ammo_core` | Plasma cores | Plasma Pistol, Plasma Thrower |
| `ammo_coil` | Coil darts | Coil Pistol, Coil Rifle, Footnote |

The Stillness Emitter (`alien_emitter`) needs no ammunition at all: that is its special rule.

## 6. Armor progression

Armor Class makes you harder to hit, DR% removes a share of the damage, DT a flat amount per hit (so it is strongest
against bursts and small calibers). Body armor and headgear add up; the cap is 85% DR.

| Tier | Examples | AC | Physical DR% / DT | Notes |
|---|---|---|---|---|
| 0 clothes | rags, robe, overalls, jacket, coat | 1 - 4 | 4 - 12 / 0 - 1 | each has one small specialty (cold, fire, electricity) |
| 1 leather and junk | leather armor, tusker hide, tread armor, studded leather, flak vest | 5 - 7 | 18 - 27 / 2 - 3 | |
| 2 plate and police | beetle shell, riot gear, scrap plate, poacher's blacks | 7 - 9 | 20 - 34 / 2 - 5 | scrap plate conducts electricity and is loud |
| 3 military | boilerplate harness, combat armor, battle plate | 9 - 12 | 40 - 46 / 6 - 8 | first real energy and blast protection |
| 4 powered frames | labor frame, Bollwerk assault frame | 11 - 13 | 45 - 55 / 8 - 11 | +2 Strength and carry weight; bullets below .308 barely scratch them |
| special | hazmat suits, lineman's suit, mirror-scale vest, parka | 1 - 6 | 5 - 18 / 0 - 2 | one hazard each: radiation and poison, electricity, energy, cold |

Measured by the test with the best set (Bollwerk frame + frame helmet: AC +18, physical 69% / 14, energy 57%): a 9mm
round does 1 point, a .308 battle rifle about 5, a laser rifle 8, a coil rifle 23, a rocket 31. Heavy armor is beaten
with penetration, energy, electricity and explosives, not with volume of fire.

### Body armor

| id | Name | AC | Phys DR% / DT | Other resistances and effects | Weight | Value |
|---|---|---|---|---|---|---|
| `rags` | Scavenger's Rags | 1 | 4 / 0 | cold +10 | 1.0 | 8 |
| `overalls` | Pump Crew Overalls | 2 | 8 / 0 | electric +25, poison +10, skill_engineering +5 | 1.8 | 55 |
| `jacket` | Patched Jacket | 3 | 10 / 1 |  | 2.0 | 60 |
| `robe` | Ash Pilgrim's Robe | 2 | 6 / 0 | fire +25, rad_resist +10, stability +5 | 1.6 | 70 |
| `coat` | Road Coat | 4 | 12 / 1 | cold +20, fire +5 | 2.6 | 110 |
| `tire_armor` | Tread Armor | 5 | 18 / 2 | blunt +35, DT blunt +4, electric +20, fire -15 | 7.0 | 150 |
| `parka` | Alpine Parka | 3 | 10 / 0 | cold +60, fire -10 | 3.0 | 180 |
| `hide_armor` | Tusker-Hide Harness | 5 | 24 / 3 | cold +20, fire +5 | 5.5 | 230 |
| `lab_coat` | Archive Field Coat | 3 | 10 / 0 | energy +15, skill_science +5, skill_medicine +5 | 1.8 | 240 |
| `leather_armor` | Leather Armor | 6 | 22 / 2 | fire +10 | 4.5 | 260 |
| `insulated_suit` | Lineman's Suit | 2 | 8 / 0 | electric +70, DT electric +4, fire -15 | 4.0 | 360 |
| `flak_vest` | Flak Vest | 6 | 25 / 3 | explosive +35, DT explosive +4 | 4.0 | 380 |
| `leather_reinforced` | Studded Leather | 7 | 27 / 3 | fire +12 | 5.5 | 420 |
| `hazmat` | Hazmat Suit | 1 | 5 / 0 | rad_resist +60, poison +60, fire +10 | 3.5 | 520 |
| `chitin_armor` | Beetle-Shell Cuirass | 7 | 30 / 4 | fire +25, poison +15, energy +10 | 6.5 | 620 |
| `metal_armor` | Scrap Plate | 8 | 34 / 5 | blunt +24, DT blunt +3, electric -20, sequence -2, skill_stealth -10 | 14.0 | 680 |
| `stealth_suit` | Poacher's Blacks | 8 | 20 / 2 | skill_stealth +15, sequence +2 | 3.0 | 700 |
| `riot_armor` | Riot Gear | 9 | 30 / 4 | blunt +48, DT blunt +7, fire +15, explosive +10 | 8.5 | 760 |
| `metal_armor_heavy` | Boilerplate Harness | 9 | 42 / 7 | blunt +32, DT blunt +5, explosive +20, electric -25, sequence -4, skill_stealth -20 | 20.0 | 1300 |
| `hazmat_heavy` | Lead-Lined Suit | 2 | 15 / 2 | rad_resist +85, poison +70, energy +15, cold +20, sequence -3 | 16.0 | 1500 |
| `mirror_vest` | Mirror-Scale Vest | 6 | 18 / 2 | energy +55, DT energy +5, fire +20 | 5.0 | 1500 |
| `combat_armor` | Combat Armor | 11 | 40 / 6 | energy +22, fire +20, explosive +25, electric +10, cold +15 | 9.0 | 1900 |
| `combat_armor_mk2` | Directorate Battle Plate | 12 | 46 / 8 | energy +30, DT energy +3, fire +25, explosive +30, electric +15, cold +20 | 11.0 | 3400 |
| `u_census_coat` | Census-Taker's Greatcoat (unique) | 8 | 30 / 4 | energy +30, cold +30, skill_persuasion +10, skill_intimidation +5, stability +10 | 3.5 | 3800 |
| `power_frame` | Powered Labor Frame | 11 | 45 / 8 | energy +25, fire +30, explosive +35, electric -10, cold +25, attr_STR +2, carry +60, sequence -2, skill_stealth -25 | 28.0 | 5200 |
| `power_frame_assault` | Bollwerk Assault Frame | 13 | 55 / 11 | energy +42, DT energy +6, fire +45, explosive +45, DT explosive +6, electric +20, cold +45, poison +30, rad_resist +35, attr_STR +2, carry +70, skill_stealth -30 | 34.0 | 9500 |

### Headgear

| id | Name | AC | Phys DR% / DT | Other resistances and effects | Weight | Value |
|---|---|---|---|---|---|---|
| `scarf` | Road Scarf | 0 | 0 / 0 | poison +10, cold +5, skill_stealth +3 | 0.2 | 12 |
| `cap` | Watch Cap | 1 | 0 / 0 | cold +10 | 0.2 | 15 |
| `helmet_scrap` | Welded Bucket Helm | 2 | 9 / 1 | sight -2 | 2.4 | 50 |
| `goggles` | Dust Goggles | 0 | 0 / 0 | sight +1, to_hit_ranged +3; immune_blind | 0.2 | 60 |
| `helmet` | Steel Pot Helmet | 2 | 6 / 1 |  | 1.4 | 90 |
| `welding_mask` | Welder's Mask | 1 | 4 / 0 | fire +20, energy +18, sight -2; immune_blind | 1.2 | 110 |
| `mask_bone` | Bone Mask | 1 | 6 / 0 | skill_intimidation +12, skill_persuasion -8 | 0.8 | 120 |
| `hazmat_hood` | Hazmat Hood | 0 | 0 / 0 | rad_resist +25, poison +30, sight -1 | 0.6 | 160 |
| `gasmask` | Gas Mask | 0 | 0 / 0 | poison +50, rad_resist +15, sight -1 | 0.9 | 180 |
| `helmet_riot` | Riot Helmet | 3 | 8 / 1 | blunt +20, DT blunt +2; immune_blind | 1.6 | 260 |
| `gasmask_sealed` | Sealed Respirator | 1 | 0 / 0 | poison +75, rad_resist +25, fire +5 | 1.3 | 520 |
| `helmet_combat` | Combat Helmet | 4 | 10 / 2 | energy +8, explosive +10 | 1.5 | 620 |
| `nightsight` | Low-Light Monocle | 0 | 0 / 0 | sight +2; night_vision | 0.5 | 900 |
| `helmet_frame` | Frame Helmet | 5 | 14 / 3 | energy +15, explosive +15, poison +40, rad_resist +20, sight +2; night_vision, immune_blind | 3.5 | 2800 |

## 7. Random perks (affixes)

- `G.make_item(id, n, min_rarity)`: rare = 1 affix, epic = 2, legendary = 3. An item whose own `rarity` is rare or
  better always rolls (so every rare weapon in the tables above comes with a perk). Loot tables upgrade ordinary items
  by luck (`G.roll_loot`).
- Names: one affix is a prefix or a suffix; two are always prefix + suffix; three are two prefixes + suffix
  ("Savage Wrecking Constable's Revolver of the Ages"). The same affix never appears twice, and affixes that share a
  `group` exclude each other (two damage types, two "versus" bonuses, two weight changes ...).
- `fixed` items (all uniques) never roll and keep their rarity. Thrown weapons never roll.
- An affix adds 60% of the base value per affix to the price (`Rules.item_value`).
- Element affixes only roll on weapons with physical damage; `quick` not on weapons of 2 AP; magazine affixes only on
  weapons with a magazine of 2 or more.

### Weapon prefixes

| id | Name | Effect | Restricted to | Group |
|---|---|---|---|---|
| `vicious` | Vicious | +20% damage. | - | - |
| `quick` | Quick | -1 AP per attack (never below 2). | - | ap |
| `keen` | Keen | +10% critical chance. | - | - |
| `piercing` | Piercing | Ignores 30% of armor. | - | - |
| `steady` | Steady | +12 accuracy. | ranged | - |
| `balanced` | Balanced | +10 accuracy. | melee | - |
| `weighted` | Weighted | +3 damage on every hit. | melee | - |
| `jagged` | Jagged | 35% chance to cause bleeding. | melee | - |
| `concussive` | Concussive | 12% chance to stun. | melee | stun |
| `thirsting` | Thirsting | Heals you for 12% of the damage dealt to living targets. | melee | leech |
| `galvanic` | Galvanic | Deals electric damage (10% less of it); +40% damage to machines. | melee | element, bane |
| `incendiary` | Incendiary | Deals fire damage (10% less of it); 25% chance to set the target burning. | ranged | element |
| `high_capacity` | High-Capacity | +50% magazine size. | ammo | mag |
| `rapid` | Rapid | +1 round per burst. | burst | - |
| `scoped` | Scoped | +4 range, +6 accuracy, half the distance penalty. | rifles, energy (not melee) | range |
| `tuned` | Tuned | +6 accuracy, +5% critical chance. | - | - |
| `overcharged` | Overcharged | +30% damage, -8 accuracy. | energy | - |
| `hollow_point` | Hollow-Point | +25% damage, but armor stops 15% more of it. | pistols, rifles (not melee) | - |
| `overbuilt` | Overbuilt | +35% damage, +1 AP per attack. | - | ap |
| `savage` | Savage | Critical hits deal 50% more damage. | - | - |
| `culling` | Culling | +30% damage to beasts. | - | bane |
| `wrecking` | Wrecking | +35% damage to machines. | - | bane |
| `dueling` | Dueling | +20% damage to humans. | - | bane |
| `purging` | Purging | +30% damage to mutants. | - | bane |
| `skeletonized` | Skeletonized | 40% lighter. | - | weight |
| `rugged` | Rugged | Wears out half as fast. | - | wear |
| `deadeye` | Deadeye | Aimed shots at body parts lose 30% less accuracy. | ranged | - |
| `cutthroat` | Cutthroat | Sneak attacks deal +40% damage. | - | sneak |
| `lucky` | Lucky | +1 Luck while wielded. | - | - |

### Weapon suffixes

| id | Name | Effect | Restricted to | Group |
|---|---|---|---|---|
| `of_the_stalker` | of the Stalker | +6 range. | ranged | range |
| `of_wounds` | of Wounds | 25% chance to cause bleeding. | - | - |
| `of_venom` | of Venom | 25% chance to poison. | melee | - |
| `of_embers` | of Embers | 20% chance to set the target burning. | - | - |
| `of_thunder` | of Thunder | 10% chance to stun. | ranged | stun |
| `of_toppling` | of Toppling | 15% chance to knock the target down. | melee | - |
| `of_frost` | of Frost | Deals cold damage, which little armor is made to stop, but 20% less of it. | - | element |
| `of_storms` | of Storms | Deals electric damage (10% less of it); +30% damage to machines. | ranged | element, bane |
| `of_the_butcher` | of the Butcher | +12% damage, +4% critical chance. | - | - |
| `of_ruin` | of Ruin | Ignores 20% of armor; +15% damage to machines. | - | - |
| `of_the_hunt` | of the Hunt | +25% damage to beasts, +5 accuracy. | - | bane |
| `of_the_purge` | of the Purge | +30% damage to mutants. | - | bane |
| `of_feuds` | of Feuds | +20% damage to humans. | - | bane |
| `of_the_leech` | of the Leech | Heals you for 10% of the damage dealt to living targets. | - | leech |
| `of_precision` | of Precision | +6% critical chance; aimed attacks lose 20% less accuracy. | - | - |
| `of_mastery` | of Mastery | +8 accuracy, +3% critical chance. | - | - |
| `of_slaughter` | of Slaughter | Critical hits deal 40% more damage. | - | - |
| `of_plenty` | of Plenty | +30% magazine size. | ammo | mag |
| `of_the_feather` | of the Feather | Half the weight. | - | weight |
| `of_the_ages` | of the Ages | Wears out 60% slower. | - | wear |
| `of_ambush` | of Ambush | Sneak attacks deal +35% damage. | - | sneak |
| `of_the_sentinel` | of the Sentinel | +3 Armor Class while wielded. | - | - |
| `of_readiness` | of Readiness | +5 initiative while wielded. | - | - |
| `of_the_vanguard` | of the Vanguard | +2 action points in the first round of a fight. | - | - |

### Armor prefixes

| id | Name | Effect | Restricted to | Group |
|---|---|---|---|---|
| `reinforced` | Reinforced | +8% physical resistance, +1 physical threshold. | - | - |
| `padded` | Padded | +15% blunt resistance, +1 blunt threshold. | - | - |
| `hardened` | Hardened | +1 damage threshold against everything. | - | - |
| `insulated` | Insulated | +25% electric resistance. | - | - |
| `fireproof` | Fireproof | +25% fire resistance. | - | - |
| `reflective` | Reflective | +20% energy resistance. | - | - |
| `blast_shielded` | Blast-Shielded | +30% explosive resistance. | - | - |
| `airtight` | Airtight | +25% poison resistance, +15 radiation resistance. | - | - |
| `shielded` | Shielded | +30 radiation resistance. | - | - |
| `featherweight` | Featherweight | 40% lighter. | - | weight |
| `nimble` | Nimble | +3 Armor Class. | - | - |
| `stalwart` | Stalwart | +8 maximum health. | - | - |
| `muffled` | Muffled | +10 Stealth. | armor | stealth |
| `imposing` | Imposing | +10 Intimidation. | - | - |
| `tailored` | Tailored | You look respectable: 8% better prices. | armor | - |
| `sterile` | Sterile | Medical supplies work 20% better on you. | - | - |
| `tool_belted` | Tool-Belted | +8 Engineering, +8 Lockpicking. | armor | - |
| `far_sighted` | Far-Sighted | +2 sight, +2 initiative. | head | - |
| `sighted` | Sighted | +5 accuracy with ranged weapons. | head | - |

### Armor suffixes

| id | Name | Effect | Restricted to | Group |
|---|---|---|---|---|
| `of_the_ox` | of the Ox | +20 carry weight. | - | - |
| `of_vigor` | of Vigor | +10% maximum health. | - | - |
| `of_the_bear` | of the Bear | +1 Strength. | - | - |
| `of_the_owl` | of the Owl | +1 Perception. | - | - |
| `of_the_fox` | of the Fox | +1 Agility. | - | - |
| `of_endurance` | of Endurance | +1 Endurance. | - | - |
| `of_fortune` | of Fortune | +1 Luck. | - | - |
| `of_mending` | of Mending | Faster natural healing (+2 regeneration). | - | - |
| `of_swiftness` | of Swiftness | +5 initiative. | - | - |
| `of_the_first_blow` | of the First Blow | +2 action points in the first round of a fight. | - | - |
| `of_the_brawler` | of the Brawler | +2 melee damage, +5 melee accuracy. | - | - |
| `of_deflection` | of Deflection | +5% resistance to all damage. | - | - |
| `of_warmth` | of Warmth | +30% cold resistance. | - | - |
| `of_the_wastes` | of the Wastes | +15 radiation resistance, +10 Survival. | - | - |
| `of_resolve` | of Resolve | +10 mutation stability. | - | - |
| `of_the_ghost` | of the Ghost | +8 Stealth. | - | stealth |
| `of_the_scholar` | of the Scholar | +5% experience. | - | - |
| `of_the_lamprey` | of the Lamprey | Your attacks heal you for 5% of the damage dealt to living targets. | armor | - |
| `of_the_gamekeeper` | of the Gamekeeper | +12% damage to beasts. | - | - |
| `of_the_scrapper` | of the Scrapper | +12% damage to machines. | - | - |

## 8. Notes for content authors

- Loot and shops: use `G.make_item(id, 1, "rare")` / the fourth entry of a loot line (`["laser_rifle", 1, 1, "epic"]`) to
  force a perk tier. Uniques are placed by hand with `give('u_...')`; they are never in random tables.
- Enemy tags matter now: give every actor `tags` (`human`, `beast` or `animal`, `mutant`, `robot`) so that "versus"
  weapons and affixes work. Robots also need the flag `mechanical`.
- A grenade thrown at a neighbour also hits the thrower (the blast covers 1..radius hexes around the target hex).
- Thrown weapons are equipped like any weapon; each attack uses one up and draws the next from the pack.
- `Rules.weapon_notes(w)` and `Rules.armor_notes(item_def)` return the tooltip lines for special rules; `UI.item_tooltip`
  already uses them.
