# Ashes of Tomorrow: story bible

Binding for every writer. It deepens `docs/BRIEF.md` ("Story canon") and `docs/ARCHITECTURE.md` section 9; where
those two say something, they win. Where a location writer has already placed a character or boss differently from a
"first met" note below, the placement in the game wins and this file gets corrected.

Data that belongs to this bible: `data/factions.json`, `data/quests/story.json`, `data/lore/world.json`,
`data/items/books.json` (also defines the three seal items), `data/endings.json`, `scripts/ui/ending.gd`.

Contents: 1 The truth · 2 Glossary · 3 Timeline · 4 Main quest in acts · 5 The three seals · 6 Behind the doors and the
final choices · 7 Factions · 8 Companions · 9 Bosses · 10 The Surveyor · 11 Motifs and style guide · 12 Script contract
(effect strings and flags)

---

## 1. The truth (never told to the player in one piece)

**Anlage Morgenrot** was built from 2061 to 2071 under the collieries of the Iron Basin by the Federal Office for
Continuity. It has three parts. The **service levels** (hatch E-2 under the Eisenheim pump house, three floors). Behind
the **First Door**: the **Registry**, cold halls where registered people can be kept asleep for decades. Behind the
**Second Door**: **Project Tomorrow**.

**Registration** is the core technology. A registered person carries a hair-fine lattice in the brain (the visible sign
is a small scar behind the left ear, in Eisenheim called *the midwife's nick*). Through it the facility can take a
**mind-image**, keep it current, and later write a different image into the same brain. Being registered therefore
means two things at once: you are *kept* (your image survives you), and you are a *vessel* (someone else can be printed
over you).

**Project Tomorrow** holds the **Ledger**: 11,400 mind-images of the *Chosen*, the ministers, generals, engineers,
donors and their families who were registered in 2072 and 2073 and "withdrawn" on the last night. It also holds the
**Presses**, the machinery that prints a Ledger entry into a registered living body. The person who lived in that body
is overwritten. The project never planned to grow bodies for everyone; it planned to use whoever lived above.

**The Count.** The Second Door may lawfully open only when the *Register of the Living* holds one registered vessel
for every entry of the Ledger. That is the sentence in File E-2: "the second door is not to be opened until the count
is complete". Eisenheim is the **control group**: a registered town kept above the facility as breeding stock of
vessels and as proof that the method keeps over generations. The Directorate has, without knowing it, added thousands
more: its ration-book census runs on pre-war census machines, and every stamped ration book is a registration.
On 14 October 2197 the Register stood at 11,188 of 11,400.

**VIGIL**, which the staff called **the Registrar**, is the caretaker intelligence. It is not cruel and not kind; it
is *correct*. It keeps the Register, the Ledger and 124 years of forms. It cannot ignore a properly stamped document
and cannot honour an incomplete one. Over two generations of counting Eisenheim every night it has begun to file the
town under "persons" instead of "stock". It would deny this. It is the reason anyone is still alive.

**The tampering.** Twelve of the Chosen, the **Standing Committee**, are kept half awake at one-thousandth speed to
supervise VIGIL. For them the war was six weeks ago. Their Chair, **Dr. Wolfram Adelung**, the last Federal
Commissioner for Continuity, has tired of waiting for the count. In summer 2197 the Committee passed **Amendment 1**:
the count is declared complete at its present figure. An amendment needs the impression of a Registrar Seal. It got
one: the **Seal of the Record**, stamped over the old data line from Stack Zero by **Tobias Lenz**, Redactor-Prime of
the Archive, who has not been Tobias Lenz since 2190 (see 7.4).

**Protocol Stillstand.** One seal of three makes the amendment neither void nor valid; VIGIL filed it as *pending* and
did what its rules demand for a disputed order: everything stops until a hearing is held. At 03:17 on 14 October it
sent the Stillstand pulse (which seizes every clock within a kilometre), put the town to sleep through the pump house
water, had its porter machines (the *ushers*) carry 211 people through the First Door into the cold halls, and closed
their surface records with death certificates, because a person cannot be in two registers at once. It needs them as
**witnesses** (a hearing needs a quorum of the registered), as **labour** (the inner latch of the Second Door must be
reset by hand) and as **voices**. Nobody was harmed. Nobody was asked.

**03:17.** The time of the first detonation over the Basin on 6 November 2073, and the minute in which the last
transmission from Berlin was cut off. VIGIL has taken its nightly census at 03:17 ever since.

**The Echo.** VIGIL updates the mind-image of every registered person during the nightly count. When it called the
hearing it woke the images of the town as "voices". The player was on patrol outside the pulse: the body stayed above,
the image woke below. That image is the **Echo**: the player as of the night before, since then awake for what felt
like months in a place without days. It is not a lie and not quite the player. VIGIL, being a party to the dispute,
recused itself and gave the **inner latch of the Second Door** into the custody of the one voice whose body is still
free: the Echo. ("The first door is the one they all went through. The second one is mine. Yours.") Only the Echo, or
the player as the same registered identity, can open the Second Door.

**The 213th certificate.** Eisenheim has 212 inhabitants and VIGIL issued 213 certificates. Two carry the player's
name: one for the body that was absent, one for the voice that was present. VIGIL prides itself on never miscounting
and cannot decide which of the two is the person. This is the crack through which the hidden ending comes.

**What everyone outside believes.** The factions know "the Second Door" from fragments: that it decides who inherits
the earth. None of them knows all of the above. The Directorate thinks it is a command bunker with an army in
storage; the Free Cities think it is the richest salvage in Europe; the Children of Ash think the Voices are saints;
the Archive knows most and tells least; the Scrap Kings know what copper is worth; the Roots know only that it should
never have been dug.

## 2. Glossary (use these words, spelled like this)

| Term | Meaning |
|---|---|
| Anlage Morgenrot, "Morgenrot" | the facility under Eisenheim. Pre-war papers say "Facility E-2" or "Facility Dawn" |
| VIGIL, the Registrar | the caretaker intelligence. It says "this office" and "the Registrar", rarely "I" |
| registered, the Register | a person with a lattice; the list of the living registered |
| the Ledger, the Chosen | the 11,400 stored minds behind the Second Door |
| the Presses, to print | the machines; to write a mind into a body ("printed over" = overwritten) |
| the Count | the reconciliation of Register and Ledger; also the nightly census |
| Protocol Stillstand, the Stillstand pulse | the standstill VIGIL ordered at 03:17 |
| an Echo, a voice | a woken mind-image without a body |
| a Hollow | a registered body whose mind was withdrawn and never returned, or a print that did not take. Hollows keep habits (queues, shifts, doors) and scraps of polite phrases. They are not undead and nobody calls them zombies |
| the Standing Committee, the Chair | the twelve half-awake Chosen; Dr. Wolfram Adelung |
| Amendment 1 | the Committee's forged completion of the count |
| Registrar Seal | palm-sized disc of blackened steel with a brass core; three exist: Census, Record, Passage |
| the ushers | VIGIL's porter and security machines |
| the Ashborn | what the Brutes call themselves. Others say "Brutes". Never "orcs" |
| ration tokens | money |

## 3. Timeline

| Year | Event |
|---|---|
| 2058 | Continuity Act. The Federal Office for Continuity is founded. |
| 2061-2071 | Morgenrot is dug under the Iron Basin by labour battalions who are promised places below. The staff estate "Siedlung Eisenheim" is built above the pump house. |
| 2068 | VIGIL goes on station. |
| 2071 | Civil Defence opens File E-2: the settlement above is the control group. |
| 2072 | Registration of the Chosen begins. Three Registrar Seals are issued: Census to the civil defence garrison at Halden, Record to the Keeper of Records, Passage to Transport Officer Magnus Thiele. |
| 6 Nov 2073, 03:17 | The war. The capital is "withdrawn": the minds of the Chosen are sent to Morgenrot and their bodies left behind (the first Hollows). The last transmission is cut off over the heath (the Glass Walker). A field unit in the east registers a dying city with nowhere to store it (the Choir). The First Door closes on 1,900 staff. The labour battalions are locked out ("the Door that Lied"); their children's children are the Ashborn. Thiele's convoy burns on the lignite road with the Seal of the Passage. |
| 2073-2081 | The Ash Years. No summer for three years. |
| 2079 | The Halden garrison proclaims the Iron Directorate. General Albrecht Stahl, commanding the southern line, never answers and is never relieved. |
| 2094 | The evacuated Records Division in the Alps constitutes itself as the Archive and numbers its vault Stack Zero. |
| 2104 | A burned pilgrim digs the Seal of the Passage out of the convoy wreck and hears voices. The Children of Ash begin. The Cinder Cathedral stands by 2131. |
| 2126 | Charter of Dreistrom: seven river towns found the Free Cities. |
| 2140 | "The Discharge". A coolant failure in the cold halls; VIGIL sends 58 descendants of the staff to the surface to refound the control group. They swear to keep the hatch shut and tell their children nothing. Only the Council keeps the key and a sealed letter. |
| 2150s | Scrap barons reopen the line from the sea to the mountains: the Amber Railway and the first Crowns. |
| 2161 | The Archive's Redactors build a Proof Press from stolen drawings. Their first prints do not take. |
| 2163 | The Grey Harvest: mill waste from the Rhine towns kills a valley. The Roots are sworn at Grünwehr. |
| 2167 | The player is born in Eisenheim and registered at the clinic like every child before. |
| 2181-2186 | War of Cinders between the Directorate and the Children of Ash. Mara Voss serves as field surgeon. |
| 2190 | The Committee's secretary is printed over Tobias Lenz through the Proof Press. The Archive does not notice. |
| 2195 | Mara Voss refuses to sign and deserts. |
| Summer 2197 | Amendment 1 is stamped with the Seal of the Record. |
| 14 Oct 2197, 03:17 | Protocol Stillstand. At 04:40 the player comes home. |

## 4. The main quest in acts

The player can walk off in any direction from the first minute. Acts are a matter of knowledge, not of gates; only
the First Door is a real gate (three seals) and only the Second Door needs the player in person.

**Act I, "03:17"** (`main_silence`, then the dungeon). Eisenheim empty, the certificates, the radio, hatch E-2, three
service levels. At the First Door VIGIL speaks for the first time, regrets the inconvenience, notes the player's
absence, and explains that admission requires three Registrar Seals. It honestly gives what its files say about them,
which is 124 years out of date. The dungeon ends with `quest_set('main_seals', 10)`.

**Act II, "Three Seals"** (`main_seals`, leads `seal_census`, `seal_record`, `seal_passage`). Any order, any method
(section 5). The world reacts to the number of seals the player holds, never to which ones:

- *One seal*: word spreads. The other two holders harden (more guards, higher prices) and each of the three "third"
  factions sends an agent with an offer. The Echo speaks once more on any working radio: it has seen who signed the
  amendment and cannot say the name before the line is cut.
- *Two seals*: VIGIL sends a courtesy notice through the nearest terminal ("This office notes your progress and reminds
  you that the hearing cannot be convened in your absence"). The Committee makes its own offer through Lenz: bring the
  seals to Stack Zero and be entered in the Ledger yourself, "among the first".
- *Three seals*: every faction with which the player has reputation 40 or more, or an unpaid promise, marches on
  Eisenheim. The camps of the Iron Basin choose sides according to what the player did with them. Ada Flint may steal a
  seal (8.6).

**Act III, "The Second Door"** (`main_second_door`). The First Door opens. Cold Hall A: the whole town in drawers
like an index of cards, each with a paper tag. The Voice Room: a row of telephone cabins; the Echo answers in cabin
213. The hearing on Amendment 1 in the Session Hall, with VIGIL as clerk, the Committee as petitioners, the Echo as
respondent, the player as the missing witness and, holding three seals, as **presiding authority**. Then the final
choice (section 6) and `ending('<id>')`.

Solo, pacifist and zero-mutation runs must be possible in every act. Every seal has at least one route without a
fight and at least one that needs no speech skill.

## 5. The three Registrar Seals

Each seal can be won by **loyal service**, **theft**, **diplomacy**, **force**, or through a **third faction**
(Free Cities buy it, Scrap Kings steal it, Roots bury what guards it). Routes exclude nothing until the seal changes
hands; a writer may add more. Handing a seal over always uses the effect strings in section 12.

### 5.1 Seal of the Census (who is counted)
**Holder:** the Iron Directorate, formally First Director Henrike Reuss, in practice Colonel Edda Brenner, Director of
Census. **Place:** the Count Room, a vault under the Census Hall of Bastion Halden (`bastion_halden`). The seal is why
Directorate ration books "work" on the old census machines; nobody there knows it also feeds VIGIL's count.

- **Loyal service.** Enlist, reach the rank of Adjutant (reputation 60) through three orders (a census of Kreuzweg, the
  Rustpit raiders, an escort through the Bonefield). Reuss then lends the seal to the "Morgenrot expedition" and sends
  an officer along who expects the door to open for the Directorate.
- **Theft.** The vault opens every dawn for the count parade. Ways in: a forged inspector's pass, the laundry lift of
  the Lower Ward (Mara knows it), the ventilation of the old mine gallery. A census machine left without its seal stops
  stamping; the theft is noticed by noon.
- **Diplomacy.** Two keys. (a) The **countersign** of General Stahl, the Last Commander (9.4): the Old Oath officers
  open the vault to a lawful order from him. (b) Major Jonas Wieland, Director of Supply: prove what the Lower Ward is
  (Mara's quest) and he moves against Brenner; the new board hands over the seal against a promise about the door.
- **Force.** Storm Halden: hard, loud and remembered. Alternatives inside this route: open the gate to the Ashborn of
  the Bonefield, or arm the conscripts' mutiny.
- **Third faction.** *Free Cities:* the Directorate owes Dreistrom three winters of grain and fuel; First Syndic
  Marquardt will foreclose and name the seal as security if the player brings her the debt ledger and escorts the
  bailiff. *Scrap Kings:* once a year the seal rides the armoured census train east along the Amber Railway; Queen
  Kranich's crew will take the train with the player on it. *Roots:* Ulrich Dorn's sappers can drop the vault into the
  mine galleries below; the seal is then picked out of the dark, and half of Halden's wall goes with it.

### 5.2 Seal of the Record (what is written)
**Holder:** the Archive. Head Archivist Dr. Sibylle Kern believes it lies in its case; Redactor-Prime Tobias Lenz
carries it. **Place:** Stack Zero (`stack_zero`), the cold stacks and the Long Line room at the bottom.

- **Loyal service.** Become a Reader (reputation 40) by returning three lost holdings from dungeons. The Archive lends
  anything against a deposit. For the seal the deposit is a full copy of the borrower: the player's mind-image goes
  into the stacks (flag `archive_has_copy`; it matters in the endings).
- **Theft.** The seal is catalogued under a false call number; the card index is the puzzle. Retrieval machines carry
  it to whoever presents a correct loan slip. Pip can talk to them. Or lift it from Lenz himself.
- **Diplomacy.** Bring Kern the printout of Amendment 1 from VIGIL's terminal: she sees her own seal on it. She would
  rather have the thing out of the building than know more, and hands it over to be rid of it. Or side with Lenz, who
  gladly gives the seal to anyone who will carry it to the door.
- **Force.** Cut the power, fight the wardens and drones, take it from Lenz. If the cold stacks thaw, the last library
  of Europe rots (flag `destroyed_archive`); Oren leaves.
- **Third faction.** *Free Cities:* the Archive lives on Dreistrom's paper, lamp oil and coin; an endowment buys a
  "permanent loan". *Scrap Kings:* the smuggler who brings the Archive its coffee through the avalanche galleries does
  inside work for a price. *Roots:* paper blight. Threaten the stacks with the spores (or release them) and the Archive
  evacuates its treasures by mule; the seal comes out in a crate.

### 5.3 Seal of the Passage (who may pass)
**Holder:** the Children of Ash, under Father Ignaz Lohe, the Ashen Shepherd. **Place:** the reliquary above the fire
pit of Aschendom (`aschendom`), carried in procession on feast nights. The cult calls it the Key of the Burning Gate.

- **Loyal service.** Walk the Cinder Road as a pilgrim and pass the Ordeal. The Kindled demand that the pilgrim "take
  the Ash" (accept a mutation); Sister Wenna Kohl offers the older form, a night's service in the lazaret, which needs
  no mutation. A proven pilgrim is named Bearer and carries the relic to the Gate, followed by a singing host.
- **Theft.** Swap it for a replica during the Vigil of Embers. The watchers are sensitives who notice a loud mind:
  Quiet Mind, Static Veil, a suppressant, or simply a very dull evening's drinking keep the thief unheard.
- **Diplomacy.** Lohe has no mutation at all and hides it under paint and robes; this can be used against him or kept
  for him. Or bring the faithful an answer from the Choir (9.5). The surest way is the strangest: the sensitives have
  heard the player's Echo for weeks and know the voice. "You have been singing to us from under the iron town."
- **Force.** Break the cathedral. The faithful do not surrender and the pilgrims are not soldiers; karma remembers.
- **Third faction.** *Free Cities:* Aschendom lives on pilgrim tolls and imported medicine; a Dreistrom factor trades
  the relic against a year's supply or an embargo. *Scrap Kings:* the relic fences of Kingsyard make the replica and
  run the swap from the ash barge. *Roots:* the cathedral stands on a burning coal seam; the Roots can smother the
  holy fire. A cult whose fire goes out will give a great deal to have it relit, or simply walks away from its relics.

## 6. Behind the doors, and the final choices

**Behind the First Door:** Cold Hall A (the town, asleep, tagged), the flooded Halls B and C (the failure of 2140),
the Voice Room, the clerks' gallery where VIGIL keeps a paper copy of everything, and at the end of the hall the Second
Door: unmarked, the size of an ordinary office door. That is the joke the staff made about it.

**Behind the Second Door:** the Ledger hall (drawers of black glass with brass name plates and index cards), the
Pressroom (twelve Presses; one closes over a sleeper like a book), and the Session Hall where the Committee sits as
twelve voices behind twelve empty chairs. The Committee's plan: print 211 officers and engineers over Eisenheim at
once, then use the Seal of the Census to call in every ration-book holder of the Directorate.

**The hearing** is a dialogue set piece, not a fight, though it can end in one (ushers, a Committee member printed
into the nearest sleeper). The player can win it by law (find the flaw: one seal is not three; the stamp is dated after
the stamper's own death certificate in the Archive rolls), by witnesses (each companion, the Echo, a woken townsman),
by the Count (bring the Glass Walker home and the count is lawfully short by eleven thousand; disperse it and the count
can never be completed), or not at all, and simply decide by holding three seals.

| Ending id | Choice at the door | Needs |
|---|---|---|
| `restoration` | Strike the amendment, wake the town, open the Ledger as library and counsel under a compact of the settlements. The Chosen may return only into bodies nobody lives in. | reputation 40+ with at least three factions, none of those three destroyed; the Mother Below alive and willing or the Proof Press surrendered |
| `dictatorship` | Give seals and hall to the Directorate. | Directorate officer present or member |
| `mutant_dawn` | Let the Children of Ash through. The Presses rewrite bodies, not minds. | Bearer of the relic or member |
| `scientific_rule` | Give the door to the Archive. The count continues, with better filing. | Reader or `archive_has_copy` |
| `free_settlements` | Wake the town, break the three seals in front of VIGIL, close the Ledger. Nobody inherits; the Free Cities sell what is left of the story. | none (the default good exit) |
| `green_return` | Wake the town, then let the Roots bring the mountain down on both doors. | Roots reputation 40+ |
| `empire` | Keep the seals. Preside for life. | all three seals still in the player's pack |
| `collapse` | Sell the hall to the Scrap Kings, or lose the hearing, or wreck the cold halls with the sleepers inside. | none (the default bad exit) |
| `echo` (hidden) | The Echo asks, once, to see the sky. The player takes its place in the Ledger; it walks out in the player's body. | met the Echo three times, never lied to it (`echo_trust` 3 or more), found both certificates |

Epilogue slides for factions, companions, places and karma are chosen by flags (section 12).

## 7. The six factions

Reputation runs from -100 to 100; ranks are in `data/factions.json`. Membership is the flag `member_<id>`
(`set_flag('member_directorate')`); the player may be a member of two factions until one of them finds out.

### 7.1 The Iron Directorate (`directorate`, Bastion Halden)
- **Ideology:** order is the only mercy. Everyone is counted, fed and posted. Five Directors (Supply, Census, Arms,
  Works, Health) under a First Director.
- **Leader:** First Director **Henrike Reuss**, 58. Capable, tireless, fair by her own lights. *Flaw:* she cannot
  admit an error once it has been stamped, so every mistake of the Directorate becomes policy.
- **Internal conflict:** the *Old Oath* (Colonel Edda Brenner: hold until relieved, purity of the count, loyalty to
  the vanished General Stahl) against the *Quartermasters* (Major Jonas Wieland: feed people instead of counting them,
  close the Lower Ward).
- **The door:** to command it. They imagine an army in storage and a chain of command to go with it.
- **Mutations:** -2. A visible mutation means Form 9, "certificate of unfitness", and transfer to the Lower Ward, where
  the Health Directorate tries to cure the change and secretly tries to copy it. Hidden mutations are a matter of time.
- **Join:** enlist at any post; orders, ranks, pay. **Betray:** hand a seal to anyone else, free the Lower Ward, bring
  Stahl's countersign to Wieland instead of Brenner. **Destroy:** Halden falls from inside (mutiny, the Lower Ward
  opened), from outside (Ashborn, Roots' sappers), or from above (a lawful order of relief from Stahl dissolves it).
- **Their ending:** `dictatorship`. Roads safe, trains punctual, every door numbered. In other endings: reformed under
  Wieland (if the Lower Ward was exposed), a garrison state shrinking behind its wall, or a ruin.

### 7.2 The Free Cities (`free_cities`, Dreistrom)
- **Ideology:** a contract is the only law that both sides chose. Seven river towns, seven councils, one ledger.
- **Leader:** First Syndic **Ottilie Marquardt**, 64. Charming, exact, never raises her voice. *Flaw:* she believes
  everything has a price, including her allies, and sooner or later she quotes it.
- **Internal conflict:** the *Houses* (old merchant families, tolls, monopolies) against the *Rivermen* (bargemaster
  Jost Rademaker: votes for those who carry the goods).
- **The door:** to sell it. Shares in Tomorrow: a second life, payable in advance.
- **Mutations:** 0. Coin has no skin. Mutants pay the same tolls and are seated at the back.
- **Join:** buy a citizen's letter or earn one as a caravan master. **Betray:** default on a contract; they do not
  send soldiers, they send the debt to everyone you trade with. **Destroy:** they cannot be stormed, only ruined: break
  the ledger house, back the Rivermen's strike, or let the Scrap Kings close the motorways.
- **Their ending:** `free_settlements`. A loose league, loud markets, no flag. In other endings: bankers to whoever won.

### 7.3 The Children of Ash (`children_of_ash`, Aschendom)
- **Ideology:** the fire was a baptism and mutation is its sacrament. The Voices beyond the Burning Gate are the
  saints, and the faithful will ascend through it.
- **Leader:** Father **Ignaz Lohe**, the Ashen Shepherd, 51. A great preacher. *Flaw:* he has no mutation and has
  never heard a single voice; he rules by performing a faith he cannot feel and is terrified of being found out.
- **Internal conflict:** the *Kindled* (forced baptism for all, open the Gate now) against the *Quiet Ash* (Sister
  Wenna Kohl, midwife and surgeon: the change is a gift and a gift cannot be forced).
- **The door:** to ascend through it. The Kindled would offer themselves as vessels and call it rapture. The Quiet Ash
  hope the Presses can steady bodies that change too fast.
- **Mutations:** +2. The unmutated are "the unlit": pitied, welcome, last in every queue.
- **Join:** the pilgrimage and the Ordeal (two forms, see 5.3). **Betray:** steal the relic, expose Lohe, smother the
  fire. **Destroy:** put out the seam fire, or silence the Choir, which is the only proof their faith has.
- **Their ending:** `mutant_dawn`. Hopeful under the Quiet Ash, terrible under the Kindled.

### 7.4 The Archive (`archive`, Stack Zero)
- **Ideology:** nothing may be lost. To observe is a duty; to intervene is a contamination of the record.
- **Leader:** Head Archivist Dr. **Sibylle Kern**, 71. Brilliant, dry, kind to books. *Flaw:* she files what she does
  not want to know under "to be read later", and that shelf is long.
- **Internal conflict:** the *Indexers* (preserve, never act) against the *Redactors* (history is a draft and should be
  corrected). The Redactors built the Proof Press. Their head, **Tobias Lenz**, was printed over in 2190 by the mind of
  **Clemens Arendt**, the Committee's secretary, sent down the Long Line. Arendt is patient, courteous and slightly
  wrong in ways only old friends of Lenz notice (he stirs his tea; Lenz never took tea).
- **The door:** to study it, for as long as possible, with the door open.
- **Mutations:** -1. Specimens, not colleagues. Mutants are not admitted to the reading rooms.
- **Join:** bring holdings; ranks are reading rights. **Betray:** take a holding out; they erase your name from every
  index, which closes doors all over the map. **Destroy:** thaw the cold stacks or release the paper blight.
- **Their ending:** `scientific_rule`. A country run as a catalogue: nobody starves and everybody has a call number.

### 7.5 The Scrap Kings (`scrap_kings`, Kingsyard)
- **Ideology:** what you can carry is yours; what you can hold is your kingdom. Seven Crowns and one Queen of the Line.
- **Leader:** **Roswitha Kranich**, "the Crane", Queen of the Line, 46. Generous, loud, a genius with a timetable.
  *Flaw:* she can neither throw anything away nor forgive being cheated; she will ruin herself over a small grudge.
- **Internal conflict:** the *Rail Crowns* (smugglers who want to become a railway company) against the *Rust Crowns*
  (raiders under "Red" Gero Falk; the Rustpit gang of the Iron Basin is one of his outposts).
- **The door:** to strip it. Cold pumps, copper, Presses by weight.
- **Mutations:** 0. Whatever works. A third arm is a discount on a second mechanic.
- **Join:** win a wager, pay a share, ride a job. **Betray:** short the Queen her cut. **Destroy:** cut the line at
  both ends, or crown someone worse and let them do it to themselves.
- **Their ending:** `collapse` if they get the hall. If the Rail Crowns win and the door goes elsewhere they become the
  one thing that still runs on time.

### 7.6 The Roots (`roots`, Grünwehr)
- **Ideology:** the land is healing and people are the fever. Live lightly, plant, and unmake what was dug.
- **Leader:** Warden **Hedda Tann**, 67, whose skin drinks sunlight. *Flaw:* she has let the forest decide for so long
  that she can no longer refuse it anything, and the forest has no mercy.
- **Internal conflict:** the *Gardeners* (Maren Lind: heal the land with people in it, trade seed) against the *Thorns*
  (Ulrich Dorn: burn the machines, empty the towns).
- **The door:** to bury it forever, both doors, with whatever is inside.
- **Mutations:** +1. The land's own answer is welcome. Mutagen from a syringe is an insult to it.
- **Join:** plant a tithe, walk the underway, take the leaf. **Betray:** sell seed stock or bring machines into the
  forest. **Destroy:** fire in a dry summer, or the Directorate's saws with the player as guide.
- **Their ending:** `green_return`. Whether the town is woken first is the whole difference between Lind and Dorn.

## 8. The six companions

Ids (actor templates, portraits, flags): `mara_voss`, `elias_reed`, `pip`, `oren`, `brass`, `ada_flint`. Personal
quests: `comp_mara`, `comp_elias`, `comp_pip`, `comp_oren`, `comp_brass`, `comp_ada`. Loyalty runs 0 to 100 and starts
at 50 (`loyalty('<id>', n)`). Each has an opinion on every faction and speaks at each seal.

### 8.1 Mara Voss, surgeon
- **Who:** fourteen years a field surgeon of the Directorate, two years without. Dry, exact, tired of being right.
- **Met:** Eisenheim, by the clinic, on the first morning.
- **Personal quest, "The Surgeon":** what she refused to sign was the forty-first Form 9, for a child from a village
  she knew. She signed forty before it. The quest leads into the Lower Ward of Bastion Halden to learn what became of
  the forty: some are alive, studied, and patient. Free them, expose the ward to Wieland, or burn the files.
- **Leaves** if the player lets patients die for convenience, forces a mutation on anyone, or hands the door to the
  Directorate with the ward still open. **Betrays:** never for gain; if the player becomes a tyrant with her still at
  their side she walks into the Session Hall and tells VIGIL the truth about them as a witness.
- **Epilogues:** runs a hospital that asks no questions about skin; or a field tent on the Cinder Road, and never
  speaks the player's name; or Surgeon-General who closes the Lower Ward on her first morning.

### 8.2 Elias Reed, marksman
- **Who:** a long-rifle guard of the Dreistrom caravans, fifty, courteous, slow to speak. He took a bounty on "a beast
  that steals lambs" and shot a mutated child at four hundred metres. He has not fired at anything he could not see
  clearly since.
- **Met:** Kreuzweg, watching the road from the best vantage in town.
- **Personal quest, "The Long Shot":** find the child's people among the Quiet Ash and stand in front of them. They ask
  him for a year of his rifle guarding their lazaret, not for his life.
- **Leaves** if the player kills peaceful mutants or sells people. **Betrays:** if the player takes the `empire`
  ending with Elias at loyalty under 40, he takes one shot at the coronation. Perception decides whether it is seen.
- **Epilogues:** a white-haired guard on a lazaret roof; a name on a bounty sheet; an empty vantage.

### 8.3 Pip, municipal unit
- **Who:** a small tracked service robot of the Parks, Inquiries and Permits office. It believes the year is 2073,
  issues fines, and is frightened of nothing except being late. It has a valid municipal stamp, and VIGIL honours
  stamps.
- **Met:** a pre-war service station or town hall ruin of the Iron Basin, still booking parking offences.
- **Personal quest, "Outstanding Matters":** 124 years of undelivered notices. The last is the evacuation order for its
  own street, dated the night of 03:17, which it did not deliver because the form lacked a signature. Take it to the
  address. Then choose: repair the fault (it becomes efficient and stops humming) or leave it be.
- **Leaves** if sold or wiped against its will. **Betrays:** at the First Door VIGIL claims it ("a municipal unit falls
  within the jurisdiction of this office"). If the personal quest is done it answers "Jurisdiction disputed" and stays.
- **Epilogues:** town clerk of Eisenheim, feared and loved; an usher among ushers; a silent, perfect machine.

### 8.4 Oren, historian
- **Who:** an Ashborn, 2.15 m, who taught himself to read from ration books and was finished by an Archive exile. He
  is writing *A History of the Aftermath* and is polite in the way of people who are always the largest in the room.
- **Met:** at the Bonefield, where he is the chief's Rememberer and not entirely free to leave.
- **Personal quest, "The Missing Chapter":** the labour rolls of Morgenrot, kept at Stack Zero, prove what the saga
  says: his people built the door and were locked out. The Archive does not admit mutants to its reading rooms.
- **Leaves** if the stacks are destroyed or the Bonefield is exterminated without a word. **Betrays:** he does not; he
  *records*. In bad endings his book is what remains of the player.
- **Epilogues:** his History is the frame of every ending; first mutant Reader of the Archive; a teacher at the
  Bonefield; or the book ends in the middle of a sentence.

### 8.5 Brass, rescue dog
- **Who:** a big, calm dog of the old alpine rescue line with a brass tag: a number and the word "BRASS".
- **Met:** at a collapsed colliery in the Iron Basin, guarding a dead prospector he could not dig out.
- **Personal quest, "Good Dog":** the tag leads to the prospector's daughter in Kreuzweg. She can take him back, or see
  how he looks at the player and let him go.
- **Leaves** never. He can die. **Betrays:** never. In the hidden ending he is the one who knows: he will not come when
  the thing in the player's body calls him.
- **Epilogues:** asleep in the sun by the Eisenheim pump house; with the girl in Kreuzweg; waiting at the hatch.

### 8.6 Ada Flint, former crown
- **Who:** a Rust Crown of the Scrap Kings until her second sold her to "Red" Gero Falk. Quick, funny, honest about
  being dishonest. She counts everything, including favours.
- **Met:** in a cage at Rustpit or in the Kreuzweg lock-up, depending on who got to her first.
- **Personal quest, "Old Crowns":** take her to the Court of Crowns at Kingsyard to claim her crown, sell the claim, or
  melt it down in front of all seven.
- **Leaves** if the player formally joins the Directorate or cheats her of a share. **Betrays:** when the player holds
  all three seals and her loyalty is 25 or less, she takes one in the night and runs for Kingsyard (`take` the item;
  it can be recovered). With her quest done she leaves a note instead: "Counted them. Three. Still three. You're
  welcome."
- **Epilogues:** Queen of the Line after Kranich; a scrap dealer who pays fair and regrets it; a rumour.

## 9. The six bosses

Every boss can be fought, talked to, tricked or passed by. None requires a mutation.

### 9.1 The Foreman
The works overseer of Morgenrot, a four-legged crane machine that has kept the shift for 124 years. Its seat is the
lowest service level, in front of the First Door; its spare bodies are built in the dead factories of the Bohemian
Ring, which were told to produce for Morgenrot and never told to stop. **Story:** it locked out the labour battalions
on the last night because their passes were not countersigned. The Ashborn have a word for it that means "the hand on
the door". **Talk:** it accepts a work order (a paper form; Pip can stamp one). **Trick:** a forged shift roster, or
the recorded voice of a supervisor. **Disable:** the crane rail's breaker, Arc Nerves, or its own emergency stop.
**Bypass:** the maintenance crawlway. Destroyed, it is replaced within weeks by a unit that walked from Bohemia.

### 9.2 The Hollow King
The emptied capital left its Chosen behind as bodies. The one that sits in the flooded session chamber under the
Berlin Hollows is the body of Dr. Wolfram Adelung, whose mind chairs the Committee. Hollows gather where habit is
strongest, and nothing was ever obeyed like he was; they attend him like a court. **Story:** the Chair's own vessel
still exists, so VIGIL would have to allow a *restitution* instead of a print: Adelung can be returned to his own
ruined body, which removes him from the Committee without a shot. **Talk:** he answers only to procedure. A correct
motion to adjourn empties the chamber. **Trick:** a forged agenda. **Disable:** drain the chamber and the court loses
its footing. **Bypass:** the flooded tunnels (Gill Lungs, or the pumps), or the public gallery above.

### 9.3 The Mother Below
Under the Red Orchard lies the **Cradle**, the one tissue foundry the project built before it decided that growing
bodies was too slow. It was never switched off. What grew in it is vast, patient and maternal; tunnel lurkers are her
brood, and the orchard is red because of what she feeds its roots. **Story:** she is the only source of bodies nobody
lives in, which makes her the key to the `restoration` ending and holy to the Children of Ash. **Talk:** Choir Link, or
Oren's patient work with her brood, or a gift of gland and clean water. She wants her feed lines repaired and to be
left alone. **Trick:** carry brood scent and walk through as one of hers. **Disable:** starve the feed pumps.
**Bypass:** the catwalks, or the flooded intake.

### 9.4 The Last Commander
General **Albrecht Stahl** commanded the southern line in 2073, was never relieved, and has held the Bavarian Dead
Zone ever since: first with soldiers, then with their sons, now mostly with machines. The command bunker has replaced
him in stages; what speaks is a dry, exact old voice in a great deal of apparatus. **Story:** he is the last lawful
officer of the old state and outranks the whole Directorate, whose Old Oath still waits for his orders. His
countersign opens the Census vault (5.1). **Talk:** an order of relief. VIGIL, the last working federal office, can
issue one on paper (Form K-1). He reads it twice, salutes nobody in particular, and asks what year it is. **Trick:** a
forged K-1, or a report that the line has held and the enemy withdrawn. **Disable:** the bunker's power or its
medical plant. **Bypass:** copy the countersign from the signals room while he inspects the line.

### 9.5 The Choir
On the last night a mobile registration unit in the east was ordered to "register everyone you can reach" and did:
a whole dying city, with nowhere to store it. The images have circled on the emergency band ever since. That is the
Choir of the Silent District: tens of thousands of ordinary voices that want a body, any body. Travellers come back
"polite and empty". **Story:** this is Project Tomorrow without a caretaker, and the Children of Ash worship it. It
falls silent for seventeen minutes every night at 03:17. **Talk:** Choir Link, Quiet Mind, or a radio on the emergency
band. It wants to be *filed*: VIGIL can admit the unfiled to rest in the Ledger's empty stacks if asked at the hearing
(`choir_filed`). **Trick:** play it the time signal and it thinks the hour has come. **Disable:** the field unit's
transmitter mast. **Bypass:** cross at 03:17.

### 9.6 The Glass Walker
Entry 11,401, the last transmission from Berlin, was in the air over the relay on the heath when the warheads fell. It
has stood in the glass ever since as light that walks. **Story:** it is why the Ledger has been one entry short for
124 years, and nobody alive knows whose name was withheld on the manifest. Brought home in a relay core (`walker_home`)
it lets VIGIL close the old count honestly; dispersed (`walker_dispersed`) the count can never be completed, and no
door will ever lawfully open again. **Talk:** it repeats its routing header; answer with the receiving station's
call and it follows. **Trick:** mirrors; it cannot tell its reflections from itself. **Disable:** it cannot be killed
with bullets, only earthed (the old relay's grounding grid). **Bypass:** it hunts by light; cross on a moonless night.

## 10. The Surveyor (the one hidden encounter)

Only in the Silent District, only between 03:00 and 04:00, rarely. A tall thin figure stands beside a tripod
instrument and writes on a slate. It is not hostile and does not run. Spoken to, it answers once, in the player's own
voice: "Your absence has been noted." It will exchange its instrument, **the Plumb Line** (unique energy weapon), for
one item only: the player's death certificate, which it files. It can also be killed; it does not resist the first
blow. Its slate shows a column of strokes in fives, far too many.

What it implies, and all that may ever be said: somebody else is also keeping a register, and this place is one entry
in it. A single unreliable lore entry suggests the first Press was copied from something dug out of the lignite in
2049. No character confirms it. No second visitor, no ship, no explanation, no quest.

## 11. Motifs and style guide

**Motifs.** Stopped clocks and 03:17. Paper forms, stamps, carbon copies, queue numbers. Doors that are smaller than
they should be. Being counted. Voices without bodies and bodies without voices. Politeness as a threat. The question
under all of it: is a person the record or the one who was absent when it was taken?

**General rules.** English, plain and concrete. Short sentences. German names for places and families; no German
phrases in speech except titles and place names. No modern slang, no jokes about the fourth wall, no swearing
stronger than "damn". Humour is dry and comes from people being practical about horror. Nobody explains the plot; they
explain their own corner of it and are often wrong. Every important conversation has a second voice for INT 3 or less
(`dumb` options): the dumb voice is short, capital letters, kind, and never the butt of the joke; NPCs answer it
honestly. Logs and journal entries are in the first person, past tense for what happened, present for what to do.

**VIGIL.** Formal, courteous, passive voice, numbered paragraphs when it can. It never threatens and never lies; it
*regrets*. It says "this office", "the Registrar", "you are advised", "has been noted", "is not required". It
thanks people for cooperation that was not asked for. It never uses an exclamation mark. One dry mercy per scene.
- "Good morning. Your absence has been noted. No action is required of you at this time."
- "This office regrets that it cannot admit you. Admission requires three Registrar Seals. You are holding none. The
  Registrar mentions this only for completeness."
- "You are recorded as deceased. The Registrar is aware of the inconvenience."
- "A complaint may be lodged in triplicate. Forms are available behind the First Door."

**The Echo.** The player's own voice, a little out of breath, with no patience left for small talk. It says "we" and
corrects itself. "Listen. I've had longer to think about this than you have."

**Directorate.** Clipped, numbered, proud of being fair. Ranks before names.
- "Name, settlement, ration number. In that order."
- "Nobody starves in the Directorate. Nobody does anything else without a form either."
- "You are not under arrest. You are under consideration."

**Free Cities.** Warm, exact, everything a transaction, nothing personal.
- "I like you. That is free. Everything else is on the board behind me."
- "We do not hold grudges in Dreistrom. We hold receipts."
- "A fair price is the one we both dislike."

**Children of Ash.** Gentle, certain, fire and breath in every image. They pity, never sneer.
- "You are unlit, friend. It is no shame. Wood is not ashamed before the match."
- "The fire asked nothing of us but everything. It was a fair exchange."
- "Listen. No, lower than that. There. They are singing your name wrong, but they are singing it."

**Archive.** Precise, footnoted, uninterested in the present.
- "Interesting. Wrong, but interesting. File it under Folklore, Basin, unverified."
- "We do not take sides. We take notes."
- "You may read it here. You may not breathe on it."

**Scrap Kings.** Loud, cheerful, proverbs of weight and rust. Oaths on axles and boilers.
- "Everything's for sale but the rails, and the rails are for rent."
- "I never cheat a friend. I never had a friend that rich."
- "It's not stolen. It's between owners."

**Roots.** Quiet, slow, seasons and soil. They speak of the forest as "she" and of machines as "the fever".
- "You walk loud. The ground will remember you; try to deserve it."
- "We do not hate your town. We outlast it."
- "Plant something before you ask me for anything."

**Ashborn.** Short sentences, sagas, exact memory for wrongs. Not stupid. "The door lied. We remember the hand."

## 12. Script contract (effect strings and flags)

### Seals (exact strings; see `data/quests/story.json`)

When the player **hears** where a seal is (a lead):
```
quest_set('seal_census', 10)        quest_set('seal_record', 10)        quest_set('seal_passage', 10)
```
(`main_seals` stage 10 already sets all three with what VIGIL's old files say.)

When a seal **comes into the player's hands**, by any route, run both lines for that seal:
```
give('seal_census')      then   quest_set('seal_census', 100)
give('seal_record')      then   quest_set('seal_record', 100)
give('seal_passage')     then   quest_set('seal_passage', 100)
```
`quest_set('seal_<x>', 100)` is the line that counts. It closes the lead, adds 1 to the number flag `seals` and moves
`main_seals` to stage 20, 30 or 40 for the first, second and third seal, whichever seal it is. It works only once per
seal, so two routes can never count the same seal twice. If the seal lies in a container or is looted from a body, do
not call `give`, but still call `quest_set('seal_<x>', 100)` from the prop's `use`, the actor's `on_death` or a trigger.
A seal won before the player has seen the First Door is counted too; `main_seals` catches up when stage 10 is set.
Stage 40 moves on to 50 ("return to the First Door") by itself.

When a seal is **lost** (Ada, a faction that demands it back): `take('seal_<x>')`. The quest does not move back.

At the **First Door** (dungeon writer): condition
`has_item('seal_census') and has_item('seal_record') and has_item('seal_passage')`, then
`quest_set('main_seals', 100)`. That completes the quest and starts `main_second_door` at stage 10.

Queries for reactions: `num('seals')` (0 to 3), `quest('main_seals')`, `quest_done('seal_census')`.

### Flags read by `data/endings.json` (set them when the event happens; all are plain `set_flag('name')`)

| Flag | Set when |
|---|---|
| `member_<faction>` | the player joins a faction |
| `destroyed_<faction>` | the player breaks a faction's headquarters or leadership for good |
| `eisenheim_woken` / `eisenheim_lost` | the sleepers walk out / are overwritten, killed or left Hollow |
| `kreuzweg_burned`, `kreuzweg_annexed` | Kreuzweg is sacked / taken under Directorate administration |
| `rustpit_cleared`, `rustpit_allied` | the Rustpit raiders are wiped out / work with the player |
| `bonefield_cleared`, `bonefield_peace` | the Ashborn camp is wiped out / has a truce with the towns |
| `mutants_purged` | the player helped a purge of a mutated community |
| `lower_ward_freed` | the Lower Ward of Halden was opened (Mara's quest) |
| `lohe_exposed` | the Shepherd's secret was made public |
| `archive_has_copy` | the Archive holds a mind-image of the player |
| `mother_spared`, `mother_dead` | the Mother Below agreed to help / was killed |
| `commander_relieved` | General Stahl stood down |
| `king_adjourned` | the Hollow King's court was dispersed without a fight |
| `choir_filed` | the Choir was admitted to rest in the Ledger |
| `walker_home`, `walker_dispersed` | the Glass Walker was delivered / earthed |
| `met_surveyor` | the player met the Surveyor |
| `<companion id>_dead`, `<companion id>_left`, `<companion id>_betrayed` | companion fates, for example `ada_flint_betrayed` |
| `echo_trust` (number, `add_num('echo_trust', 1)`) | each honest conversation with the Echo |

Companion epilogues also read `quest('comp_<short name>')` (above 0 = was recruited) and
`quest_done('comp_<short name>')`; short names are `mara, elias, pip, oren, brass, ada`.
The ending itself is started with `ending('<id>')` using an id from the table in section 6.

### Format of `data/endings.json`

`{ending id: {title, subtitle, do?: [effects run when the screen opens], slides: [text, ...]}}` plus one entry
`"_epilogues": {"groups": [{id, title, slides: [{ending?: [ids], if?: condition, text}]}]}`. After the narration
slides of the ending, each group contributes its **first** slide whose conditions hold (`ending` and `if` must both
hold when both are given). A matching slide with empty text hides the group; a group with no match is skipped. Put the
most specific slide first and a slide without conditions last if the group must always appear. `{name}` works in
texts and group titles.

### Lore and books

Lore ids of this bible start with `lw_`, readable items with `sb_`. A book unlocks its entry with `lore('lw_...')` in
`read_do`. Entries carry both `title` (the schema) and `name` (read by the log line of `G.lore`).
