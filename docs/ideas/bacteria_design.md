# Bacteria Design

This document is a gameplay design scratchpad for the bacteria roster. It records possible identities and reusable behavior ideas; it is **not** a commitment to implement every listed bacterium or behavior.

The goal is to make enemies feel distinct while keeping the implementation composable. Real bacterial names are inspiration for memorable gameplay roles, not a promise of scientific simulation.

## Design Principles

- **Species identity is separate from behavior.** A species has an identity and base properties; reusable behaviors describe how it moves, attacks, defends itself, cooperates, or changes over its lifecycle.
- **Prefer composition over one-off code.** Several species should be able to use the same movement or attack implementation with different parameters.
- **Distinct role beats cosmetic variety.** Add a species when it changes the player's decisions, not merely because it has a different name or color.
- **Instance state stays per bacterium.** Health, current movement state, wave membership, and resistance buffs belong to the instance, not the shared species definition.
- **Preserve determinism.** Any random choices used to generate encounters or initialize behavior must come from the game's seeded RNG rules.
- **Keep the first version small.** Refactor the existing four species before expanding the roster.

## Behavior Vocabulary

These are possible reusable building blocks, not a required checklist.

### Movement

| Behavior | Gameplay effect | Notes |
|---|---|---|
| Straight | Direct, predictable approach | Useful baseline |
| Sine | Sweeping side-to-side path | Existing behavior candidate |
| Zigzag | Alternating directional changes | Existing behavior candidate |
| Scatter | Irregular, evasive movement | Bound randomness and keep it seeded |
| Sweep | Broad lateral movement across the play area | Can pressure a region |
| Charge | Telegraph, then accelerate toward a target | Needs readable wind-up |
| Orbit | Circles a point or target | Creates a different spatial threat |
| Burrow / Reposition | Temporarily leaves the normal path, then re-enters | Potentially harder to read; use sparingly |
| Formation-following | Maintains a position relative to a leader or group | Depends on group coordination |

### Attack

| Behavior | Gameplay effect | Counterplay to consider |
|---|---|---|
| Contact | Damages on contact | Baseline collision threat |
| Charge | Commits to a fast attack after a tell | Dodge during the tell |
| Ranged | Fires a projectile or area attack | Avoid projectile / interrupt |
| Spawn | Creates smaller threats or spores | Prioritize before the field fills |
| Support | Buffs or protects nearby bacteria | Remove the support unit |
| Area denial | Temporarily makes part of the arena dangerous | Move to safe space |

### Defense

| Trait | Gameplay effect | Tuning caution |
|---|---|---|
| Normal | Baseline damage and health | Default |
| Armored | Reduces incoming damage or has a protective shell | Avoid making it feel immune |
| Hardy | More maximum health | Already related to the planned resistance-buff system |
| Resistant | Reduces damage taken | Must be balanced with weapon effectiveness/weakness |
| Evasive | Harder to hit due to movement | Avoid combining too freely with high durability |
| Shielded | Protected while a condition or ally remains | Communicate the protection clearly |

Defense traits that describe a permanent species identity should be distinguished from **resistance buffs**, which are per-instance progression gained when a bacterium returns after fleeing.

### Group Behavior

| Behavior | Gameplay effect |
|---|---|
| None | Acts independently |
| Swarm | Gains threat through numbers or coordinated movement |
| Protect | Stays near or shields another unit |
| Leader / Follow | Followers coordinate around a leader |
| Pair | Two units move or attack in a linked pattern |
| Split pressure | Group approaches from separated directions |

### Lifecycle

| Behavior | Gameplay effect | Caution |
|---|---|---|
| Normal | Spawn, act, die or flee | Baseline |
| Split | Produces smaller units on death or at a health threshold | Can multiply entity counts quickly |
| Spore | Leaves a lingering hazard or creates a new threat | Needs clear visual feedback |
| Reposition | Temporarily withdraws and re-enters from another location | Must not conflict with flee/return rules |
| Phase change | Changes behavior at a clear health or time threshold | Keep transitions readable |

Lifecycle behavior is separate from the game's existing **fleeing and returning** system. Fleeing is a wave-resolution and difficulty-escalation mechanic; it should not be accidentally duplicated by a species' own repositioning behavior.

## Current Species: First Refactoring Targets

These are working gameplay directions based on the current roster. Adjust them after testing; they are not final balance specifications.

### Strep

- **Current movement:** Sine dive.
- **Possible identity:** Swarm / pressure through numbers.
- **Potential composition:** Sine movement plus group behavior.
- **Design question:** Does it become more threatening in groups, or is its role simply to be a relatively straightforward common enemy?

### Staph

- **Current movement:** Scatter dive.
- **Possible identity:** Durable, armored, or disruptive.
- **Potential composition:** Scatter movement plus a defensive trait.
- **Design question:** Is its challenge durability, unpredictability, or both? Avoid stacking high durability and high evasion before either is tuned.

### E. coli

- **Current movement:** Zigzag dive.
- **Possible identity:** Fast, direct pressure.
- **Potential composition:** Zigzag movement plus increased speed or a charge attack.
- **Design question:** What makes it distinct from a generic fast enemy?

### Pseudomonas

- **Current movement:** Sweep dive.
- **Possible identity:** Mobile, erratic area pressure.
- **Potential composition:** Sweep movement with a later adaptive or repositioning behavior.
- **Design question:** Does it control space, force movement, or simply move unpredictably? Choose one primary role first.

The existing mapping is a starting point, not a requirement that each species keep its current movement forever.

## Candidate Roster

Add these only when they create a useful encounter role. Names are inspired by real bacteria, but the mechanics below are fictional game abstractions.

| Candidate | Possible gameplay identity | Reusable building blocks | Main risk |
|---|---|---|---|
| **Salmonella** | Aggressive pursuer | Fast movement, charge or contact pressure | Overlaps with E. coli unless its attack pattern differs |
| **Clostridium** | Spore-maker or persistent hazard | Spore lifecycle, area denial | Too many lingering threats clutter the arena |
| **Klebsiella** | Tank or protector | Armored defense, protect group behavior | Can create an overly durable cluster |
| **Helicobacter** | Trickster / repositioner | Erratic movement, burrow or reposition | Unpredictable movement can feel unfair |
| **Vibrio** | Fluid, sweeping movement | Sweep, curved paths, fast movement | Could be only a visual variation without a unique role |
| **Bacillus** | Durable spore-former | Armor, spore lifecycle | Risks overlapping with Clostridium |
| **Neisseria** | Paired attackers | Pair/group behavior, coordinated approach | Pairing needs to be obvious and readable |
| **Enterococcus** | Resistant specialist | Defensive trait, steady movement | Can overlap with the existing buff system |
| **Borrelia** | Spiral / winding movement | Orbit, curved or looping path | Complex paths must remain legible |
| **Mycobacterium** | Elite or mini-boss | High durability, phase change, clear telegraphs | May belong in boss/elite design rather than the normal roster |
| **Chlamydia** | Two-stage lifecycle | Phase change, temporary vulnerability | A multi-stage state machine may be too expensive early |

### A Sensible First Expansion

Do not build the entire candidate roster at once. After the current four species work under the compositional model, pick at most two new candidates that add different player decisions. For example:

- **Clostridium:** introduces a lifecycle or area-denial problem.
- **Klebsiella:** introduces a protected-group or durable-frontline problem.

This tests whether the architecture supports new behavior combinations rather than just renaming the existing dive types.

## Encounter Composition Ideas

The generator can eventually build encounters from compatible pieces:

**Species + behavior configuration + formation + entry pattern**

Possible combinations:

- **Protected swarm:** a durable protector surrounded by swarm enemies.
- **Fast pressure:** a quick pursuer mixed with ordinary enemies that occupy the player's attention.
- **Spore field:** a spore-maker supported by enemies that make it harder to reach.
- **Split attack:** paired or coordinated enemies enter from different regions.
- **Mixed movement:** predictable enemies establish a baseline while one unpredictable enemy changes the player's movement choices.

These are design sketches. The generator should not freely combine every behavior with every species: combinations need to be valid, readable, and playtested.

## Suggested Implementation Order

1. Finish and verify the current level/wave lifecycle slice.
2. Identify the behavior data and instance state the existing four species need.
3. Refactor the four existing species without adding new mechanics.
4. Verify the same seed still produces the same generated content and behavior setup.
5. Add one new behavior that is shared by at least two species.
6. Add one or two new species using existing building blocks.
7. Expand encounter composition only after the individual roles are fun and understandable.

## Questions to Answer During Prototyping

- Which behavior categories need to be independent, and which can simply be parameters of an existing behavior?
- Can a species have one primary movement behavior and optional traits, rather than requiring every behavior category to be filled?
- How are behavior transitions represented without spreading species-specific switches through the update loop?
- Which combinations are invalid or likely to be unfair?
- What visual tells communicate armor, charging, spawning, protection, or a phase change?
- How can the debug overlay reveal a bacterium's species, behavior, and instance buffs while tuning?
- Which generated choices need their own deterministic RNG stream?

## Scope Reminder

This document is a **possibility space**, not the current implementation plan. Keep the current roadmap slice focused. The behavior architecture belongs in Deferred until level advancement, wave resolution, fleeing/returning, buffs, and verification are complete.

