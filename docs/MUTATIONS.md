# Mutations

Content and balance of the 25 mutations (agent A09, on the system built by A08). The rules live in
`scripts/systems/mutations.gd` (its header documents the data schema), the content in `data/mutations.json`,
`data/items/mutagens.json`, `data/statuses/mutations.json` and `data/loot/mutagens.json`. The whole game can be
finished without a single mutation; nothing here is required anywhere.

Evidence for the numbers in this file: `tests/t_mutation_content.gd` (content, costs, sources, fight simulation,
clinic) and `tests/t_mutations.gd` (A08, the system). Run one with
`timeout 300 ~/tools/godot --headless --path . -- --test=t_mutation_content [--only=sim] [--reps=60] [--table=1]`.

## Rules in short

- **Slots.** Two mutations can be awake at the start, four at most: +1 when the first mutation is fully grown,
  +1 from the perk Wider Vessel (level 10, Willpower 7, needs Mutation Specialist) or the trait Ash-Touched (only
  in saves from before the starting mutations).
  A mutation you carry but have no slot for sleeps; waking one takes an hour.
- **Stages.** Every mutation has three stages and grows through use (100 and 300 growth). Growth is not a choice,
  so a stage never makes the drawback worse and never buys it off: the drawback is the same number at all three
  stages (tested for all 25).
- **Final shapes.** At stage 3 you choose one of two shapes, once. One of them deepens the gift, usually at a price;
  at most one of them softens the drawback (tested), and it never removes the cost entirely except for Ironhide's
  Supple Plate, which pays with 10 points of the resistance itself.
- **Stability.** 100 + 2 x Willpower, minus the instability of every awake mutation and 5 for each stage above the
  first. Below 60 strained (-3 to hit), below 40 unstable (-8 to hit, Charisma -1, spasms, breakdowns), below 20
  coming apart. Measured on a Willpower 5 character with everything at stage 3 and no perks: the worst legal pair
  sits at exactly 60 (stable), the best legal triple without Quiet Mind at 51 (strained), the best legal set of
  four at 49 and only with Quiet Mind in it. Two grown mutations are carried, a third always strains, four cost
  perks (Mutation Specialist +10 each) or a stabiliser habit.
- **Synergies** are listed on both mutations under one name; the numbers are split between the two entries, so
  nothing is counted twice. **Incompatible** mutations cannot be awake together (nine pairs).
- **What shows.** Seven mutations are visible. A faction's people react to them (`mut_attitude` of the faction x
  visible weight): the Directorate and the Archive with fear, the Children of Ash, the Ashborn, the Roots and a
  few others with respect. On arriving in a faction's settlement the log carries one line a day about what they
  do when they see you (data key `notice`), and the dialogue window shows how the speaker takes it.
- **Offers.** A mutation is always offered, never forced. When the offer opens, the log carries the sensation
  (data key `offer`).

## Where mutations come from

| Source | Detail |
|---|---|
| Character creation | Up to two of the eight marked `"start": true` in the data, at stage 1 and awake: Tendon Coil, Nightglass Eyes, Scent Reader, Gill Lungs, Filter Blood, Cold Heart, Bone Bloom, Static Veil. The strong ones (and everything mental) have to be found. They replaced the starting traits (`scripts/ui/char_create.gd`). |
| Radiation | Crossing 200 / 400 / 600 / 800 rads offers a random mutation with a 35 / 50 / 65 / 80% chance (weights: `rad` in the tables below; the mental ones are rare). |
| Mutagen vials | `mutagen_raw` (any category), `mutagen_physical`, `_sensory`, `_survival`, `_regeneration`, `_bioelectric`, `_mental`. Using one offers a mutation of that category. 240 to 460 tokens. |
| Loot (share of rolls with a vial, 400 rolls each, seed fixed) | laboratory container 6.8%, lab-themed dungeon cache 9.2%, cave cache 2.2%, tier 4 cache 11.0%, tier 5 cache 21.5%, brute shaman 6.8%, Brute Field shaman's bundle 9.8%. Never in crates, lockers, desks, kitchens, civilian corpses or raider drops (tested). |
| Traders (share of restocks with a vial) | wandering apothecary 23.0% (she also buys them), caravans 14.2%, the Kreuzweg fixer 10.5%, the raider fence 7.8%. |
| Support items | `mut_stabilizer` (+25 stability for eight hours; doctors, apothecaries, medicine cabinets, labs), `mut_catalyst` (+40 growth, 25 rads; apothecary, labs). |
| People | The ordeal of the Children of Ash, and quests (A37) through `mutate('<id>')` and `mutagen('<cat>')`. |

## Getting rid of one

A surgeon cuts a mutation out for good: 150 tokens plus 100 for every stage, two hours on the table.
`mut_clinic(price_mult)` opens the mutations window in surgery mode. It is wired into

- every generic doctor (`generic_doctor`: "I want one of my changes cut out." in the hub, and a follow-up under
  "Do you treat the changed?"). Doctors who answer to the Children of Ash refuse: to the Ashen it is desecration.
- Mara Voss at her clinic in Eisenheim, at 80% of the price. As a companion on the road she refuses: no table,
  no boiled steel.

## Design notes

- Every mutation follows the brief: one clear gift, one drawback that is a number in the rules. `p_costs` in the
  test reads the drawback of all 25 on a real character at every stage and with both final shapes, and measures
  the six damage weaknesses on real hits (a hit of 20 becomes about 27; 29.7 for Choir Link's +40%).
- Changes to A08's first data pass that alter numbers: Hollow Bones stage 3 gives +1 action point and +1 more in
  the first round only (was +2 always: twice the level 8 perk Restless); Rapid Knit knits 5 / 5 / 6% (was 5 / 6 / 8%)
  and stops bleeding from stage 2; Dense Tissue softens the health penalty to 10% (was 8%); Calm Beat leaves -2
  initiative (was 0); the drawbacks of Nightglass Eyes, Future Twitch, Spare Heart and Scar Memory no longer
  shrink at stage 3; Scar Memory adapts 30 / 35 / 40% (was 45%); Siege Muscles also takes 10 points of Lockpicking
  and Pickpocket (Pack Mule gives them back); Purifier, Overload, Dead Zone, Surge, Bat and Bulwark now pay for
  their extra power; Stubborn Flesh no longer cancels Rapid Knit's health penalty. Instability was re-tiered
  between 6 and 15. Three incompatibilities are new (Ironhide x Sunskin, Tendon Coil x Siege Muscles, Rapid Knit x
  Scar Memory) and ten synergies.
- Not finished, and not claimed: **Gill Lungs** still crosses water only through the Dive ability; water tiles
  stay unwalkable because the shared path grid (`scripts/world/ext/pathing.gd`, A14) has one walkability for
  everybody. **Static Veil** works against machines' sight and aim in fights; cameras and alarm tripwires in
  dungeons (`scripts/world/ext/events.gd`, `scripts/systems/dungeon_events.gd`, A20) do not ask the mutation
  system. The offer window (`scripts/ui/windows/mutation_offer.gd`, A08) does not show the `offer` sentence
  itself; it appears in the log behind it.

## Balance: the fight simulation

`p_sim` in `tests/t_mutation_content.gd` plays fights on a stub battlefield with the real rules: `Rules.hit_chance`,
`Rules.roll_damage`, conditions, action points, and the real mutation hooks and abilities of `G.Mut`. The real
combat scene is timer-driven and too slow for thousands of fights. Simplifications: open ground, no cover, nobody
flees, no companions, no aimed shots, both sides use simple tactics (shoot or close in, reload, a medkit below
40% health, two medkits a fight; abilities are used when they have a sensible target). Spare Heart and Bone Bloom
are fresh only in every third fight (one rest per three fights).

Characters: level 10, weapon skill 95 on the unchanged body, five perks, reinforced leather and a helmet.
Rifle: carbine, Long Eye 2, Hard to Kill 2, Restless. Sabre: scrap sword, Edgework 2, Hard to Kill 2, Restless.
Two-mutation builds use the two free slots, both mutations at stage 3 with a final shape. Four-mutation builds pay
for the fourth slot: Mutation Specialist and Wider Vessel instead of two combat perks, and Willpower 7 taken from
two other attributes; they fight at stability 26 to 34 (unstable: -8 to hit, spasms).

Eight fights: brute warband (clubs, a shaman), four Directorate rifles at noon, a machine patrol (energy fire),
a lurker pack at night, shamans and stone hurlers in ashfall, an ash bear with hounds, two stalker units
(electric), four shotguns at arm's length.

Measured with `--only=sim --reps=60` (7200 fights, seed 31703). Each cell: fights won % / mean health left %
(a defeat counts as 0). "stab" is the stability the build fights at.

| Build | stab | warband | rifles | drones | pack | fire | bear | stalkers | ambush | mean |
|---|---|---|---|---|---|---|---|---|---|---|
| Rifle, unchanged | 100 | 95/55 | 100/57 | 88/42 | 73/30 | 100/76 | 83/42 | 88/51 | 100/82 | 91/54 |
| Rifle: Hollow Bones + Future Twitch | 62 | 100/61 | 100/61 | 100/62 | 93/51 | 100/78 | 98/62 | 100/76 | 100/80 | 99/66 |
| Rifle: Rapid Knit + Spare Heart | 60 | 100/72 | 100/75 | 90/67 | 92/51 | 100/98 | 97/60 | 92/60 | 100/99 | 96/73 |
| Rifle: Ironhide + Scent Reader | 65 | 100/61 | 100/65 | 88/45 | 98/54 | 100/67 | 97/57 | 95/54 | 100/90 | 97/62 |
| Rifle: Arc Nerves + Magnetic Grip | 63 | 98/58 | 98/56 | 82/39 | 70/28 | 100/75 | 83/40 | 83/50 | 100/78 | 89/53 |
| Rifle: Nightglass Eyes + Choir Link | 64 | 95/52 | 100/55 | 90/43 | 98/77 | 100/72 | 98/87 | 88/45 | 100/83 | 96/64 |
| Rifle: Hollow, Twitch, Knit, Heart (4) | 26 | 100/75 | 100/81 | 95/75 | 85/45 | 100/97 | 93/57 | 100/71 | 100/100 | 97/75 |
| Rifle: Ironhide, Scent, Arc, Grip (4) | 32 | 98/61 | 98/59 | 52/25 | 75/29 | 100/63 | 85/43 | 82/49 | 100/78 | 86/51 |
| Sabre, unchanged | 100 | 97/57 | 97/49 | 80/37 | 100/56 | 100/63 | 98/58 | 92/55 | 100/72 | 95/56 |
| Sabre: Ironhide + Siege Muscles | 64 | 100/77 | 100/65 | 95/50 | 100/85 | 100/68 | 100/83 | 100/69 | 100/89 | 99/73 |
| Sabre: Hollow Bones + Tendon Coil | 66 | 100/62 | 100/63 | 95/53 | 100/58 | 100/84 | 100/61 | 92/55 | 100/86 | 98/65 |
| Sabre: Rapid Knit + Spare Heart | 60 | 100/84 | 100/72 | 95/66 | 100/63 | 100/94 | 100/67 | 100/73 | 100/98 | 99/77 |
| Sabre: Scar Memory + Bone Bloom | 66 | 100/61 | 100/57 | 100/55 | 100/65 | 100/68 | 100/61 | 100/65 | 100/79 | 100/64 |
| Sabre: Ironhide, Siege, Scar, Bloom (4) | 34 | 100/80 | 100/77 | 100/54 | 100/85 | 100/69 | 100/86 | 100/66 | 100/94 | 100/76 |
| Sabre: Hollow, Coil, Twitch, Knit (4) | 30 | 100/90 | 100/88 | 93/79 | 100/68 | 100/99 | 100/73 | 97/79 | 100/99 | 99/84 |

Gain in mean health left over the unchanged build of the same weapon, and the best and the worst single fight:

| Build | mean | best | worst |
|---|---|---|---|
| Rifle: Hollow Bones + Future Twitch | +12.2 | +25.0 stalkers | -1.8 ambush |
| Rifle: Rapid Knit + Spare Heart | +18.7 | +25.4 drones | +9.6 stalkers |
| Rifle: Ironhide + Scent Reader | +7.5 | +24.5 pack | -8.8 fire |
| Rifle: Arc Nerves + Magnetic Grip | -1.2 | +2.1 warband | -3.7 ambush |
| Rifle: Nightglass Eyes + Choir Link | +9.9 | +47.1 pack | -6.3 stalkers |
| Rifle: four (Hollow, Twitch, Knit, Heart) | +21.0 | +33.0 drones | +15.3 bear |
| Rifle: four (Ironhide, Scent, Arc, Grip) | -3.7 | +5.0 warband | -17.0 drones |
| Sabre: Ironhide + Siege Muscles | +17.2 | +28.6 pack | +5.3 fire |
| Sabre: Hollow Bones + Tendon Coil | +9.2 | +21.0 fire | 0.0 stalkers |
| Sabre: Rapid Knit + Spare Heart | +21.1 | +31.2 fire | +7.0 pack |
| Sabre: Scar Memory + Bone Bloom | +8.0 | +18.1 drones | +2.9 bear |
| Sabre: four (Ironhide, Siege, Scar, Bloom) | +20.4 | +29.1 pack | +6.1 fire |
| Sabre: four (Hollow, Coil, Twitch, Knit) | +28.5 | +41.8 drones | +12.1 pack |

What the numbers support, and what they do not:

- **Never required: supported.** The unchanged rifle wins 91% of all fights and the unchanged sabre 95%; in every
  one of the eight fights at least one of the two wins 88% or more.
- **Strong: supported.** Two mutations add 11.4 points of health left on average, four add 16.5. Eleven of the
  thirteen changed builds do better on average than the unchanged one.
- **Four are not simply better than two: supported.** Four mutations cost two perks, two attribute points and
  fight unstable; the gain over two is 5 points, and the four-mutation controller build is worse than no mutation.
- **Never strictly better: only partly supported by the fights.** Four builds are clearly worse than the unchanged
  build in at least one fight (Ironhide + Scent Reader in fire and ash, Nightglass + Choir Link against machines
  by day, both Arc Nerves + Magnetic Grip builds), three are level with it somewhere. But six of thirteen are ahead
  by more than 5 points in all eight fights: every build that carries **Rapid Knit**, and the sabre in **Ironhide
  with Siege Muscles**. Rapid Knit's 5% a round against -15% health are the brief's numbers; they pay for
  themselves in any fight longer than three rounds, and these fights last six to twelve. Siege Muscles has no cost
  a sabre feels in a plain fight (aimed attacks, Lockpicking, Pickpocket). For these builds the price lies outside
  the fight: stability (a Rapid Knit pair sits at exactly 60, so any third mutation strains), slots, hunger with
  Surge, Stealth -10 with Bulwark, what a visible weight of 3 does to people's faces, and the three mutations
  each of them locks out. If Rapid Knit should also be a trade-off inside long fights, it needs a rule change in
  `scripts/systems/mutations.gd` (for example: 5% of the health you are missing, or no knitting in a round in
  which you were hit), not another number.
- The cost of every single mutation is proven separately on the rules (`p_costs`, all 25, every stage, both
  shapes).

The default test run uses 20 fights per cell (2400 fights, about 45 seconds) and asserts the robust parts of the
above: the unchanged builds win, two mutations help on average, no build gains more than 38 points (the strongest, the four-mutation sabre with Rapid Knit, measures +28 to +32 depending on the sample), four are not
twice as good as two, several builds have a clearly losing fight, and the group that is ahead everywhere does not
grow past seven.

## The mutations

## Physical

### Ironhide (`ironhide`)

| | |
|---|---|
| Advantage | +25% physical resistance, rising with every stage; later a damage threshold and thicker hide against clubs |
| Drawback | Every step costs 1 more action point |
| Instability | 14 (+5 per stage above the first) |
| Visible | Yes, weight 2: "Your skin has thickened into grey, overlapping plates." |
| People notice | Fear: "People look at your plated skin, and then at their children." Awe: "Somebody touches two fingers to their own cheek as you pass: the greeting for the plated." |
| Offer text | "Your skin itches from underneath, as if something down there were laying pavement." |
| Stage 1 | Hide. 25% physical resistance. |
| Stage 2 | Plates. 28% physical resistance, damage threshold 1, 10% blunt resistance. |
| Stage 3 | Carapace. 30% physical resistance, damage threshold 2, 15% blunt resistance. |
| Final shape: Bulwark (`bulwark`) | The plates fuse into one piece. +8% physical resistance, +2 damage threshold, and nothing knocks you down. You are slower off the mark and you clatter: initiative -3, Stealth -10. |
| Final shape: Supple Plate (`supple_plate`) | The plates learn to slide over each other. Steps cost what they used to; the hide gives up 10% of its physical resistance for it. |
| Synergy: Living Bulwark (with Siege Muscles) | Plate over muscle: +2 armour class, +1 damage threshold. |
| Incompatible | Hollow Bones, Sunskin |
| Grows | Grows when blades, bullets and clubs land on you. |
| Radiation weight | 1 |

### Hollow Bones (`hollow_bones`)

| | |
|---|---|
| Advantage | +1 action point, 15% faster on foot, harder to hit |
| Drawback | +30% blunt damage taken |
| Instability | 13 (+5 per stage above the first) |
| Visible | No |
| Offer text | "For a moment you weigh nothing at all. You knock on your shin and it rings like a pipe." |
| Stage 1 | Light frame. +1 action point, +2 armour class, you run 15% faster. |
| Stage 2 | Bird bones. +1 action point, +3 armour class, +2 initiative. |
| Stage 3 | Wind-boned. +1 action point and another in the first round of a fight, +4 armour class, +3 initiative. |
| Final shape: Sprinter (`sprinter`) | Everything spent on the start: +1 more action point in the first round, +2 initiative, another 15% faster on foot. The bones thin further: blunt damage hurts another 10% more. |
| Final shape: Reinforced Lattice (`lattice`) | Struts grow across the hollows. The blunt penalty falls to +10%, and +1 armour class. |
| Synergy: Grasshopper (with Tendon Coil) | Light bones on wound springs: leap 1 hex farther, +1 armour class. |
| Synergy: Quicksilver (with Future Twitch) | You know where the blow will land and weigh too little to be there: +2 armour class. |
| Incompatible | Ironhide, Bone Bloom |
| Grows | Grows with every round you spend in a fight. |
| Radiation weight | 1 |

### Tendon Coil (`tendon_coil`)

| | |
|---|---|
| Advantage | Leap over gaps, obstacles and people; later quicker off the mark |
| Drawback | Winded for two rounds after every leap (-2 action points), and every leap tires you |
| Instability | 11 (+5 per stage above the first) |
| Visible | No |
| Offer text | "The backs of your knees draw tight, until standing still takes an effort." |
| Stage 1 | Coiled. Leap up to 3 hexes. |
| Stage 2 | Sprung. Leap up to 4 hexes. +1 armour class. |
| Stage 3 | Loaded. Leap up to 5 hexes, ready again a round sooner. +1 armour class, +2 initiative. |
| Ability | Leap (3 AP, cooldown [3, 3, 2]): Jump to a free hex in reach, over anything lower than a wall. You land winded. |
| Final shape: Pouncer (`pouncer`) | Land next to an enemy and your next melee blow this turn deals 50% more damage. You still pay for the jump afterwards. |
| Final shape: Long Leap (`long_leap`) | +2 hexes of range. Hops of 3 hexes or less no longer wind you. |
| Synergy: Grasshopper (with Hollow Bones) | Light bones on wound springs: leap 1 hex farther, +1 armour class. |
| Incompatible | Siege Muscles |
| Grows | Grows with every leap. |
| Radiation weight | 1 |

### Siege Muscles (`siege_muscles`)

| | |
|---|---|
| Advantage | +40% carry capacity, harder melee blows |
| Drawback | Aimed attacks cost 1 more action point; Lockpicking and Pickpocket -10 |
| Instability | 12 (+5 per stage above the first) |
| Visible | Yes, weight 1: "Your shoulders and forearms are swollen with corded muscle." |
| People notice | Fear: "Eyes go to your arms, and then to the nearest door." Awe: "A stranger nods at your shoulders the way people nod at a good wall." |
| Offer text | "Your sleeves are tight. They were not tight this morning." |
| Stage 1 | Corded. +40% carry capacity, +2 melee damage. |
| Stage 2 | Slabbed. +50% carry capacity, +3 melee damage, Heavy Weapons +5. |
| Stage 3 | Siege-built. +60% carry capacity, +4 melee damage, Heavy Weapons +10, Strength +1. |
| Final shape: Pack Mule (`pack_mule`) | Strength that has learned patience. Another +30% carry capacity, and your hands are steady enough for locks and pockets again. |
| Final shape: Breaker (`breaker`) | Strength with nowhere else to go. +3 melee damage and 15% more damage with melee weapons and fists. |
| Synergy: Living Bulwark (with Ironhide) | Plate over muscle: +2 armour class, +1 damage threshold. |
| Synergy: Battering Ram (with Bone Bloom) | Bone knuckles on a siege arm: +1 melee damage, fists hit 10% harder. |
| Incompatible | Tendon Coil |
| Grows | Grows with every melee blow you land. |
| Radiation weight | 1 |


## Sensory

### Nightglass Eyes (`nightglass_eyes`)

| | |
|---|---|
| Advantage | See in darkness: no aiming penalty in the dark, longer sight, your own night light |
| Drawback | Worse aim in bright daylight (-12 to hit) |
| Instability | 12 (+5 per stage above the first) |
| Visible | Yes, weight 2: "Your eyes are black from lid to lid and throw back lamplight." |
| People notice | Fear: "Nobody meets your black eyes for longer than a breath." Awe: "Somebody lifts a lamp to watch your eyes throw it back, and smiles." |
| Offer text | "The lamp hurts to look at. The shadows have started to show you their corners." |
| Stage 1 | Wide pupils. Darkness no longer spoils your aim. +2 sight. |
| Stage 2 | Black glass. +3 sight, +2% critical chance. |
| Stage 3 | Nightglass. +4 sight, +4% critical chance. |
| Final shape: Owl (`owl`) | The eyes give up on day altogether. +3 sight and +3% critical chance; daylight costs another 6 points of aim. |
| Final shape: Shutter Lids (`shutter_lids`) | A second lid that closes against glare. The daylight penalty shrinks by 8. |
| Synergy: Bat Country (with Echo Sense) | Eyes and ears agree about the dark: +2 sight, the pulse reaches 2 hexes farther. |
| Synergy: Night Hunter (with Scent Reader) | You see it and smell it before it knows you are there: +10% damage from hiding, Stealth +5. |
| Incompatible | Sunskin |
| Grows | Grows in the dark: fighting at night, hours spent underground. |
| Radiation weight | 1 |

### Echo Sense (`echo_sense`)

| | |
|---|---|
| Advantage | Pulse: sense every creature nearby, through walls and roofs; sensed enemies are easier to hit |
| Drawback | The pulse reveals you to everything it finds, and you are easier to hit while it rings |
| Instability | 14 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You cough, and the room coughs back in more detail than it should." |
| Stage 1 | Click. Pulse reaches 8 hexes. +1 initiative. |
| Stage 2 | Chirp. Pulse reaches 11 hexes. +2 initiative. |
| Stage 3 | Sounding. Pulse reaches 14 hexes and lingers a round longer. +3 initiative, +1 armour class. |
| Ability | Pulse (2 AP, cooldown 4): Marks every creature in range for a few rounds. Everything hostile in range learns where you are. |
| Final shape: Bat (`bat`) | Louder. +4 hexes of reach and the marks last a round longer. So does the echo that gives you away. |
| Final shape: Whisper Pulse (`whisper_pulse`) | A pulse nobody else can feel: it no longer reveals you. Its reach shrinks by 3 hexes. |
| Synergy: Bat Country (with Nightglass Eyes) | Eyes and ears agree about the dark: +2 sight, the pulse reaches 2 hexes farther. |
| Incompatible | none |
| Grows | Grows with every pulse that finds something. |
| Radiation weight | 1 |

### Scent Reader (`scent_reader`)

| | |
|---|---|
| Advantage | Hunt the wounded: +15% damage against bleeding or badly hurt targets. Read the Air finds the living, the hurt and the dead |
| Drawback | Nose-blind in ash, storm and fire: Perception -2, -5 to hit, no bonus, no reading |
| Instability | 11 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You can smell the iron in your own blood and, under it, somebody else's." |
| Stage 1 | Keen. +15% damage against the wounded. Survival +10. |
| Stage 2 | Tracker. +20% damage against the wounded. Survival +15. |
| Stage 3 | Blood-reader. +25% damage against the wounded. Survival +20, +2% critical chance. |
| Ability | Read the Air (2 AP, cooldown 5): Finds every living creature and every body worth searching in range, and marks the wounded. Silent. |
| Final shape: Bloodhound (`bloodhound`) | The nose of something that finishes what it starts: another +10% damage against the wounded and +3% critical chance. |
| Final shape: Forager (`forager`) | The nose of something that would rather eat than fight: Survival +15 and better luck with loot. |
| Synergy: Patient Predator (with Future Twitch) | You know where it hurts and when it will move: +4% critical chance. |
| Synergy: Night Hunter (with Nightglass Eyes) | You see it and smell it before it knows you are there: +10% damage from hiding, Stealth +5. |
| Incompatible | none |
| Grows | Grows when you hurt the already wounded, and when you read the air. |
| Radiation weight | 1 |

### Future Twitch (`future_twitch`)

| | |
|---|---|
| Advantage | The first attack against you in every fight misses. Foresee an enemy to slip its next attack too |
| Drawback | 2 fewer action points in the first round of every fight |
| Instability | 15 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You flinch. A second later the thing you flinched at happens." |
| Stage 1 | Flinch. The first attack against you in a fight misses. |
| Stage 2 | Half a second. As before; Foresee is ready a round sooner, +1 armour class. |
| Stage 3 | Whole second. The first two attacks against you miss. +2 armour class. |
| Ability | Foresee (2 AP, cooldown [5, 4, 4]): Read one enemy's next move. Its next attack against you misses. |
| Final shape: Riposte (`riposte`) | You use what you saw. After you slip a foreseen attack, your next attack against that enemy gets +25 to hit. |
| Final shape: Long Sight (`long_sight`) | You learn to wait for the moment instead of flinching at it: you lose only 1 action point in the first round, and +4 initiative. |
| Synergy: Patient Predator (with Scent Reader) | You know where it hurts and when it will move: +4% critical chance. |
| Synergy: Quicksilver (with Hollow Bones) | You know where the blow will land and weigh too little to be there: +2 armour class. |
| Incompatible | none |
| Grows | Grows with every attack you saw coming. |
| Radiation weight | 0.7 |


## Survival

### Gill Lungs (`gill_lungs`)

| | |
|---|---|
| Advantage | Breathe underwater: Dive from one shore to another through any water in reach; later the gills close against gas and spores |
| Drawback | Dry heat: under a clear midday sky, away from water, you lose 1 action point and thirst 40% faster |
| Instability | 9 (+5 per stage above the first) |
| Visible | Yes, weight 1: "Three pale slits open and close along each side of your neck." |
| People notice | Fear: "A hand goes to a throat when the slits in your neck open." Awe: "A child counts the slits in your neck out loud, and nobody hushes her." |
| Offer text | "Your neck itches along three lines on each side. Your mouth tastes of river." |
| Stage 1 | Slits. Dive through up to 6 hexes of water. |
| Stage 2 | Gills. Dive through up to 9 hexes of water. Survival +5, +10% poison resistance. |
| Stage 3 | Deep lungs. Dive through up to 12 hexes of water. Survival +10, +20% poison resistance. |
| Ability | Dive (3 AP, cooldown 2): Standing at the water's edge: swim under the surface to any free shore hex the water reaches. |
| Final shape: Deep Diver (`deep_diver`) | You stop thinking of the surface as home. +6 hexes of water, and outside a fight you come up unseen, already sneaking. |
| Final shape: Moist Skin (`moist_skin`) | Your skin holds water. Dry heat no longer troubles you unless you are already thirsty. |
| Synergy: Pond Life (with Sump Gut) | You drink where you dive: thirst grows 10% slower, Survival +5. |
| Synergy: Brackish (with Filter Blood) | You can live on water nothing else would touch: thirst grows 20% slower, +5% poison resistance. |
| Incompatible | none |
| Grows | Grows with every dive and every hex swum. |
| Radiation weight | 1 |

### Filter Blood (`filter_blood`)

| | |
|---|---|
| Advantage | +70% poison resistance; later radiation resistance and full immunity to poisoning |
| Drawback | Medicine heals 30% less |
| Instability | 10 (+5 per stage above the first) |
| Visible | No |
| Offer text | "A dull ache under the ribs, on the wrong side for a liver. The water tastes cleaner than it is." |
| Stage 1 | Strainer. +70% poison resistance. |
| Stage 2 | Second liver. +80% poison resistance, +10 radiation resistance. |
| Stage 3 | Clean blood. +85% poison resistance, +15 radiation resistance. You cannot be poisoned at all. |
| Final shape: Purifier (`purifier`) | The filter stops asking what a thing is before it throws it out: immune to nausea and infection, +10 radiation resistance. Medicine heals another 10% less. |
| Final shape: Selective Filter (`selective_filter`) | The filter learns to let medicine through. The penalty falls to 10%. |
| Synergy: Brackish (with Gill Lungs) | You can live on water nothing else would touch: thirst grows 20% slower, +5% poison resistance. |
| Synergy: Clean Restart (with Spare Heart) | The second heart starts on clean blood: you come back with 10% more health, +5 radiation resistance. |
| Incompatible | none |
| Grows | Grows when poison is in you, and slowly with time. |
| Radiation weight | 1 |

### Sump Gut (`sump_gut`)

| | |
|---|---|
| Advantage | Drink dirty water without illness or radiation, from a bottle or straight from any shore; later even glowing water, and foul water heals |
| Drawback | Clean drinks quench only half as much |
| Instability | 8 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You have been looking at a puddle for some time now. It looks back like supper." |
| Stage 1 | Ditch stomach. Dirty water and rainwater are harmless. Glowing water cannot make you ill and leaves half its radiation. |
| Stage 2 | House guest. Glowing water is harmless too. Foul water quenches 25% more. |
| Stage 3 | Sump. Foul water quenches 50% more, and every drink of it heals 5 health. |
| Ability | Drink (outside fights, cooldown 10): Standing at the water's edge: kneel down and drink your fill, whatever is in it. |
| Final shape: Pond Soup (`pond_soup`) | Foul water also takes the edge off your hunger. Clean drinks quench another 20% less. |
| Final shape: Two Taps (`two_taps`) | Clean drinks quench only 15% less. |
| Synergy: Pond Life (with Gill Lungs) | You drink where you dive: thirst grows 10% slower, Survival +5. |
| Incompatible | none |
| Grows | Grows with every drink of foul water, as long as you are thirsty. |
| Radiation weight | 1 |

### Sunskin (`sunskin`)

| | |
|---|---|
| Advantage | Regenerate in sunlight, in and out of combat; later you need less food |
| Drawback | +30% energy damage taken |
| Instability | 13 (+5 per stage above the first) |
| Visible | Yes, weight 2: "Your skin has a green cast, darker where the sun reaches it." |
| People notice | Fear: "Somebody mutters about mould when the green of your skin catches the light." Awe: "An old woman tells you the green suits you, and means it." |
| Offer text | "The back of your hand has a green cast. It feels good where the light falls on it." |
| Stage 1 | Green cast. In sunlight: 3% health per combat round, 5 health per hour. |
| Stage 2 | Leaf-skin. In sunlight: 4% per round, 7 per hour. Hunger grows 10% slower. |
| Stage 3 | Sunskin. In sunlight: 5% per round, 9 per hour. Hunger grows 20% slower. |
| Final shape: Canopy (`canopy`) | The skin learns to make do. Cloud, fog and lamplight feed you too, at half strength. Hunger grows another 15% slower. |
| Final shape: Mirror Skin (`mirror_skin`) | The green takes on a sheen. The energy penalty falls to +10%. |
| Synergy: Green Wound (with Rapid Knit) | Two kinds of healing in one skin: +2 regeneration. |
| Incompatible | Nightglass Eyes, Ironhide |
| Grows | Grows whenever the sun closes a wound, and with hours spent under it. |
| Radiation weight | 1 |

### Cold Heart (`cold_heart`)

| | |
|---|---|
| Advantage | Immune to cold; from the second stage, steadier hands for aimed shots |
| Drawback | +30% fire damage taken |
| Instability | 10 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Your pulse slows until you count it to be sure. Your breath has stopped smoking in the cold." |
| Stage 1 | Cool blood. Cold cannot hurt you. |
| Stage 2 | Slow pulse. A steady hand: aimed attacks lose 10% of their penalty. |
| Stage 3 | Cold heart. Aimed attacks lose 15% of their penalty. Hunger grows 15% slower. |
| Final shape: Winter Blood (`winter_blood`) | Colder still. Cold flesh bruises less: +5% resistance to everything. Fire hurts another 10% more. |
| Final shape: Banked Embers (`banked_embers`) | You keep a little warmth in reserve. The fire penalty falls to +10%. |
| Synergy: Glacier (with Quiet Mind) | Nothing in you hurries: +2 initiative, +2% critical chance. |
| Incompatible | Rapid Knit |
| Grows | Grows with cold shrugged off, and with nights spent under the open sky. |
| Radiation weight | 1 |


## Regeneration

### Rapid Knit (`rapid_knit`)

| | |
|---|---|
| Advantage | Regain 5% of your health every combat round; later wounds stop bleeding by themselves |
| Drawback | -15% maximum health |
| Instability | 15 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You pick at a scab and find nothing under it. You are hungry in a way that has nothing to do with food." |
| Stage 1 | Quick scab. 5% health per combat round, +1 regeneration. |
| Stage 2 | Closing flesh. 5% health per combat round, +2 regeneration. You cannot bleed. |
| Stage 3 | Rapid knit. 6% health per combat round, +3 regeneration. You cannot bleed. |
| Final shape: Surge (`surge`) | Below a quarter of your health the knitting doubles. The fuel has to come from somewhere: hunger grows 25% faster. |
| Final shape: Dense Tissue (`dense_tissue`) | The flesh learns to finish what it starts. The health penalty falls to 10%. |
| Synergy: Green Wound (with Sunskin) | Two kinds of healing in one skin: +2 regeneration. |
| Synergy: Stubborn Flesh (with Spare Heart) | A body that refuses on two counts: +5 maximum health, +1 regeneration. |
| Synergy: Burden Bearer (with Shared Pain) | What you carry for others closes as fast as what you carry for yourself: shared pain is cut by another 10%, +1 regeneration. |
| Incompatible | Cold Heart, Scar Memory |
| Grows | Grows every round in which it closes a wound. |
| Radiation weight | 1 |

### Spare Heart (`spare_heart`)

| | |
|---|---|
| Advantage | Survive one lethal hit per rest |
| Drawback | Initiative -4 |
| Instability | 15 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Something beats low on your right side, out of step with the rest of you." |
| Stage 1 | Idle heart. One lethal hit per rest leaves you standing at 20% health. |
| Stage 2 | Ready heart. You come back at 30% health. +4 maximum health. |
| Stage 3 | Spare heart. You come back at 40% health, and the new pulse flushes bleeding and poison. +8 maximum health. |
| Final shape: Twin Engine (`twin_engine`) | Both hearts can fail once each: two saves per rest. They agree on even less: initiative drops by another 2. |
| Final shape: Calm Beat (`calm_beat`) | The hearts fall into step. The initiative penalty shrinks to -2. |
| Synergy: Stubborn Flesh (with Rapid Knit) | A body that refuses on two counts: +5 maximum health, +1 regeneration. |
| Synergy: Clean Restart (with Filter Blood) | The second heart starts on clean blood: you come back with 10% more health, +5 radiation resistance. |
| Incompatible | none |
| Grows | Grows most when it saves your life; a little with every rest and every round fought. |
| Radiation weight | 0.8 |

### Scar Memory (`scar_memory`)

| | |
|---|---|
| Advantage | -30% damage from the kind of damage that hit you last |
| Drawback | +12% damage from every other kind |
| Instability | 13 (+5 per stage above the first) |
| Visible | Yes, weight 1: "Your scars are thick and pale and cover you like a map." |
| People notice | Fear: "People read your scars and decide not to ask." Awe: "Your scars get a slow, respectful look. Here they count as a record." |
| Offer text | "An old scar aches. Then all of them do, one after another, like a roll-call." |
| Stage 1 | Ledger. -30% from the last damage type, +12% from the others. |
| Stage 2 | Grudge. -35% from the last damage type, +12% from the others. +3 maximum health. |
| Stage 3 | Long memory. -40% from the last damage type, +12% from the others. +6 maximum health. |
| Final shape: Deep Scars (`deep_scars`) | The ledger grows a second column: the last two kinds of damage are both remembered. Everything else still gets in. |
| Final shape: Thick Callus (`thick_callus`) | One even layer of scar over everything. No more penalty against the other kinds; the adaptation itself is 10 points weaker. |
| Synergy: Old Wounds (with Bone Bloom) | Scar over new bone: +1 damage threshold, and the bloom saves one more limb per rest. |
| Incompatible | Rapid Knit |
| Grows | Grows every time a remembered kind of damage hits you again. |
| Radiation weight | 1 |

### Bone Bloom (`bone_bloom`)

| | |
|---|---|
| Advantage | Once per rest a crippling limb injury simply does not take; a rest mends one crippled limb |
| Drawback | -20% carry capacity |
| Instability | 11 (+5 per stage above the first) |
| Visible | Yes, weight 2: "Pale ridges of new bone stand out along your forearms and collar." |
| People notice | Fear: "A man crosses the road rather than pass the bone standing out of your arms." Awe: "Somebody asks, politely, whether the bone hurts." |
| Offer text | "There is a hard ridge under the skin of your forearm that was not there yesterday." |
| Stage 1 | Bud. One crippling injury per rest is shrugged off. |
| Stage 2 | Bloom. Two per rest. Bone knuckles: fists hit 10% harder. |
| Stage 3 | Full flower. Two per rest, +1 damage threshold, fists hit 15% harder. |
| Final shape: Antler Guard (`antler_guard`) | The growths come to points. Whoever strikes you in melee is cut for 2 to 4 damage. |
| Final shape: Light Frame (`light_frame`) | The bloom thins into a lattice. The carry penalty is halved. |
| Synergy: Old Wounds (with Scar Memory) | Scar over new bone: +1 damage threshold, and the bloom saves one more limb per rest. |
| Synergy: Battering Ram (with Siege Muscles) | Bone knuckles on a siege arm: +1 melee damage, fists hit 10% harder. |
| Incompatible | Hollow Bones |
| Grows | Grows when it saves a limb, when clubs land on you, and with rest. |
| Radiation weight | 1 |


## Bioelectric

### Arc Nerves (`arc_nerves`)

| | |
|---|---|
| Advantage | Arc: knock out a machine for two rounds, or shock the living |
| Drawback | +30% electric damage taken |
| Instability | 14 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Your fingertips prickle. The hair on your arms leans toward anything made of metal." |
| Stage 1 | Spark. Reach 4 hexes. Machines are out for 2 rounds. |
| Stage 2 | Arc. Reach 5 hexes. +10% damage against machines. |
| Stage 3 | Lightning hand. Reach 6 hexes. Machines are out for 3 rounds. +15% damage against machines. |
| Ability | Arc (4 AP, cooldown 4): A machine in reach is switched off for some rounds. A living target takes electric damage. Some devices react to it. |
| Final shape: Overload (`overload`) | You stop holding anything back. A machine you switch off also burns: three times the arc's damage. Lightning coming the other way hurts another 10% more. |
| Final shape: Grounded (`grounded`) | You learn to let lightning through instead of keeping it. The electric penalty falls to +10%. |
| Synergy: Closed Circuit (with Living Battery) | What you spend comes back around: the arc hits for 4 more, charges cost 20% less health. |
| Synergy: Storm Front (with Static Veil) | A field to blind them and a bolt to finish it: +15% damage against machines, and they aim 5 points worse at you. |
| Incompatible | none |
| Grows | Grows with every arc you throw. |
| Radiation weight | 1 |

### Static Veil (`static_veil`)

| | |
|---|---|
| Advantage | Machines see you at 60% of their range and aim 10 points worse at you; later the field bleeds off electric shocks |
| Drawback | -15 Energy Weapons and Computing, and machines on your side aim worse too |
| Instability | 10 (+5 per stage above the first) |
| Visible | No |
| Offer text | "A wristwatch you walk past stops. Something finer than sweat crawls over your skin." |
| Stage 1 | Crackle. Machines lose 40% of their sight against you and 10 points of aim. |
| Stage 2 | Haze. Machines lose 50% of their sight and 15 points of aim. +10% electric resistance. |
| Stage 3 | Veil. Machines lose 60% of their sight and 20 points of aim. +20% electric resistance. |
| Final shape: Dead Zone (`dead_zone`) | The field thickens. A hostile machine that starts its turn within 2 hexes of you loses 2 action points. Your own electronics like it even less: another -5 Energy Weapons and Computing. |
| Final shape: Tuned Field (`tuned_field`) | You learn where the field ends. The penalties to Energy Weapons and Computing fall to -5. |
| Synergy: Storm Front (with Arc Nerves) | A field to blind them and a bolt to finish it: +15% damage against machines, and they aim 5 points worse at you. |
| Synergy: Faraday (with Magnetic Grip) | Field inside field: +10% electric resistance, and metal traps bite 15 points less hard. |
| Incompatible | Living Battery |
| Grows | Grows whenever a machine tries to find you and fails. |
| Radiation weight | 1 |

### Living Battery (`living_battery`)

| | |
|---|---|
| Advantage | Charge: refill an energy weapon without cells, revive spent power cells, power dead devices |
| Drawback | Every charge costs health, and you burn food 20% faster |
| Instability | 11 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Your palms are warm and your tongue tastes of coins." |
| Stage 1 | Warm palms. One health for every two rounds charged. |
| Stage 2 | Live hands. Cheaper charges. Energy Weapons +5. |
| Stage 3 | Living battery. Cheaper again. Energy Weapons +10. |
| Ability | Charge (2 AP, cooldown 2): Powers the dead device you stand next to, else refills your energy weapon, else revives a spent power cell. Paid in health. |
| Final shape: Capacitor (`capacitor`) | You keep a little back. After a Charge your next attack deals 30% more damage. |
| Final shape: Trickle (`trickle`) | A thinner current does the same work: every charge costs 40% less health. |
| Synergy: Closed Circuit (with Arc Nerves) | What you spend comes back around: the arc hits for 4 more, charges cost 20% less health. |
| Synergy: Dynamo (with Magnetic Grip) | Current and field feed each other: a surer pull (+10%), and waking a dead cell costs 2 less health. |
| Incompatible | Static Veil |
| Grows | Grows with every charge you give away. |
| Radiation weight | 1 |

### Magnetic Grip (`magnetic_grip`)

| | |
|---|---|
| Advantage | Pull: tear the weapon out of an enemy's hands at range, or loot a container or a body from afar |
| Drawback | +30% explosive damage taken; metal traps hit a quarter harder |
| Instability | 13 (+5 per stage above the first) |
| Visible | No |
| Offer text | "A nail rolls across the table toward your open hand, and waits." |
| Stage 1 | Lean. Reach 5 hexes. |
| Stage 2 | Grip. Reach 6 hexes, a surer pull. Lockpicking +5. |
| Stage 3 | Lodestone hand. Reach 7 hexes, a surer pull still. Lockpicking +10. |
| Ability | Pull (3 AP, cooldown 3): An armed enemy in reach may lose its weapon (it lands at your feet). A container or a body in reach is searched from where you stand. |
| Final shape: Lodestone (`lodestone`) | A longer arm: +2 hexes of reach and a 15% better chance to disarm. |
| Final shape: Iron Field (`iron_field`) | A wider palm: bullets drag in the air around you. +8% physical resistance. |
| Synergy: Dynamo (with Living Battery) | Current and field feed each other: a surer pull (+10%), and waking a dead cell costs 2 less health. |
| Synergy: Faraday (with Static Veil) | Field inside field: +10% electric resistance, and metal traps bite 15 points less hard. |
| Incompatible | none |
| Grows | Grows with every pull. |
| Radiation weight | 1 |


## Mental

### Choir Link (`choir_link`)

| | |
|---|---|
| Advantage | Address: calm a hostile beast or mutant so that it leaves the fight |
| Drawback | +40% psychic damage taken |
| Instability | 14 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Under every sound there is another one, far off, like singing in a neighbour's house." |
| Stage 1 | Listener. Reach 6 hexes. Animal Handling +10. |
| Stage 2 | Voice. Reach 7 hexes, a better chance. Animal Handling +15. |
| Stage 3 | Choir member. Reach 8 hexes, a better chance still. Animal Handling +20. |
| Ability | Address (3 AP, cooldown 3): Speak to a beast or mutant creature in reach. If it listens, it stops being your enemy. |
| Final shape: Shepherd (`shepherd`) | One voice, held. A creature you calm in a fight takes your side until the fight is over. |
| Final shape: Chorus (`chorus`) | Many voices, briefly. Packmates of the same kind within 3 hexes may calm down with it. |
| Synergy: Conductor (with Quiet Mind) | You speak into the choir without letting it in: the psychic penalty falls by 20 points, +10% chance to calm. |
| Incompatible | none |
| Grows | Grows whenever a creature listens to you. |
| Radiation weight | 0.5 |

### Borrowed Voice (`borrowed_voice`)

| | |
|---|---|
| Advantage | Imitate anyone you have spoken with: their people take you for one of their own, and you talk better (Persuasion +15) |
| Drawback | If you are found out: -30 reputation with them, and that voice is burned for good |
| Instability | 12 (+5 per stage above the first) |
| Visible | No |
| Offer text | "You clear your throat and it comes out as somebody else's cough." |
| Stage 1 | Echo. A voice holds for 30 minutes. Persuasion +5. |
| Stage 2 | Likeness. A voice holds for 45 minutes and is harder to see through. Persuasion +8. |
| Stage 3 | Borrowed voice. A voice holds for an hour. Persuasion +10, Trading +5. |
| Ability | Imitate (0 AP, cooldown 0): Choose one of the voices you have heard and wear it for a while. Not in combat. |
| Final shape: Mimic (`mimic`) | You borrow the walk with the voice: it lasts 30 minutes longer and is half as likely to be seen through. |
| Final shape: Ventriloquist (`ventriloquist`) | You learn to put a voice where you are not. In a fight you can throw one at a human enemy: it turns to answer and loses its next turn. |
| Synergy: Straight Face (with Quiet Mind) | Nothing in your face argues with the voice: a quarter less likely to be seen through, Persuasion +5. |
| Incompatible | none |
| Grows | Grows with every voice worn, and with every ten minutes it holds. |
| Radiation weight | 0.5 |

### Shared Pain (`shared_pain`)

| | |
|---|---|
| Advantage | You take 30% of all damage dealt to your companions, so they take that much less |
| Drawback | That damage ignores your armour |
| Instability | 12 (+5 per stage above the first) |
| Visible | No |
| Offer text | "Somebody near you stubs a toe. You feel it." |
| Stage 1 | Twinge. You take 30% of your companions' damage. |
| Stage 2 | Ache. You take 40%. +5 maximum health. |
| Stage 3 | Shared pain. You take 50%. +10 maximum health. |
| Final shape: Martyr (`martyr`) | You learn to hold the pain at arm's length: what reaches you is cut by a quarter. |
| Final shape: Two-Way Street (`two_way_street`) | The road runs both ways: 20% of every heavy blow against you (10 or more) passes to the nearest companion. They did not ask for it. |
| Synergy: Burden Bearer (with Rapid Knit) | What you carry for others closes as fast as what you carry for yourself: shared pain is cut by another 10%, +1 regeneration. |
| Incompatible | Quiet Mind |
| Grows | Grows every time you take a blow meant for a companion. |
| Radiation weight | 0.5 |

### Quiet Mind (`quiet_mind`)

| | |
|---|---|
| Advantage | +40% psychic resistance, no fear, Willpower +1, steadier mutations (+8 stability) |
| Drawback | Charisma -1; your companions' loyalty grows half as fast |
| Instability | 6 (+5 per stage above the first) |
| Visible | No |
| Offer text | "The worry you have carried all week sets itself down and does not get up again." |
| Stage 1 | Shut door. +40% psychic resistance, Willpower +1, +8 stability. |
| Stage 2 | Thick walls. +50% psychic resistance, +10 stability. |
| Stage 3 | Quiet mind. +60% psychic resistance, +12 stability. |
| Final shape: Still Water (`still_water`) | Nothing moves in there at all: +10 stability, +15% psychic resistance. Nobody gets any closer to you. |
| Final shape: Warm Silence (`warm_silence`) | The silence learns to listen. No Charisma loss, and loyalty grows at its normal pace again. |
| Synergy: Glacier (with Cold Heart) | Nothing in you hurries: +2 initiative, +2% critical chance. |
| Synergy: Conductor (with Choir Link) | You speak into the choir without letting it in: the psychic penalty falls by 20 points, +10% chance to calm. |
| Synergy: Straight Face (with Borrowed Voice) | Nothing in your face argues with the voice: a quarter less likely to be seen through, Persuasion +5. |
| Incompatible | Shared Pain |
| Grows | Grows slowly with time, faster when something tries to get into your head. |
| Radiation weight | 0.5 |

