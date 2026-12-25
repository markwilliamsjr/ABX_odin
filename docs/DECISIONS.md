# Decisions

Current decisions only, compressed to what still constrains the project. The
full pre-compaction record, including superseded entries and their original
rationale, is kept verbatim in `archive/DECISIONS-history.md`.

**Foundations:**
[Documentation conventions](#documentation-conventions) ·
[Game structure](#game-structure) ·
[Level composition](#level-composition) ·
[Enemy counts](#enemy-counts) ·
[Early-level determinism](#early-level-determinism) ·
[Range semantics](#range-semantics)

**Waves and pressure:**
[Wave resolution and membership](#wave-resolution-and-membership) ·
[Wave pressure](#wave-pressure) ·
[Wave handoff](#wave-handoff) ·
[Fleeing and returning](#fleeing-and-returning) ·
[Flee scope](#flee-scope) ·
[Return scope](#return-scope) ·
[Return queue mechanics](#return-queue-mechanics) ·
[Flee animation phase](#flee-animation-phase) ·
[Flee threshold](#flee-threshold) ·
[Flee threshold scaling](#flee-threshold-scaling)

**Buffs and damage:**
[Resistance buffs](#resistance-buffs) ·
[Buff storage representation](#buff-storage-representation) ·
[Buff magnitude scaling](#buff-magnitude-scaling) ·
[Weapon weakness removed](#weapon-weakness-removed)

**Systems:**
[Bacteria identity and behavior](#bacteria-identity-and-behavior) ·
[Determinism](#determinism) ·
[Seeding](#seeding) ·
[Frame pacing](#frame-pacing) ·
[Settings persistence and fallback](#settings-persistence-and-fallback)

**Survival:**
[Player survival and damage](#player-survival-and-damage) ·
[Health restore policy](#health-restore-policy) ·
[Regenerative shield](#regenerative-shield)

**Structure and presentation:**
[State machine](#state-machine) ·
[Menu and debug entry](#menu-and-debug-entry) ·
[Sequencing](#sequencing) ·
[Vet review cadence](#vet-review-cadence) ·
[Formation position and species](#formation-position-and-species) ·
[Background composition](#background-composition)

## Documentation conventions

**Decision.** `ARCHITECTURE.md` describes intent, the game as designed.
`PROJECT.md` describes current state. `DECISIONS.md` records why. `ROADMAP.org`
holds remaining work. `SESSION.md` holds the working context. `TUNING.md`
collects provisional numbers.

**Reason.** The design is ahead of the implementation; reading intent as
shipped behavior makes the architecture look wrong when it is not.

**Consequences.**
- A gap between `ARCHITECTURE.md` and the code is unfinished work, not a
  contradiction.
- Only `PROJECT.md` claims systems exist, so only it needs an explicit
  current-state label.
- Every `ARCHITECTURE.md` mechanism is intent until code exists for it.

## Game structure

**Decision.** A level is a sequence of waves. Some levels contain one wave;
others contain more.

**Reason.** Gives the `[MAX_WAVES]Wave` array meaning and distinguishes
`wave_index` (position in the current level) from `wave_count` (the level's
total).

**Consequences.**
- `Level.wave_count` is the current level's own total, drawn from the level
  seed; a separate `wave_index` tracks position. Nothing accumulates across
  levels. An earlier reading of `wave_count` as a run-wide total is superseded.
- `ARCHITECTURE.md` describes a wave's contents but not what a level is; this
  section closes that gap.
- The level-end condition is that all of a level's waves are resolved.

## Level composition

**Decision.** The number of waves in a level is a seeded random draw whose
range grows with level.

**Reason.** It makes level structure part of what the seed determines, matching
the procedural-generation goal.

**Consequences.**
- The RNG is consulted for level structure, not only wave contents. That is a
  deliberate widening of where randomness enters.
- The draw is clamped to `MAX_WAVES`.
- The level ends when all its waves are resolved.

## Enemy counts

**Decision.** `3 + level * 2` is a level-wide enemy budget, split across the
level's drawn waves in `level_init`:

- `base = budget / wave_count`; the remainder goes one each to the earliest
  waves, so shares sum to the budget.
- Every share has a floor of `WAVE_ENEMY_FLOOR` (currently 5), and the floor
  wins: if `wave_count * WAVE_ENEMY_FLOOR > budget`, the level exceeds its
  budget.
- Each share then takes a seeded jitter, clamped to
  `[WAVE_ENEMY_FLOOR, MAX_ENEMIES]`.

Naming follows the split: `enemy_budget` for the level, `enemy_count` per wave,
and `wave_init` takes the count explicitly.

**Reason.** The intent was always a level budget, but `wave_init` never saw
`wave_count` and the value had drifted to per-wave: a level-10 level fielded
69–138 bacteria against a budget of 23. The shared name hid the drift, and the
roadmap's threshold table was written against the drifted meaning. Passing the
count explicitly makes the input visible at the call site, following the
`level_number` precedent. Floor-wins was chosen over shrinking the drawn wave
count because `wave_count` is a seeded structural draw, and over a soft floor
because a one- or two-enemy wave makes the flee threshold meaningless.

**Consequences.**
- Under the 3A.1 cap (wave count at most
  `budget / ASSUMED_MIN_ENEMIES_PER_WAVE`, both constants 5), the base split no
  longer needs the floor to raise a level's total. The ±1 jitter can still push
  a level above budget by up to the wave count. The `max(share, floor)` path
  stays as a defensive guard and triggers only if the floor and cap are tuned
  apart.
- Per-wave size stays at or above 5; level length carries most of the growth.
  The older 3–6 range was from the floor-3 era.
- The `MAX_ENEMIES` clamp is defensive: `3 + level*2` exceeds 50 from level 24.
  Shares are clamped at the split; fill redistribution also clamps the target
  wave and drops any overflow, which the shortfall log explains. The budget
  formula is a first pass and may need tuning by feel for later levels.
- The threshold stays scale-free (per-mille destroyed) despite coarse
  small-wave fractions.
- The jitter band is ±1; it was ±3 when shares were assumed to be 5–43.
- Fill handoff can move a shrunk wave's remainder into a later wave, so a final
  count can exceed its initial share. The sum still tracks the budget, and a
  same-seed no-input replay stays identical.

## Early-level determinism

**Decision.** Generation variance ramps with level; early levels are close to
authored.

- **Wave count:** a seeded per-level weighted draw over `1..cap`, where
  `cap = clamp(budget/5, 1, MAX_WAVES)`. The one-wave weight comes from
  `ONE_WAVE_PERMILLE` (table in `TUNING.md`); the remainder is uniform over
  `2..cap`. Levels 1–3 are forced to one wave by the cap.
- **Per-wave count jitter:** 0 in block 0, ±1 from block 1 onward.
- **Entry point:** levels 1–2 pin entry to top-center (`ENTRY_POINTS[2]`);
  levels 3+ draw from the full set.

**Reason.** The determinism contract says the same seed reproduces a run; it
says nothing about how much changes when the seed changes. The intended feel is
an authored opening that becomes procedurally varied. Without the ramp, block
0's `1–4` wave range was the most seed-sensitive part of the run.

**Consequences.**
- Level 1 is structurally identical across seeds: one wave of five, same
  formation, top-center entry. Its threshold still varies over 900–999, which
  is unobservable at five enemies.
- Degenerate ranges no longer arise under inclusive semantics; the band-0
  jitter skip is a rule, not a panic guard.
- With the cap at `budget/5`, base shares are at least 5, so the floor no
  longer raises a level's total; jitter can still push it above budget.
- The weighted draw removes the old block-start discontinuity: a later level
  can still draw one wave. It does not promise later levels draw large
  clusters more often.
- If formation regions multiply, the pinned entry slice must hold at least
  `region_count` points.
- Later variance sources (formation variety, species choice) should be gated
  by level the same way.

## Range semantics

**Decision.** Ranges are inclusive, and the documented ranges are the source of
truth. Draw sites pass `hi + 1` to `rand.int_range` (exclusive at the top)
rather than rewriting the range.

**Reason.** The count jitter and flee-threshold spread were written as
inclusive; one description is better than two. With exclusive bounds the ±1
jitter produced only `-1` and `0`, making waves systematically smaller.

**Consequences.**
- Every draw of this kind adds one to its upper bound. A draw that keeps the
  API's native exclusive bound is a bug.
- Guards that existed only to avoid a collapsed-range panic are redundant. The
  `cap <= 1` early return is kept to skip the draw for levels 1–3, and band-0
  jitter still skips.
- The flee-threshold spread is symmetric ±50.
- Existing seeds regenerate differently; empirical distributions must be
  re-derived.

## Wave resolution and membership

**Decision.** Membership is carried by the bacterium, not the wave.

- The `Bacteria` pool lives in `Level`. Each wave stores its own index; each
  bacterium stores its owning wave index and clears it when it leaves play.
  Wave identity is `(level_number, wave_index)`, derived where needed.
- Ownership is its own invariant, not a cached view of `hot.active`. The
  sentinel is `-1` because 0 is valid. `level_init` zeroes the pool then writes
  the sentinel into every ownership slot. Death and fleeing both clear it.
- Each wave tracks `destroyed_count` and `fled_count`; `resolved` is their sum,
  with no third field. A bacterium killed while `.Fleeing` counts as destroyed,
  not fled, because fled increments at phase finish.
- The threshold test runs after spawning finishes and with at least one member:
  `spawn_finished && spawn_count > 0 &&
  destroyed_count * 1000 >= spawn_count * threshold_permille`. It sets
  `threshold_crossed` once.
- A wave completes when `spawn_finished`, `spawn_count > 0`, and
  `resolved == spawn_count`.
- The resolution pass runs after spawn and dive updates. It advances
  `wave_index` exactly once per completed wave and sets `Level.level_end` when
  it reaches `wave_count`. `.Level_Transition` owns the actual transition.
- Deaths are attributed when health reaches zero, at the collision site, which
  receives the level.

**Reason.** `enemy_indices` described slots at spawn time, but
`find_free_bacteria_slot` recycles a slot as soon as its occupant dies, so one
index could describe two bacteria and dead indices lingered. Ownership is the
smallest identity that survives recycling. The pool belongs to the level
because that is its lifetime; the seed, state, and roster are what survive. The
spawn gate protects the denominator, and `spawn_finished` rather than
`spawn_count == enemy_count` means "no more will spawn", which is the property
the denominator needs. The `spawn_count > 0` term keeps a zero-spawn wave from
completing on frame one and hiding a generation bug.

**Consequences.**
- `level_init` is the single reset authority; a forgotten reset is silent.
- `Bacteria` moved from `World` to `Level`; update, collision, rendering, and
  the overlay read it through the level.
- `enemy_indices` is deleted; the formation check, diver count, and selection
  scan by ownership.
- A zeroed `BacteriaCold` is not "not in play"; the sentinel pass is part of
  the reset.
- A failed spawn must not increment `spawn_count`.
- A shortfall wave still forms up and resolves against `spawn_count`, not the
  budget.
- `wave_init` resets the wave index, counters, timers, and flags;
  `level_init` resets `level_end`, `wave_index`, and the pool.
- Temporary `fmt` logging is the verification channel until the Clay overlay
  lands.

## Wave pressure

**Decision.** Difficulty is carried by three properties; peak cluster size is a
rhythm knob.

- **Peak floor:** no wave below five, the level-1 peak. This is the only
  monotonic guarantee about cluster size.
- **Total pressure:** the `3 + level*2` budget, non-decreasing, is the main
  structural ramp.
- **Sustained occupancy:** average alive over play is non-decreasing.
  Deliberate lulls and the fake-out telegraph are excepted.
- **Wave count:** a per-level weighted draw over `1..cap`
  (`cap = clamp(budget/5, 1, MAX_WAVES)`); the one-wave weight falls with level
  to a ~5% floor.

**Reason.** Level 2 could drop the largest cluster from five to four while the
budget rose. A floor of five makes peak and wave count trade off
(`peak <= budget - 5*(count - 1)`), so guaranteeing a rising typical peak would
force most high levels into one huge wave and remove the handoff. The budget
and occupancy carry the ramp instead.

**Consequences.**
- Wave count stays seeded; no run history enters it. Level 1 stays one wave of
  five.
- Peak may shrink at a later level, as long as the floor holds and occupancy
  does not fall.
- Later levels trade cluster size for more handoffs; big waves remain possible
  through the odds floor, not typical.
- A bound alone is not enough if waves stay sequential; this depends on "Wave
  handoff".
- Flee thresholds and buff scaling are untouched.
- Fill is one burst per handoff, not a continuous plateau, so occupancy is an
  average.

## Wave handoff

**Decision.** Each wave has a handoff mode describing how it starts relative to
the previous wave:

- **`.Replace`:** starts only after the previous wave fully resolves.
- **`.Fill`:** starts while the previous wave is alive, once
  `free * 1000 >= arriving.enemy_count * arriving.seat_permille`, gated on the
  previous wave's `spawn_finished`, where `free` is the previous wave's vacated
  slots (`resolved` = destroyed + fled).

Wave 0's mode is drawn for seeding consistency but ignored. Both modes start
from the same budget share; the level budget is unchanged. A shrunk fill wave's
remainder moves to another wave. `seat_permille` is the fraction of the arriving
wave that must be seatable before it starts; it falls across level blocks with
seeded per-wave variance, so early blocks wait for near-complete seating and
later blocks admit partial refills. Mode is a per-wave seeded draw with a
block-varying probability: early blocks mostly fill, later blocks mixed. The
final wave is seeded like every other wave.

Fill waves fill literal gaps: slots vacated by the previous wave's dead
members, snapshotted by stored formation-slot index at activation and not
extended by later deaths. If the fill share exceeds the snapshot, the wave is
shrunk to it and the remainder moves to the nearest not-yet-spawned wave; with
no later wave, it stays and spills into its own formation. A fill wave enters
through its own entry point and path; the borrowed slot supplies only the
destination.

Formation generation is deferred from `level_init` to a wave's first
activation, after redistribution. A `.Replace` wave after a run of `.Fill`
waves is the fake-out beat: it may get a short lull and telegraph, decided by a
seeded block-scaled probability (rare early, common late). The beat is armed by
a fill and disarmed when it fires. A wave still ends only when its own members
resolve.

**Reason.** The player wants sustained pressure rather than a burst and a
pause. Literal gap filling avoids two bacteria at one position. Falling
`seat_permille` makes early blocks wait until the arriving wave can almost fully
seat, while later blocks admit smaller partial refills that keep pressure up.
Replace waves give a distinct rhythm and the fake-out. Seeding keeps generation
deterministic and the finale unpredictable. One budget share preserves the
count invariant, and moving the remainder keeps the level total exact.

**Consequences.**
- `wave_index` alone no longer says what is active; the bounded active window
  stays, and activation follows the mode.
- Ownership stays on the bacterium by wave index; a borrowed slot is owned by
  the new wave.
- `spawn_finished` gating is mandatory.
- Gap filling cannot rely on the wave's own formation positions; slots are
  matched by stored index, because different waves can generate identical
  coordinates. 3A.3 and 3A.4 must preserve this.
- The snapshot is one-shot; deaths after activation are not refilled.
- Composite formation slots are ordered layer first (frame) within each
  region, so fill borrowing seats borrowed destinations into outer slots
  first (3A.8).
- The fill wave's path is its own.
- Deferred generation means final size drives layout; the layout still derives
  from the wave seed.
- Shrink and redistribute make composition depend on player kills; decisions
  stay deterministic given state.
- The mode and `seat_permille` use `(wave_seed, .Handoff, 0)` and `(…, 1)`; the
  fake-out roll uses `(…, 2)`.
- The lull and telegraph are presentation; they must not become a general
  between-wave pause, and the flee animation must not gate a fill spawn.
- The finale is probabilistic, not guaranteed.
- Only the last wave flees, so a mid-level fill wave resolves by destruction.
- Resolution, the roster tick, and level end are unchanged.

Open: the exact `seat_permille` table and spread, mode probabilities, fake-out
probability, lull duration, and the intensity rule are tuning (`TUNING.md`).

## Fleeing and returning

**Decision.** Only the last wave can flee (see "Flee scope"). When it does, the
fraction destroyed reaches a per-wave threshold in per-mille, drawn once per
wave at spawn and compared deterministically thereafter. Fled bacteria
withdraw and return in a later wave, strengthened by resistance buffs and
restored to spawn max health. Strengthening is resistance only; bacteria never
change species.

**Reason.** One roll preserves determinism. Fleeing-and-returning is the
difficulty-escalation mechanism: bacteria that fled are bacteria the player did
not kill. Resistance rather than transformation keeps species definitions
immutable and the return path simple.

**Consequences.**
- Fleeing is not a fail-state escape; it is the difficulty engine.
- Resolution has three cases: dead, fled (resolved and scheduled), still alive.
- The roster lives on `World` and survives level boundaries.
- Return scheduling must be seeded.
- No species promotion, ever.
- `species_unlocked` is wired into spawn variety; returners keep their
  species.
- Wall-clock time must not appear in generation or threshold decisions.
- This is a partial realization of adaptive composition; true composition bias
  is Phase 9.

## Flee scope

**Decision.** Only the last wave of a level can flee. Earlier waves must be
fully destroyed; crossing their threshold does nothing. The last wave draws and
uses its threshold as before, and its survivors enter the roster. A
fleeing-prohibited level uses `1000` on the last wave.

**Reason.** Per-wave fleeing grew the roster throughout a level and let waves
end un-cleared. Concentrating escape on the last wave makes each earlier wave a
real gauntlet and turns the flee into a level-closing event that shapes the next
level's opening.

**Consequences.**
- Mid-level waves resolve only by destruction; a level has at most one flee
  event.
- Buff rolls, `fled_count`, and roster pushes happen only on the last wave.
- The last wave can be `.Fill` or `.Replace`; its flee phase finishes before
  resolution and the transition.
- Effective threshold scaling still applies on the last wave.
- The threshold is still drawn per wave (unused on non-last), so the seeding
  graph is unchanged.
- `Wave` must know it is last, by a stored flag or an argument. Do not infer it
  from `wave_index`, which advances.
- Verify: a non-last wave below its threshold does not flee or push; the last
  wave flees normally; a boss last wave does not.

## Return scope

**Decision.** The pending roster lives on `World` and survives level
transitions. A fled bacterium is scheduled for the next wave, one queue step.
Because only the last wave flees, that is the next level's opening wave. The
queue is FIFO. Carried bacteria may flee again, with a fresh buff roll and
health restore; there is no escape counter. At a boss level all bacteria must be
destroyed, since fleeing is prohibited there: bosses are the roster's pressure
valve.

**Reason.** Dropping the roster at level end makes fleeing on the final wave
free, and that is exactly where the threshold is most likely crossed.
Special-casing the final wave would make the climax less dangerous.
Bosses as the flush point bound indefinite re-fleeing, which the five-slot cap
alone cannot.

**Consequences.**
- `Level_Transition` must not clear the roster.
- No escape counter exists; the five-slot cap is load-bearing, and a sixth
  escape replaces the oldest buff.
- The roster can grow faster than fresh spawns; late levels may become
  returner-heavy. That is a tuning concern, not a structural one.
- Bosses are part of the difficulty architecture, not purely cosmetic.
- A level needs a fleeing-prohibited flag even before boss content exists.
- Deferred to Phase 8 and tracked in `ROADMAP.org`: boss shape, whether the
  roster enters the boss level, whether fleeing is disabled or buff-free, and
  whether a threshold is rolled.

## Return queue mechanics

**Decision.** The roster is a FIFO on `World`, capped at `MAX_ENEMIES`. Each
entry stores species, buffs, and `waves_until_return`. A fleeing bacterium is
added with delay one. On wave completion every positive delay decrements;
entries at zero are due. Due entries are consumed at spawn time before fresh
bacteria, each taking one of the wave's existing spawn slots. Overflow stays
due. When full, adding drops the oldest entry.

**Reason.** Reusing the next wave's slots keeps `enemy_count`, the formation,
and the `MAX_ENEMIES` bound unchanged; adding returners on top would need extra
positions. FIFO is deterministic and reads as queue order.

**Consequences.**
- `spawn_count` includes returners, so they count toward the threshold
  denominator and must resolve.
- A returner can flee again and gain another buff.
- A backlog may take several waves to clear; that is intended.
- `world_init` initializes the roster; `level_init` and `Level_Transition`
  must not clear it.
- It is a compact array with the oldest at index 0; pushes and pops shift only
  the filled portion.
- Returners keep species and restored health, and use the next wave's entry
  path and formation position.
- The delay tick runs at completion of the wave fled from, after the flee
  push. Update order is load-bearing: flee finish before resolution, or an
  entry returns a wave late.

## Flee animation phase

**Decision.** The flee response is a wave phase, zero-duration in 1.3.
Crossing marks remaining owned bacteria `.Fleeing` and activates the phase, but
does not advance the wave. Advancement waits for the phase. At finish each
survivor is pushed into the roster, `fled_count` is incremented, ownership is
cleared, and the slot deactivated. Fleeing bacteria stay targetable; a phase
kill counts as destroyed, is not pushed, and is not fled. The animation later
adds duration and exit motion without changing resolution or roster ownership.

**Reason.** Waiting avoids advancing while bacteria are still leaving and
avoids a visual-only representation outside the pool. Keeping them targetable
makes the escape contestable.

**Consequences.**
- `fled_count` is complete only at finish.
- The `flee_phase_active` gate in `wave_resolution_update` is load-bearing: if
  every fleeing bacterium is killed mid-phase, `destroyed_count` alone reaches
  `spawn_count` before finish runs.
- A killed fleeing bacterium does not return; the roster's rhythm depends on
  denying escapes.
- The zero-duration phase leaves one insertion point for the animation.
- The animation is presentation and must decide nothing.

## Flee threshold

**Decision.** Each wave draws its threshold once at spawn from
`derive_seed(wave_seed, .Level, 0)`. Only the last wave uses it (see "Flee
scope"). It is a per-mille integer fraction destroyed, not remaining. Crossing
is integer: `destroyed * 1000 >= spawn_count * threshold_permille`. The rolled
value is the base; "Flee threshold scaling" defines the effective value.

The curve is a half cycle of a raised cosine over 20 levels:
`t = clamp((level - 1) / 20, 0, 1)`, `base = 500 + 225 * (1 + cos(pi * t))`.
A per-wave spread of ±50 is drawn around it, then clamped to `[500, 1000]`.
The numbers are in `TUNING.md`.

**Reason.** Direction was the whole problem: the old `WaveParams.threshold =
0.8` was ambiguous between destroyed and remaining, and reading it as remaining
inverts difficulty. Naming the quantity destroyed and storing per-mille makes
it unambiguous and diffable in logs. The curve is flat at both ends and
steepest mid-run. The spread is applied before the clamp, so the upper bound is
exactly sufficient at level 1.

**Consequences.**
- Only the last wave uses its draw.
- The 500 floor and 20-level span are shape choices, expected to be tuned.
- `WaveParams.threshold` is removed; the seed is the only source.
- The spread is the inclusive ±50 (see "Range semantics").
- Small waves make crossings coarse, but the threshold stays scale-free.
- `flee_prohibited` skips the draw and uses `1000`; it is verified by a
  temporary edit and becomes a boss setting in Phase 8.

## Flee threshold scaling

**Decision.**
`effective = clamp(base + 50 * max_buff_count, 500, 1000)`, using the highest
buff count among the wave's active owners, evaluated at the crossing test
rather than stored.

**Reason.** A carried bacterium should fight harder before escaping; the max
prevents a veteran from being diluted by fresh bacteria, and recomputation means
killing the resistance source makes the rest easier to rout.

**Consequences.**
- One heavily buffed bacterium anchors the whole wave's flee point.
- The overlay shows the base unless extended; logs should carry both values.
- The 50 is a tuning constant.
- Only the last wave evaluates it, so it is felt once per level.

## Resistance buffs

**Decision.** Fleeing bacteria gain resistance buffs on return. Buffs are
per-instance, in a fixed array of five slots on `BacteriaCold`. Each escape
rolls a category from the full set, so repeats are allowed by design. The roll
happens at the flee event and is stored on the roster entry. A sixth buff
replaces the oldest. Categories: **Hardy** (+max health), **Resistant** (reduced
damage), **Biofilm** (absorbs the first N hits), **Frenzied** (+speed). A
returning bacterium keeps identity and species; health is restored to spawn max,
which may itself be buffed.

**Reason.** Resistance models bacteria under pressure and keeps species
definitions immutable. Five slots is consequential and fixed-size, matching the
SoA layout; buffs vary per individual, so they cannot live in `BACTERIA_DEFS`.
Rolling from the full set is simpler and gives more variance.

**Consequences.**
- Buffs live on the instance, not in `BACTERIA_DEFS`.
- Roster entries are self-contained: species, buffs, delay.
- Rolls are seeded from `derive_seed(wave.seed, .Buff, slot_index)`.
- The roll is taken at flee begin and copied at finish; a phase kill discards
  it.
- Each escape compounds a buff plus a full health restore, which is intended.
- Frenzied stacking is the runaway risk; additive-with-cap bounds it.
- Resistant has no weapon-weakness interaction.
- Open (held loosely): the buff visual channel, not needed before the skill
  tree.

## Buff storage representation

**Decision.** Buffs are stored as `[MAX_BUFFS]BuffInstance` plus `buff_count`.
A `BuffInstance` holds a category and the rolled permille fraction of that
category's ceiling. Slots stay chronological; a sixth buff shifts slots 1–4
down and is written at index 4, so index 0 is oldest. `max_health` lives on
`BacteriaHot`, beside `health`.

**Reason.** Magnitude varies per escape, so it is instance data. Storing it with
the category keeps append and shift atomic and the entry self-contained.
`BUFF_DEFS` keeps the ceiling and unit. Chronological order reads naturally in
logs. `max_health` is combat state.

**Consequences.**
- `bacteria_buff_add` is the append path; restoring a roster entry copies the
  whole array and count, not repeated adds.
- `bacteria_init` clears buffs before copying stored buffs onto a reused slot.
- The return path must compute buffed `max_health` before restoring health.
- The total cap is applied at read time by `buff_total`, not at roll time.
- `BuffCategory` order is frozen: Hardy, Resistant, Biofilm, Frenzied.
- Hardy is ordinal zero, so unused slots past `buff_count` read as Hardy;
  consumers must iterate to `buff_count` only.

## Weapon weakness removed

**Decision.** Weapon weakness is removed. `WeaponDefinition` carries one
`damage` value, and `BacteriaDefinition.weakness` is deleted. `WeaponType`
stays as identity. The player starts with Balanced; PCN and PMX unlock through
the skill tree (Phase 7), which also adds switching. Weapons will differ by a
damage-versus-fire-rate tradeoff; current damage values are placeholders.

**Reason.** The weakness system could not be made to work in play. A
non-functioning mechanic adds branching without a decision the player can make.
The skill tree gives progression without requiring every weapon to have a
matching weakness.

**Consequences.**
- `calculate_bullet_damage` is deleted; the collision path applies weapon
  damage, then resistance buffs.
- The unused `bacteria_def` local in `collision_update` must be removed with
  the call.
- PCN and PMX are stat-identical placeholders until Phase 7.
- `PROJECT.md`'s claim that weapon selection was implemented was wrong and is
  corrected.
- Weapon progression is entirely Phase 7.
- Resistant's weakness interaction is closed.

## Buff magnitude scaling

**Decision.** Every buff roll produces a normalized fraction in permille of a
per-category ceiling. `BUFF_DEFS` stores `max_magnitude` in the category's own
unit: Hardy in percent of base health, Resistant in permille damage reduction,
Biofilm in hit count, Frenzied in percent of base speed. The fraction's range
depends on the 5-level block; the bands are in `TUNING.md`. Total magnitude per
category is clamped to that ceiling: additive-with-cap, never free
multiplication. Biofilm floors at one hit. Category is drawn first, then the
fraction, from `derive_seed(wave.seed, .Buff, slot_index)`; the draw order is
part of the seeded contract.

**Reason.** Early escapes should be small and late ones enormous, with a seeded
lucky/unlucky spread inside each band. One normalized curve gives every
category the same shape while each keeps its unit. Additive-with-cap answers
Frenzied stacking and bounds `speed_scalar`. The cap is per-category because
the units differ.

**Consequences.**
- `BuffDefinition.magnitude` becomes `max_magnitude`; `BuffInstance` stores the
  fraction, and effective magnitude is computed at the application site.
- The cap is enforced at read time in one helper; a sixth escape still replaces
  the oldest slot.
- Hardy and Frenzied apply in `bacteria_init`; Resistant and Biofilm at the
  damage site; `max_health` must be computed before health is restored.
- The category draw order is unchanged; the fraction is a new second draw.
- The flee threshold's `+50` per buff is separate and stays flat and
  count-based.

## Bacteria identity and behavior

**Decision.** Separate species identity from reusable gameplay behavior, and
compose behaviors from categories rather than one bespoke implementation per
species. Initial categories: **Movement** (straight, sine, zigzag, scatter,
sweep), **Attack** (basic, charge, ranged, spawn), **Defense** (normal, armored,
resistant), **Group** (none, swarm, protect), **Lifecycle** (normal, split,
spore, reposition). Refactor the existing four species onto the model before
adding species.

**Reason.** Species branching does not scale to 10–15 species. Separating
identity from behavior lets species share capabilities and lets generation
compose encounters without every combination having its own implementation.

**Consequences.**
- Species definitions stay the source of identity and base properties.
- Implement reusable categories and compose; avoid categories without a
  concrete gameplay use.
- Refactor Strep, Staph, E. coli, and Pseudomonas first to validate.
- Keep per-instance state separate from definitions.
- Deferred until the current slice is verified; do not interrupt it.
- New species compose existing behaviors where possible; new behavior needs a
  distinct role.
- Seeded determinism applies; no wall-clock choices.
- Adaptive composition stays separate; it needs kill counts.

## Determinism

**Decision.** Deterministic decisions with continuous motion. Two clocks: a
fixed-increment tick counter that every decision and branch reads, and real
elapsed time used only for how far things move. No decision may read wall-clock
time. A decision may depend on continuous motion only when that motion is
itself tick-driven. Recorded input replay is out of scope.

**Reason.** Of three readings (generated content identical; full run identical
including outcomes; deterministic decisions with continuous motion), the last
is the only one that both keeps the guarantee and stays achievable for an
interactive game. `PROJECT.md` asks for deterministic enemy waves, not runs.

**Consequences.**
- The clock split is landed. The main loop is the only wall-clock reader and
  emits a 60 Hz tick count (clamped to `MAX_TICKS_PER_FRAME = 5`, excess
  dropped). Spawn and dive timers, the level transition, `flee_start_tick`, and
  `formation_complete_tick` read it; `delta_time` feeds motion only.
- `formation_complete` was the one real threat: a decision derived from
  continuous motion. Entry motion now advances by
  `ticks_this_frame / TICK_RATE`, so `.Holding` is reached on a deterministic
  tick while staying coupled to visible motion.
- Decisions are evaluated once per frame, not once per tick, so a multi-tick
  frame can shift a decision by up to four ticks; the shift is bounded and
  accumulates across level boundaries.
- Rejected: a full fixed timestep (changes feel) and unconditioned seeded
  delays (decouple the fiction).
- Verification is "generate twice, compare" plus "same branch events", not
  identical runs.
- Seed sensitivity is a feel decision, separate from determinism.
- The always-true dive gate was deleted rather than converted, because
  `wave_dive_update` already gates on `!formation_complete`; the dead
  `state_start_time` writes were removed.

## Seeding

**Decision.** Derive by chaining: a level seed from the run seed and level
number, and each wave seed from its level seed and wave index. Add `.Level`
rather than reusing `.Wave`, and add `.Buff` and `.Handoff` for their rolls.

**Reason.** A global monotonic wave counter would require run history to name
level 9's waves, because wave counts are themselves seeded draws. Chaining
needs no accumulated state and keeps the invariant checkable locally.

**Consequences.**
- Uniqueness is per parent: no `(parent, category, number)` triple twice in a
  run; the same pair under a different parent is fine.
- `level_init` draws the wave count before initializing waves; the loop index
  is the wave index.
- `level_seed` carries per-level draws, `wave_seed` per-wave ones. The flee
  threshold is `derive_seed(wave_seed, .Level, 0)`, so no `.Level` number's
  meaning depends on the drawn wave count.
- A wave seed is a pure function of `(run seed, level, wave index)`. It is
  stored on `Wave` because the buff roll happens after `wave_init`.
- `.Level` below the root is reused for per-level draws with small numbers.
- `master_seed` lives on `World`, not `Game`; selection happens once in
  `game_init`, before `world_init`.
- The fourteen triples in a run:
  - `(master_seed, .Level, level_number)` → level seed
  - `(level_seed, .Level, 0)` → wave count
  - `(level_seed, .Level, 1)` → region layout
  - `(level_seed, .Wave, i)` → wave seed
  - `(wave_seed, .Entry, 0)` → entry points
  - `(wave_seed, .Level, 0)` → flee threshold
  - `(wave_seed, .Wave, 0)` → count jitter
  - `(wave_seed, .Species, 0)` → species composition and slot assignment (3A.4)
  - `(wave_seed, .Buff, slot_index)` → buff for a fleeing slot
  - `(wave_seed, .Handoff, 0)` → handoff mode
  - `(wave_seed, .Handoff, 1)` → seat fraction
  - `(wave_seed, .Handoff, 2)` → fake-out roll
  - `(wave_seed, .Formation, 0)` → formation kind and layout params, per region
  - `(wave_seed, .Formation, 1)` → formation fit probes, separate from the kind draw
- Species assignment happens once at activation and is stored on the wave;
  a failed spawn retry reuses the stored slot species and buffs.
- The buff triple is keyed by the fleeing slot; a wave flees once per slot.
- Level numbers are 1-based and wave indices 0-based. Mixing them silently
  wraps to the wrong block.

## Frame pacing

**Decision.** Vsync is on by default and is the normal pacer.
`--vsync <true|false>` controls it. With vsync off, a software limiter paces at
`--fps` (default 60; 0 disables). With vsync on, `--fps` has no effect. The
limiter is a deadline accumulator: absolute deadline
`base_ms + (frames * 1000) / fps`, sleeping only whole milliseconds remaining,
resetting the base to now on overrun. It runs after `RenderPresent`.
Multiplying before dividing keeps the long-run average exact; a per-frame
`1000 / fps` truncates 60 fps to 16 ms and runs about 4% fast.

**Reason.** `--no-vsync` was parsed but never read, because `PRESENTVSYNC` was
always set. With vsync genuinely off the loop is unbounded: CPU burns, and
millisecond-resolution `delta_time` produces zero-length frames that stall
motion. 60 fps matches the rate the game is tuned against. A deadline
accumulator avoids the drift of sleeping a fixed budget.

**Consequences.**
- `config.no_vsync` becomes `config.vsync` (default true); `--no-vsync` is
  gone.
- `--fps` is silently ignored with vsync on; it is not an error.
- `--fps 0` is a testing value, not a supported play mode.
- `FramePacer` lives beside the tick accumulator in `main` and is passed by
  pointer. It reseeds on fps change and re-entry, so Phase 5's runtime changes
  need no reset call.
- Below 12 fps the tick clamp drops ticks; the floor is still open.
- The limiter is pacing, not determinism.
- `delta_time` keeps its source and resolution; zero-length frames are not
  structurally impossible yet.
- "Vsync unavailable" is not detected; the limiter keys strictly off
  `config.vsync`.
- 60 is a default, not a design rule.
- The settings menu will expose this; the limiter must read `config.fps` live.

## Settings persistence and fallback

**Decision.** Precedence is defaults < saved < CLI, with the CLI override
session-only; a menu change writes the saved file immediately. A runtime
`SDL_RenderSetVSync` failure falls back to the software limiter at the current
FPS target, shows a notice, does not persist the failure, and does not recreate
the renderer. Settings are a page inside `.Menu`, not a new top-level state.

**Reason.** Standard precedence is least surprising. Recreating the renderer
would invalidate textures for a setting the limiter already covers, and a
separate state for one page adds dispatch without behavior.

**Consequences.**
- `--vsync` and `--fps` override saved values for that run only.
- The next launch retries vsync.
- The limiter reads the live FPS target.
- `.Menu` gains a page enum; the title page remains the entry page.

## Player survival and damage

**Decision.** The player has a health bar (bottom-left) with variable damage.
Contact is mutual: a bacterium damages the player and takes contact damage
itself, dying only if that brings its health to zero. After any hit the player
gets a short global invulnerability window with visible feedback. Hazard damage
uses the same path. At zero health, `.Game_Over` offers **Retry level** and
**Restart run**: retry re-initializes the current level from the run seed and
level number; restart re-initializes from level 1 with the run seed. Both reset
health, bullets, hazards, and the return roster deliberately.

**Reason.** Variable damage differentiates species and hazards without a second
health model. Mutual contact keeps collision meaningful without letting ramming
clear a wave. A global window is simpler than per-bacterium cooldowns. Retry and
restart cover practice versus a fresh run, and the run seed keeps a retry
identical.

**Consequences.**
- `.Game_Over` becomes reachable; the state machine and the `ARCHITECTURE.md`
  state table must reflect it.
- Player health survives transitions only until the restore policy runs.
- Retry and restart are separate reset paths; a partial reset is a bug.
- Debug restart reuses retry; debug advance reuses the normal transition.
- Damage values, invulnerability duration, and max health are tuning.
- Hazards are level-owned and do not enter the bacteria pool or wave
  accounting.

## Health restore policy

**Decision.** Health restores to 100% at each level start, at the level-start
seam: after the previous level's final damage, before the next level's first
frame, and before any shield conversion. Retry and restart use the same seam.
One constant, `HEALTH_RESTORE_PERMILLE = 1000`. Revisit trigger: if health
packs, lifesteal, or another in-level recovery appears, replace 100% with 50%.

**Reason.** With no recovery, cross-level attrition is a death spiral. A full
restore makes each level independently playable and damage tuning per-level.
Permille matches the damage and buff convention and makes the later change one
line.

**Consequences.**
- The transition shows the health the player finished with; the next level
  starts full.
- Max-health upgrades restore to the new maximum.
- Shield conversion runs after this restore; the order must not be swapped.
- 50% is not the current policy.
- Retry and advance cannot diverge in health behavior.

## Regenerative shield

**Decision.** A Phase 7 skill node converts health into a regenerating shield
while active. Every level start runs, in order: full health restore, current
health set to 1, shield filled. Baseline capacity is 60% of max health;
capacity nodes add to it. The shield starts full every level, including retry
and restart. It absorbs damage before health; the remainder hits health, so
overkill at 1 health is lethal. Regeneration waits 2 seconds after the most
recent shield damage, and any hit reaching the shield resets the timer. Then it
refills continuously to full at a flat points-per-second rate. Regeneration and
the delay advance only in `.Playing`. Delay nodes clamp at zero; at zero,
regeneration is effectively continuous as the fully invested end state. Healing
redirects entirely to the shield at a reduced multiplier while active; health
stays 1, and overheal is wasted. The HUD draws the shield as a PoE-style overlay
with a combined health + shield scale.

**Reason.** The node trades raw health for recovery: avoided damage is cheap,
sustained damage suppresses the shield, and burst damage is lethal. Starting
full matches the level-start restore and avoids a first-hit death. The delay
makes the node about breaking contact; flat regeneration keeps each node legible
and separates capacity from recovery speed. Zero delay is a capstone, not the
baseline. Redirecting healing preserves the 1-health drawback.

**Consequences.**
- Removing or respeccing the node must restore health under the normal policy
  at the next level start (Phase 7).
- Capacity, flat regen rate, delay reduction, and the healing multiplier are
  tuning. The rules above are architecture.
- Capacity does not improve regeneration; a bigger shield refills more slowly
  at a flat rate, which is the intended trade.
- The shield uses the same damage path, so every damage source gets the
  shield-first rule.
- Regeneration and the timer are state-gated: neither advances while paused or
  in `.Level_Transition`.
- Health packs and lifesteal are not committed; the redirect is the rule if
  they are added.
- The 50% restore revisit still applies to builds without the node.
- Balance risk at zero delay with heavy investment is the intended capstone;
  node cost and the flat values are the limiters.
- The debug overlay should show shield once it exists.

## State machine

**Decision.** `Level_Transition` is a real state that does real work, and it is
the mount point for the skill tree.

**Reason.** The skill tree is deferred until advancement, procgen, and formation
generation are solid. Building the transition now means the tree mounts into an
existing state rather than requiring a rewrite.

**Consequences.**
- The transition owns level progression: derive the next seed, draw its wave
  count, initialize waves, reset per-level state. It is the single place
  advancement happens.
- It must have observable behavior now: hold the frame, display the level
  number, advance. A no-output transition is dead code that reads like a
  feature.
- Tension: mounting the future tree here accepts some speculative structure in
  exchange for a clean integration point.

## Menu and debug entry

**Decision.** `.Menu` renders only the menu, not the world behind it.
`level_init` runs in `world_init`, so the menu phase does not generate a level
in response to input; Enter is a bare state flip. `--debug` starts directly in
`.Playing` with the overlay, skipping the menu.

**Reason.** A menu drawn over a generated world would make its contents depend
on whether a level exists and would show a level the player has not opted into.
Keeping the menu self-contained means `render_menu` owns its clear and output.
Having exactly one `level_init` call site is worth more than "nothing exists
before start"; a second call site already caused `--level` to be silently
dropped once.

**Consequences.**
- `render_state` handles `.Menu` separately; empty cases smear the previous
  frame rather than showing a blank screen.
- The level exists during `.Menu`, simply not drawn or updated.
- `--debug` is a development convenience; a real startup path wins on conflict.
- `Level_Transition` owns later generation; the one-call-site rule applies per
  path, not per program.

## Sequencing

**Decision.** Level advancement, procgen, and formation generation are nailed
down before the skill tree is added.

**Reason.** The skill tree is large and independent. Building it against
unstable systems risks rework.

**Consequences.**
- The skill tree is committed intent, not next.
- Phase 3A (wave cadence and formations) is scheduled after Phase 3 and before
  Phases 6 and 7, so tuning happens against tick-driven decisions and the
  handoff seam exists before the flee phase gains animation.
- Boss meter and boss fights are deferred. Their interaction with
  fleeing-driven difficulty must be decided before tuning: two multiplicative
  escalations can quietly break difficulty.

## Vet review cadence

**Decision.** A vet review runs at the end of each top-level phase, not after
each numbered step. Each phase carries the gate: run `odin check src -vet` and
resolve every finding before the phase is verified.

**Reason.** `-vet` catches dead declarations left by refactors and stubs, not
logic bugs. Per-step review turns normal in-progress leftovers into blockers;
never running it lets scaffolding accumulate. The phase boundary is already the
verification boundary.

**Consequences.**
- Phase 1's gate is step 1.8, after the unit tests.
- A phase is not verified while vet is dirty. The gate is a cleanup
  obligation, not a claim about gameplay correctness.
- Mid-phase vet findings defer to the phase's gate.
- The gate names `odin check src -vet` (or `make vet` if that target exists).

## Formation position and species

**Decision.** "Front" means closer to the player, not earlier spawn order.
Depth is continuous, 0 at the back edge to 1 at the front. Depth mixes
per-region position with whole-band position (50/50 by
`DEPTH_REGION_WEIGHT_PERMILLE`; single-region levels coincide), so each
region keeps a local front/back while lower regions bias front species.

**3A.4 owns depth bias.** Each species has a preferred depth, and placement
scores an empty slot by
`depth_score = 1000 * (1 - abs(slot.depth - species.preferred_depth))`,
used as a seeded weight. Assignment is species-instance-first: returner
instances first (FIFO order), then fresh composition instances, each
weighted-picking a remaining slot. There are no discrete classes. Starting depths:
E. coli 0.8, Staph 0.7, Strep 0.5, Pseudomonas 0.2 (tuning values).

**Phase 6 owns relationships**, using one vocabulary added to the same score:
near (+ per pair in the neighborhood), avoid (− per pair), pair (+ when
adjacent), protect (+ when the protector is near the protected), leader/follow
(+ when the follower is near the leader and farther from the player). A
returner keeps its species and is placed by the same score.

**Reason.** Continuous depth preserves front/back intent without arbitrary
class boundaries; a V or semicircle already spans depths. Keeping relations in
Phase 6 keeps each phase honest: 3A.4 gets positional variety, Phase 6 gets
connections that function.

**Consequences.**
- Species choice moved from the spawn-index draw to position-aware
  assignment at activation in 3A.4; `(wave_seed, .Species, 0)` replaces the
  retired spawn triple.
- Returners use the same score.
- Depth and relations are preferences, not constraints; every slot fills, and
  an unsatisfiable relation degrades to depth.
- Phase 6 adds a sparse relation table; `leader/follow` is directional.
- Generation only; motion stays Phase 6.

## Background composition

**Decision.** Two vertically scrolling layers of 32×32 panels, both seeded from
the level seed. The back layer scrolls slowly, the front quickly. Sixteen panels
are authored, eight per layer; each level draws a cohesive subset (four and
four as a start). Panel choice and one of eight orientations are seeded per
tile. The front layer is sparse (30–40%) so the back reads through it, and the
tile pattern is periodic in Y so scrolling wraps without a special seam (128-row
period as a start). Scroll and animation advance in `.Menu` and `.Playing` and
freeze in `.Paused` and `.Level_Transition`. Speeds and sizes are in
`TUNING.md`.

**Reason.** Differential vertical scrolling creates depth and supports the
fiction of moving forward through the arena. A periodic pattern wraps without a
seam or a second generation mechanism, and a sparse front layer preserves the
back layer.

**Consequences.**
- Presentation only; no decision reads it.
- Appending `.Background` to `SeedCategory` keeps existing ordinals.
- Same seed, same background.
- A longer period delays recognition at a memory cost; 128 rows is the start.
- The menu uses the same background; pause and transition hold the offset.
- A later parallax offset should not change selection or wrapping.
- 3B uses a temporary palette; Phase 12 finalizes it and recolors the atlas
  without changing selection, scroll, or wrap.
