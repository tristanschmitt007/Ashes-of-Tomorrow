# ASHES OF TOMORROW: design brief (condensed from the owner's specification)

Read this before writing any content. `docs/ARCHITECTURE.md` describes the code and data contracts.

## Pillars

- Isometric 2.5D post-apocalyptic open-world RPG, Godot 4, PC, single player, offline. **All in-game text is English.**
- Inspired by the depth and freedom of Fallout 2, but an **original universe**: never use Fallout names, creatures,
  factions, items or slang (no Vault-Tec, Pip-Boy, caps, Brahmin, Deathclaw, radscorpion, Nuka, Brotherhood, VATS, S.P.E.C.I.A.L.).
- Year 2197, Central Europe, 124 years after the nuclear war. Tone: dark, mature, mysterious, brutal, atmospheric,
  occasionally dry-humoured, emotionally engaging. German place and family names fit the setting (Eisenheim, Kreuzweg).
- **Player freedom**: go anywhere on the world map from the first minute, solve problems by combat, stealth, talk, science
  or theft, join or betray anyone. Every decision should have a consequence somewhere ("the wasteland remembers").
- Real-time exploration, **turn-based combat on a hex grid** with action points and body-part targeting.
- Never claim an unfinished feature works. A button for something unfinished must say so honestly.

## Later wishes of the owner (binding)

- Monitors and terminals glow **green** (green phosphor), not amber.
- Dark, gritty look, but a real **day/night cycle and dynamic weather** (no permanent night).
- Weapons like the classics: old pre-war firearms, improvised junk, **and sci-fi weapons** (lasers, arc projectors, plasma,
  gauss). **Rare weapons always roll random perks** (affixes); epic two, legendary three.
- Character creation like the classics: distribute attribute points, choose starting traits, **tag skills**.
- A targeting mode in the spirit of classic aimed shots, with its own name: **FOCUS** (queue shots at body parts with hit
  chance and AP cost, then execute).
- The world contains abandoned bunkers, **amusement parks**, ruined cities, camps of **raiders** and of big brutish
  **mutant brutes** (our "orcs"; never call them orcs or super mutants in game; they are "Brutes" / "the Ashborn").
- Mutated animals everywhere; **aliens** only as one rare hidden encounter with a unique alien weapon.
- Every creature has a rendered model with its own animations.

## Story canon (decided by the Lead Game Director; all writers follow this)

- **Eisenheim** (The Iron Basin) is the player's home: about 200 people, a palisade, a clock tower, a clinic, a pump house.
  The player returns from night patrol at 04:40: everyone is gone, no bodies, no fight, every clock stopped at **03:17**.
- In the clinic an old computer prints **death certificates** for every inhabitant; the last one is the player's, time of
  death 03:17. The emergency radio then speaks **in the player's own voice**: *"If you can hear this, I'm still below the
  town. Don't let them open the second door."*
- Below Eisenheim lies **Anlage Morgenrot** ("Facility Dawn"), a pre-war continuity project. Its caretaker intelligence
  is **VIGIL**, which the old staff called *the Registrar*. Pump house hatch **E-2** leads down through three service
  floors to the **First Door**.
- At 03:17 VIGIL executed **Protocol Stillstand**: the town was "registered", taken below through the First Door into
  cold sleep, and their surface records were closed with death certificates. Nobody was killed. Why now: someone tampered
  with the **Second Door** and VIGIL is collecting witnesses, labour and "voices".
- The voice on the radio is an **Echo**: VIGIL keeps a recorded mind-image of everyone it ever registered. The player was
  registered as an infant (Eisenheim's founders came out of Morgenrot two generations ago; the town does not know it).
  The Echo is not a lie and not quite the player. It can be met much later.
- Behind the **Second Door** waits **Project Tomorrow**: the stored minds of the pre-war chosen and the machinery to print
  them into new bodies, overwriting whoever lives above. Whoever controls the Second Door decides who inherits the earth.
  Opening the First Door needs three **Registrar Seals**, which are scattered across the map in faction hands. This is the
  go-anywhere main quest: the seals can be collected in any order, by any method.
- The six factions each want the Second Door: Directorate to command it, Free Cities to sell it, Children of Ash to
  "ascend" through it, the Archive to study it, Scrap Kings to strip it, the Roots to bury it forever.
- Endings: restoration of civilization, military dictatorship, mutant civilization, scientific rule, independent
  settlements, ecological restoration, player-controlled empire, complete collapse, and a hidden ending (the player trades
  places with the Echo).
- Recurring motifs: stopped clocks, 03:17, bureaucratic politeness of VIGIL ("Your absence has been noted"), paper forms.

## World

16 regions on a 1200 x 1000 km map: 01 The Iron Basin (start), 02 The Drowned Coast, 03 The Glass Heath, 04 The Berlin
Hollows, 05 The Elbe March, 06 The Salt Kingdoms, 07 The Black Forest, 08 The Rhine Republics, 09 The Bavarian Dead Zone,
10 The Alpine Vaults, 11 The Bohemian Ring, 12 The Amber Railway, 13 The Sunken Lowlands, 14 The Red Orchard,
15 The Ash Plains, 16 The Silent District. Full-game targets: 160 authored locations, 32 settlements, 48 dungeons.
Travel: walking, caravans, motorcycles, repaired cars, armoured vehicles, trains, boats (fuel, maintenance, upgrades).

Factions: **The Iron Directorate** (authoritarian military), **The Free Cities** (merchant alliance), **The Children of
Ash** (worship mutation), **The Archive** (secretive scientists), **The Scrap Kings** (smugglers, mercenaries, raiders),
**The Roots** (ecological movement). Each: headquarters, leaders, internal conflict, quests, gear, attitude to mutations.

Companions (max two active; solo play fully supported): **Mara Voss** (former military surgeon, first companion, met in
Eisenheim), **Elias Reed** (marksman), **Pip** (malfunctioning municipal robot), **Oren** (intelligent mutated
historian), **Brass** (loyal rescue dog), **Ada Flint** (former gang leader).

Bosses: The Hollow King, The Foreman, The Mother Below, The Last Commander, The Choir, The Glass Walker. Wherever it
fits, a boss can be negotiated with, disabled, deceived or bypassed.

## Character rules

Attributes 1 to 10: Strength STR, Perception PER, Endurance END, Charisma CHA, Intelligence INT, Agility AGI, Luck LCK,
Willpower WIL. INT 3 or lower unlocks dumb dialogue; high INT gives scientific solutions; high CHA can end conflicts by talk.

19 skills (ids): pistols, rifles, heavy, energy, melee, unarmed, stealth, lockpicking, pickpocket, medicine, science,
engineering, survival, persuasion, intimidation, trading, computing, explosives, animals.

Perk examples: Gunslinger, Silent Predator, Master Mechanic, Silver Tongue, Wasteland Doctor, Lucky Survivor, Lone
Wanderer, Scavenger, Mutation Specialist, Beast Whisperer, Heavy Weapons Expert, Radiation Survivor.

Rarities: common (gray), uncommon (green), rare (blue), epic (purple), legendary (orange), unique (gold).

## Mutations (24, six categories; each has an advantage AND a real drawback)

Two active slots at start, up to four. Several stages each and two alternative final specializations, stability,
incompatibilities, synergies, visible changes, NPC reactions. The whole game can be finished with zero mutations.

- Physical: **Ironhide** (+25% physical resistance / movement costs more AP), **Hollow Bones** (faster / +30% blunt damage
  taken), **Tendon Coil** (jump gaps and obstacles / exhaustion after), **Siege Muscles** (+40% carry / aimed attacks cost more AP)
- Sensory: **Nightglass Eyes** (see in darkness / worse aim in daylight), **Echo Sense** (sense enemies behind thin walls /
  reveals you), **Scent Reader** (track wounded and hidden / weak in smoke), **Future Twitch** (preview first enemy action /
  fewer starting AP)
- Survival: **Gill Lungs** (breathe underwater / less stamina in dry heat), **Filter Blood** (+70% poison resistance / meds
  weaker), **Sunskin** (regenerate in sunlight / weak to energy weapons), **Cold Heart** (immune to cold / weak to heat)
- Regeneration: **Rapid Knit** (5% health per combat round / -15% max health), **Spare Heart** (survive one lethal hit per
  rest / lower initiative), **Scar Memory** (adapt to last damage type / weaker to others), **Bone Bloom** (auto-heal one limb
  injury per rest / less equipment capacity)
- Bioelectric: **Arc Nerves** (disable machines / more electric damage taken), **Static Veil** (cameras see you less / friendly
  electronics work worse), **Living Battery** (power devices without cells / costs health), **Magnetic Grip** (pull metal objects /
  metal traps hit harder)
- Mental: **Choir Link** (speak with some mutated creatures / weak to psychic attacks), **Borrowed Voice** (imitate people you
  met / heavy reputation loss when discovered), **Shared Pain** (absorb part of companions' damage / it ignores your armour),
  **Quiet Mind** (resist fear and manipulation / smaller companion morale bonuses)

## Dungeons

Types: military bunkers, hospitals, power plants, research facilities, underground cities, mutant nests, flooded subways,
prisons, radioactive caves, factories, mines, government vaults, laboratories, mutated forests, mechanical complexes,
forgotten train stations. Tiers: 1 Abandoned, 2 Dangerous, 3 Contaminated, 4 Extreme, 5 Nightmare. Small 1 to 2 floors,
medium 3 to 5, legendary 6 to 10. Major dungeons: several entrances, secret rooms, locked doors, alternative routes for
different builds (Gill Lungs: flooded tunnels; Tendon Coil: broken bridges; engineering: restore machines; stealth: bypass
patrols; diplomacy: negotiate; combat: fight), puzzles, traps, terminals, lore, mini-bosses, shortcuts, persistence.
No dungeon may require a mutation.

## Roadmap (phases of the owner's brief)

1 Core foundation (menu, character creation, movement, camera, inventory, basic combat, save/load, interaction).
2 Playable first region (Eisenheim, trading settlement, NPCs, dialogue, merchants, three interconnected quests, first
companion, world map). 3 Mutations. 4 Dungeons (first three-floor dungeon, procedural generation, puzzles, bosses).
5 World expansion (regions, vehicles, factions, events, survival, economies, companions). 6 Full game. 7 Polish.
The honest status of each phase lives in `docs/ROADMAP.md`.
