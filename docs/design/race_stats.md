# Race Stats Reference

*Mechanical reference for all 16 playable races, plus draft blocks for in-design races at the bottom. For lore, culture, and narrative context see individual race files in `docs/concepts/races/`.*

---

## Starting Stats

| Race | STR | STA | AGI | DEX | WIS | INT | CHA | Total |
|------|-----|-----|-----|-----|-----|-----|-----|-------|
| Human | 75 | 75 | 75 | 75 | 75 | 75 | 75 | 525 |
| Elf | 60 | 65 | 80 | 75 | 85 | 85 | 75 | 525 |
| Dark Elf | 60 | 65 | 85 | 75 | 70 | 99 | 55 | 509 |
| Wood Elf | 65 | 65 | 90 | 90 | 80 | 70 | 75 | 535 |
| Gnome | 60 | 70 | 80 | 95 | 65 | 99 | 60 | 529 |
| Halfling | 70 | 75 | 90 | 90 | 80 | 65 | 80 | 550 |
| Dwarf | 90 | 90 | 70 | 75 | 83 | 60 | 55 | 523 |
| Half-Elf | 70 | 70 | 80 | 80 | 75 | 75 | 75 | 525 |
| Ogre | 130 | 122 | 65 | 60 | 67 | 60 | 40 | 544 |
| Troll | 108 | 109 | 72 | 73 | 60 | 52 | 40 | 514 |
| Kel`varath | 70 | 70 | 90 | 85 | 80 | 95 | 55 | 545 |
| Minotaur | 105 | 100 | 75 | 70 | 65 | 60 | 60 | 535 |
| Fae | 50 | 55 | 85 | 80 | 75 | 95 | 95 | 535 |
| Felhari | 90 | 85 | 90 | 85 | 70 | 65 | 70 | 555 |
| Kobold | 65 | 65 | 90 | 85 | 65 | 70 | 45 | 485 |
| Half-Ogre | 115 | 105 | 68 | 65 | 60 | 65 | 45 | 523 |

---

## Racial Abilities & Starting Skill Bonuses

### Human
**Racial abilities:**
- **Adaptability** — Class advancement penalties reduced by 20%; XP gain +5%
- **Generalist Bonus** — Choose any two tradeskills at character creation; start with +10 skill in each
- **Faction Neutral** — No innate faction bonuses or penalties; start at 0 with all neutral-default races

**Starting skill bonuses:** +5 to any one weapon skill of your choice

---

### Elf
**Racial abilities:**
- **Low-Light Vision** — See clearly in near-darkness; visibility unimpaired down to moonlit conditions
- **Arcane Attunement** — Arcane and holy spell mana costs reduced by 5%; mana regenerates 10% faster out of combat
- **Ancient Memory** — +5% skill gain rate for all learned spells and arcane disciplines

**Starting skill bonuses:** +5 Foraging; +5 to your primary casting school at level 1

---

### Dark Elf
**Racial abilities:**
- **True Darkvision** — Full unimpaired vision in complete darkness; the best low-light capability of any surface-origin race
- **Innate Magic Resistance** — +15 resist vs Enchantment-school spells; harder to charm, mesmerize, or confuse
- **Shadow Step** — Passive: when standing still in darkness, aggro radius reduced by 30%

**Starting skill bonuses:** +5 Hide; +5 to any INT-based casting school

---

### Wood Elf
**Racial abilities:**
- **Low-Light Vision** — See clearly in near-darkness and heavy foliage cover
- **Woodland Camouflage** — While stationary in forest terrain, aggro radius reduced by 40%; counts as partial Hide
- **Forage** — Can gather food, herbs, and useful materials from the environment; success rate scales with WIS
- **Sure-Footed** — No movement penalty in forest or uneven terrain; immune to tripping effects

**Starting skill bonuses:** +10 Archery; +5 Foraging; +5 Tracking

---

### Gnome
**Racial abilities:**
- **Low-Light Vision** — See clearly in near-darkness; useful in workshop conditions
- **Tinkering Aptitude** — +15 starting skill in Tinkering; tinkered items have a 10% bonus to quality
- **Clockwork Eye** — Can identify mechanical traps and lock complexity before attempting; +10 to Disarm Trap
- **Small Profile** — Harder to target at range; ranged attacks against Gnomes have −10% accuracy

**Starting skill bonuses:** +15 Tinkering; +5 Alchemy; +5 Picking Locks

---

### Halfling
**Racial abilities:**
- **Lucky** — Once per combat: automatically avoid a single attack that would have dealt lethal damage (leaves you at 1 HP instead); 5-minute cooldown
- **Natural Stealth** — Innate Sneak and Hide; can use both without class prerequisite; +10 starting value in each
- **Forage** — Can gather food and useful plants from the environment; excellent food quality bonus
- **Hearth-Sense** — +10 to all social skill checks; passive read on creature intent (friendly/neutral/hostile aura visible)
- **Small Profile** — −10% accuracy on ranged attacks against Halflings; +5% evasion vs melee

**Starting skill bonuses:** +10 Sneak; +5 Hide; +5 Foraging; +5 Pick Locks

---

### Dwarf
**Racial abilities:**
- **Infravision** — See heat signatures in complete darkness; no darkvision penalty underground
- **Stoneblood** — +20 resist vs poison and disease; Dwarves endure toxins that fell other races
- **Stonecunning** — +10 to detecting traps, assessing structural stability, and identifying crafted item quality
- **Sturdy Frame** — Knockback effects reduced by 60%; cannot be stunned by non-boss abilities
- **Forge-Rite** — +10 starting skill in Smithing; crafted metal items have +5 to quality floor
- **Stone Skin** *(active; PROPOSED 2026-10-19, not built)* — the Dwarf's skin turns to granite:
  a large cut to physical damage taken and no knockback for a short time, paid for by being
  **rooted in place** while it lasts, on a long cooldown. A stand-your-ground button, not a free
  defence ("Dwarves do not bend"). Starting numbers, all tuning knobs: 50% less physical damage,
  10 s, 10 min cooldown. **Open:** whether it also cuts magic damage. Precedent: Lineage II's
  Knight skill Ultimate Defense (huge physical and magic defence for 30 s, unable to move, in
  the Interlude and Epilogue versions); EverQuest's Monk Stonestance (60% less melee damage,
  12 s, 6 min reuse, no cost) and Warrior Defensive (paid for with 55% less damage dealt);
  World of Warcraft's Dwarf Stoneform (8 s, bleed, poison and disease immunity, +10% armour,
  3 min in Classic). Rules for the build: it does **not stack** with other damage cuts (the
  Warrior's Guard, the Shadow Knight's Dark Bond): the strongest one applies, the rule attack
  slows already follow. The race, the cooldown, the root and the cut are all the server's;
  the client only shows the granite tint. Considered: folding Sturdy Frame's knockback half
  into it.

**Starting skill bonuses:** +10 Smithing; +5 Mining; +5 Defense

---

### Half-Elf
**Racial abilities:**
- **Low-Light Vision** — Inherited from Elven parent; see clearly in near-darkness
- **Perceptive** — +10 to detecting lies, reading NPC intent, and noticing environmental details
- **Versatile Heritage** — Class advancement penalties reduced by 10%; slightly faster skill-gain rate in second-tier disciplines
- **Diplomatic** — +5 to faction standing checks when opening negotiations; can sometimes smooth hostile encounters to neutral

**Starting skill bonuses:** +5 to one weapon skill; +5 to one arcane or divine skill of your choice

---

### Ogre
**Racial abilities:**
- **Thick Hide** — Natural 5 AC; passive 5% physical damage reduction regardless of armor worn
- **Slam** — Natural attack: 15 base damage, no weapon required; can be used as an off-hand attack
- **Regeneration** — +1 HP/s at all times; not combat-gated; always active
- **Intimidating Presence** — Humanoid enemies have a 10% chance to hesitate (lose first attack) when engaging an Ogre

**Starting skill bonuses:** +10 2H Blunt; +5 1H Blunt; +5 Defense

---

### Troll
**Racial abilities:**
- **Regeneration** — Fastest natural HP regen of any playable race: +4 HP/s out of combat, +1 HP/s in combat; suppressed by fire or acid damage for 10s after being hit
- **Darkvision** — Bioluminescent eyes; see clearly in complete darkness
- **Scent** — Passive detection of hidden creatures and players within 15m; cannot be blocked by Hide or Sneak above a skill of 75
- **Thick Skin** — Natural 3 AC; minor passive physical damage reduction

**Starting skill bonuses:** +10 2H Blunt; +5 Defense; +5 Swimming

---

### Kel`varath
**Racial abilities:**
- **Natural Armor** — Scales provide 5 AC at all times, regardless of equipment worn
- **Infravision** — See in complete darkness; heat-signature detection in low-light conditions
- **Forage** — Can gather food and useful materials from wilderness environments
- **Claws** — Natural attack: 10 base damage; can strike as an off-hand attack without a weapon
- **Cold Resistance** — +15 resist to cold-based effects; −10 resist to fire-based effects (cold-blooded tradeoff)
- **Minor Regeneration** — +1 HP/s out of combat only (scales regrow slowly)

**Starting skill bonuses:** +5 H2H (Hand-to-Hand); +5 Sneak; +25 Swimming *(the user's call, 2026-12-01; was +5 here and +50 in `utility_passive.md`)*

---

### Minotaur
**Racial abilities:**
- **Infravision** — See clearly in near-darkness and underground environments
- **Gore** — Natural horn attack: 20 base damage; can be used as a primary or secondary attack
- **Stampede** — Active ability (60s cooldown): charge forward 5m and knock a single target back 5m; target stunned 2s on landing
- **Endurance** — Stamina pool 25% larger than other races; fatigue effects take longer to apply
- **Ancestor's Memory** — +10 to all WIS-based checks involving history, lore, and ancestor-spirit interaction

**Starting skill bonuses:** +10 2H Weapons; +5 Defense; +5 1H Weapons

---

### Fae
**Racial abilities:**
- **True Flight** — Functional flight; immune to fall damage; can navigate vertical terrain and bypass ground-level obstacles; flight speed equals run speed
- **Glamour** — Passive minor illusion aura: NPCs make a WIS check (DC 15) before attacking; failure causes 2s hesitation; active once per 30s
- **Fae Sight** — Can see through illusions (DC 30 check to see through Enchanter-tier illusions); detect invisible creatures within 10m
- **Tiny Profile** — −20% accuracy on all attacks against Fae; requires Fae-scaled equipment; some heavy armor categories unavailable
- **Ancient Clarity** — Immune to fear and panic effects; WIS-based saves get +10

**Starting skill bonuses:** +10 Illusion school; +5 CHA-based skills; +5 Perception

---

### Felhari
**Racial abilities:**
- **Low-Light Vision** — Predator night sight; see clearly in near-darkness and dim conditions
- **Claws** — Natural attack: 12 base damage; can be used as off-hand attacks or in H2H combat
- **Natural Stealth** — +10 Sneak at start; passive sound dampening while moving slowly
- **Keen Senses** — +15 to perception and hearing checks; detect hidden creatures within 20m by scent
- **Leap** — Active (30s cooldown): leap up to 6m horizontally or 3m vertically; can reach elevated terrain other races cannot

**Starting skill bonuses:** +10 H2H (Hand-to-Hand); +5 Sneak; +5 Tracking

---

### Kobold
**Racial abilities:**
- **Low-Light Vision** — Excellent underground sight; mild −5 penalty in direct sunlight conditions
- **Pack Tactics** — When fighting alongside at least one other Kobold: +8% attack, +5% evasion; bonus scales with pack size (max +20% at 4+ Kobolds)
- **Tunnelcraft** — +10 to underground navigation, detecting tunnels and structural weaknesses, and trap-setting
- **Small Frame** — −15% accuracy on attacks made by Large or larger enemies; +5% evasion bonus
- **Dragon-Kin Fortitude** — Passive: +10 resist vs fire-based effects

**Starting skill bonuses:** +5 Rogue skills (Pick Locks, Sneak); +5 Trap Setting; +5 Underground Navigation

---

### Half-Ogre
**Racial abilities:**
- **Thick Build** — Natural 3 AC; passive 3% physical damage reduction; knockback effects reduced by 40%
- **Slam** — Natural attack: 12 base damage; usable as an off-hand attack without a weapon
- **Imposing Presence** — Humanoid enemies have a 7% chance to hesitate (lose first swing) when engaging; CHA not penalized
- **Endurance** — Fatigue takes 20% longer to accumulate

**Starting skill bonuses:** +5 2H Weapons; +5 1H Weapons; +5 Defense

---

## In Design — Not Yet Implemented

*Draft blocks for races greenlit in `docs/design/race_expansion_brainstorm.md`
(2026-05-18). Not in `data/character_data.gd`; numbers are first-pass and unbalanced.
Race files: `docs/concepts/races/aerathi.md`, `vesperin.md`, `sylphari.md`.*

| Race | STR | STA | AGI | DEX | WIS | INT | CHA | Total |
|------|-----|-----|-----|-----|-----|-----|-----|-------|
| Aerathi | 80 | 60 | 99 | 85 | 70 | 65 | 70 | 529 |
| Vesperin | 55 | 55 | 90 | 80 | 65 | 85 | 95 | 525 |
| Sylphari | 60 | 60 | 80 | 70 | 95 | 80 | 75 | 520 |

*Signature stats: Aerathi take the game's highest AGI (99, mirroring Dark Elf/Gnome INT
99); Sylphari take the game's highest WIS (95, above Elf 85); Vesperin tie Fae for top
CHA (95) but are bard-coded rather than illusion-coded.*

### Aerathi (draft)
**Racial abilities:**
- **Glide** — While airborne, spread wings to glide: no fall damage, ~3m forward per 1m of descent
- **Raptor Sight** — Visual detection range doubled; +10 to perception checks at range
- **Talons** — Natural attack: 12 base damage; usable as an off-hand attack
- **Stoop** — Active (60s cooldown): diving strike while gliding; +5% weapon damage per meter of descent, capped at +100%
- **Hollow Bones** — Knockback distance against Aerathi +40%; carry capacity −15%

**Starting skill bonuses:** +5 H2H; +5 Archery; +5 Tracking

---

### Vesperin (draft)
**Racial abilities:**
- **Glide** — While airborne, spread wings to glide: no fall damage, ~3m forward per 1m of descent
- **Mimicry** — Can reproduce any voice or sound heard; Languages skill-up rate +50%
- **Songblood** — +10 starting skill in all Bard performance disciplines; own song effects last 10% longer
- **Vivid Plumage** — +10 to social/CHA-based checks; plumage as readable as a Felhari tail to those who know the flock
- **Hollow Bones** — Knockback distance against Vesperin +40%; carry capacity −15%

**Starting skill bonuses:** +10 Performance (Bard disciplines); +5 to any one casting school; +5 Foraging

---

### Sylphari (draft)
**Racial abilities:**
- **Photosynthesis** — +2 HP/s out-of-combat regen in direct sunlight; no bonus at night, indoors, or underground (interaction with planned food/water regen gating TBD)
- **Barkskin** — Natural 4 AC at all times, regardless of equipment
- **Sapblood** — +20 resist vs poison and disease; −15 resist vs fire (sap ignites)
- **Rooted** — While stationary: knockback reduced 60%; immune to trip effects
- **Seasonal Aspect** — Appearance shifts with the world calendar (spring blossom → summer green → autumn amber → winter dormant); cosmetic only in v1

**Starting skill bonuses:** +10 Foraging; +5 Alchemy; +5 to any one WIS-based casting school

