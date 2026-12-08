# Decisions history

Pre-compaction snapshot of `docs/DECISIONS.md`, kept verbatim (2026-12-08).
It contains every decision, including superseded entries the working file
no longer carries. It is history, not current guidance: the working file
is `../DECISIONS.md`.

# Decisions

## Documentation conventions

### Decision

`ARCHITECTURE.md` describes *intent* — the game as designed, not as currently
implemented. `PROJECT.md` describes *current state*.

### Reason

The project has a design ahead of its implementation. The architecture document
was written as a statement of the intended game, and reading it as a description
of shipped behavior makes it look wrong when it is not.

### Consequences

- Do not treat a gap between `ARCHITECTURE.md` and the code as a contradiction.
  Such gaps are the unfinished state of a design the docs already describe
  accurately.
- `PROJECT.md`'s "Current State" is the only document claiming systems exist, so
  it is the one that most needs an explicit label. It now carries one.
- Every `ARCHITECTURE.md` mechanism is intent until code exists for it.

## Game structure

### Decision

A level is a sequence of waves. Some levels contain a single wave; others
contain more.

### Reason

Needed to give meaning to the existing `[MAX_WAVES]Wave` array and to distinguish
`wave_index` (position within the current level) from `wave_count` (global
running total).

### Consequences

- Two distinct counters are required. Conflating them is easy and hard to notice.
- `Level.wave_count` is the current level's own wave total, drawn from the level
  seed. A separate `wave_index` tracks position within the current level. An
  earlier reading of `wave_count` as a run-wide total is superseded: nothing
  accumulates across levels.
- `ARCHITECTURE.md` describes a wave's contents in detail but says almost nothing
  about what a *level* is. That gap is now closed here.

## Level composition

### Decision

The number of waves in a level is determined by a seeded random draw, with the
range growing as the level increases.

### Reason

Fits the project's stated goal of procedurally generated seeded levels, and makes
level structure itself part of what the seed determines.

### Consequences

- The RNG is consulted for level *structure*, not only wave contents. This is a
  deliberate widening of where randomness enters the system.
- The draw must be clamped to `MAX_WAVES`.
- The level-end condition is that all of a level's waves are resolved.

## Enemy counts

### Decision

`3 + level * 2` is a **level-wide enemy budget**, not a per-wave count. `level_init`
splits it across the level's drawn waves:

- `base = budget / wave_count`; the remainder `budget % wave_count` goes one each
  to the earliest waves, so the shares sum exactly to the budget.
- Every share has a floor of `WAVE_ENEMY_FLOOR` (currently **5**), and **the
  floor wins**: if `wave_count * WAVE_ENEMY_FLOOR > budget`, the level exceeds
  its budget. The floor is a tuning constant, not a fixed value — it is adjusted
  by feel (see "Wave pressure" and 3A.1's tuning notes). At 5 it keeps no wave
  from dropping below the level-1 peak of five and prevents a ±1 jitter from
  producing a sub-five cluster.
- Each share then takes a seeded jitter (band defined under "Early-level
  determinism"), clamped to `[WAVE_ENEMY_FLOOR, MAX_ENEMIES]`.

Naming follows the split: `WaveParams.total_enemies` becomes `enemy_budget`,
`Wave.total_enemies` becomes `enemy_count`, and `wave_init` takes `enemy_count` as
an explicit argument instead of reading it from the params struct.

### Reason

The original intent was a level budget split over waves, but `wave_init` never
sees `wave_count`, so the value had quietly become per-wave. The two readings are
not close: under the per-wave reading a level-10 level fields 69–138 bacteria
(23 per wave times 3–6 waves), against a budget of 23. The shared name made the
drift invisible, and the roadmap's threshold table was written against the drifted
meaning.

Passing the count explicitly follows the `level_number` precedent: a function's
inputs are visible at its call site, and `wave_init` cannot consume the budget by
accident once it never receives it.

Floor-wins was chosen over shrinking the drawn wave count because `wave_count` is a
seeded structural draw; quietly reducing it to fit the budget would make the level
disagree with its own seed. It was chosen over a soft floor because a one- or
two-enemy wave makes the flee threshold nearly meaningless.

`WAVE_ENEMY_FLOOR` is a provisional tuning constant: high enough that a wave is
more than a couple of kills and that no wave drops below the level-1 peak of
five, low enough that the budget stays roughly honest. It is adjusted by feel
alongside `ASSUMED_MIN_ENEMIES_PER_WAVE` (currently also 5, used to cap the
drawn wave count in 3A.1); the two may diverge if the wave-count cap and the
per-share floor ever need different values. The earlier value of 3 is superseded.

### Consequences

- Levels no longer exceed their budget under the 3A.1 cap. The drawn wave count
  is bounded by `enemy_budget / ASSUMED_MIN_ENEMIES_PER_WAVE`, so
  `wave_count * WAVE_ENEMY_FLOOR <= budget` whenever the two constants are equal
  (both 5 today). The `max(share, WAVE_ENEMY_FLOOR)` floor-wins path stays in
  code as a defensive guard and would only trigger if the floor and cap constants
  were tuned apart. The budget is a difficulty target, not an allocation
  invariant.
- Per-wave size stays at or above `WAVE_ENEMY_FLOOR` (currently 5); level length
  carries most of the growth. This is the count analogue of the wave-count curve,
  and it changes what the threshold table describes. The older 3–6 range applied
  when the floor was 3 and no 3A.1 cap existed.
- The `MAX_ENEMIES` clamp becomes defensive. `3 + level*2` exceeds 50 from level
  24, but the budget is never indexed directly — only the split share is — so the
  overflow is removed structurally by the split. The clamp stays as the guard for
  the case where one wave carries the whole budget, and as the final bound on a
  share.
- At 3–6 enemies one kill is 167–333 permille, so threshold crossings are
  coarse. The threshold remains scale-free (a per-mille fraction destroyed).
- The count jitter band is ±1. It was ±3 while per-wave counts were assumed to
  be 5–43; the budget split made shares 3–6, so a wider band would swamp the
  share itself.
- Fill handoff can move a remainder from a shrunk fill wave into the nearest
  unspawned wave, so a later wave's final count can exceed its initial split
  share. The sum still tracks the level budget. Seeding is unchanged; only the
  final size depends on player kills. See "Wave handoff".

## Early-level determinism

### Decision

Generation variance ramps with level. Early levels are close to authored; later
levels are heavily seed-sensitive.

- **Wave count**: a seeded per-level weighted draw over `1..cap`, where
  `cap = clamp(budget/5, 1, MAX_WAVES)`. Weight on one wave comes from
  `ONE_WAVE_PERMILLE`: 70% at level 4, falling to a 5% floor at level 24+. The
  remainder is uniform over `2..cap`. Levels 1–3 are forced to one wave by the
  cap. The table is first-pass tuning and is recorded below.
- **Per-wave count jitter**: band 0 in block 0, ±1 from block 1 onward.
- **Entry point**: levels 1–2 pin entry to top-center (`ENTRY_POINTS[2]`); levels
  3+ draw from the full set.

Jitter and threshold ranges are drawn inclusively; see "Range semantics". The
earlier exclusive behaviour is superseded.

### Reason

The determinism contract says the same seed reproduces the same run. It says
nothing about how much a level changes when the seed changes. The intended feel is
an authored, predictable opening that becomes procedurally varied as the run
progresses, matching how wave counts and thresholds already scale.

Without the ramp the opening was the most seed-sensitive part of the run: block 0's
`1–4` is the widest relative range in the game (4x), while block 4's `9–10` is the
narrowest. A level 1 could be a single five-enemy wave or four waves of three,
entering from any of fifteen points.

Pinning entry through a one-element `available_points` slice reuses
`generate_entry_points` unchanged. A deterministic flag or an early branch inside
the generator would add a second code path for the same outcome.

### Consequences

- Level 1 is structurally identical across seeds: one wave, five enemies, same
  formation, same top-center entry. Its `threshold_permille` still varies over
  900–999, but that is unobservable: a five-enemy wave crosses every threshold in
  that band only at full destruction.
- Degenerate ranges no longer arise from the count draws: under inclusive
  semantics the upper bound is always above the lower. Guards that existed only
  to avoid a panic are therefore redundant. The band-0 jitter still skips its
  draw because zero jitter is the rule, not because the range is empty;
  skipping remains harmless because every draw site owns a throwaway RNG.
- With the count capped at `budget/5`, the split's base share is at least five,
  so the per-share floor no longer raises a level's total. The ±1 per-wave jitter
  can still push it above budget by up to the wave count.
- The weighted draw removes the block-start discontinuity that the old minima
  created: a later level can still draw one wave, so a large cluster never
  becomes impossible. It does not promise that later levels draw large clusters
  more often.
- If formation regions ever multiply, the pinned entry slice must hold at least
  `region_count` points, or `generate_entry_points` returns `ok = false`.
- Later variance sources (formation variety, species choice) should be gated by
  level the same way, so the opening does not drift back toward generated.

`ONE_WAVE_PERMILLE` is the per-mille chance of drawing exactly one wave; the
remainder is uniform over `2..cap`.

| levels | P(1) per level |
|--------|----------------|
| 1–3    | not read (the cap forces one wave) |
| 4–8    | 700, 650, 550, 500, 450 |
| 9–13   | 400, 350, 300, 270, 240 |
| 14–18  | 210, 180, 150, 130, 110 |
| 19–23  | 95, 80, 70, 62, 55 |
| 24–25  | 50, 50 |
| 26+    | 50 (clamped) |

The pre-3A.1 block ranges are gone; the weighted draw replaced them.
`MAX_WAVES` is 10.

## Range semantics

### Decision

Ranges are inclusive, and the documented ranges are the source of truth.
Odin's `rand.int_range` is exclusive at the upper bound, so every draw site
passes `hi + 1` rather than rewriting the range to match the API. This covers
the per-wave count jitter and the flee-threshold spread.

### Reason

The wave-count table, the count jitter, and the threshold spread were all
written as if the range were inclusive. Treating the table as the specification
keeps one description of intended behaviour instead of two. The wave count has
since moved to a weighted draw; the inclusive rule now covers the count jitter
and the flee threshold.

The jitter made the cost visible: `int_range(-band, band)` with `band = 1`
produced only `-1` and `0`, so block 1+ waves were systematically smaller than
designed rather than merely short at the upper edge.

### Consequences

- Every draw of this kind adds one to its upper bound. A draw that keeps the
  API's native exclusive bound is now a bug, not a style choice.
- The `MAX_WAVES` clamp for the wave count now lives in `level_init` as part of
  `cap`; the old range `+1` interaction it described no longer exists.
- Guards that existed only to avoid an `int_range` panic on a collapsed range
  are no longer required, because the upper bound is always above the lower.
  The `cap <= 1` early return in `wave_count_picker` is retained anyway; it is
  redundant for correctness but skips the draw for levels 1–3. The band-0 jitter
  still skips its draw, because zero jitter is the rule.
- The flee-threshold spread is symmetric ±50 again, superseding the `[-50, 49]`
  note under "Flee threshold".
- Regenerating an existing seed produces different wave counts and jitters than
  before. The budget-sum invariants are unaffected; empirical distributions
  must be re-derived rather than assumed.

## Wave resolution and membership

### Decision

Wave membership is carried by the bacterium, not by the wave. The `Bacteria`
pool lives inside `Level`, so a level is the scope in which membership is
meaningful. Each wave stores its own index, set at `wave_init`; each spawned
bacterium stores that index and clears it when it leaves play. A wave's
level-qualified identity is `(level_number, wave_index)`, derived where needed
rather than stored on the bacterium. `Wave.enemy_indices` is removed once the
formation check and diver selection stop reading it.

Ownership is its own invariant, not a cached view of `hot.active`. The sentinel
is `-1`, because wave index 0 is a valid owner. `level_init` resets the pool by
zeroing it and then writing the sentinel into every ownership slot, so a
recycled slot cannot inherit the previous occupant's owner. Death and fleeing
both clear ownership as part of leaving play.

Each wave tracks two counters: `destroyed_count` and `fled_count`. The resolved
count is their sum; there is no third field. Death increments destroyed.
Fleeing increments fled. Either one clears ownership. A bacterium marked
`.Fleeing` that is subsequently killed counts as destroyed, not fled: the fled
increment is taken at phase finish, so the two counters cannot both count the
same bacterium.

Wave resolution has three explicit cases: dead (resolved), fled (resolved and
scheduled to return), and still alive (unresolved).

The threshold test runs only after spawning has finished and the wave has at
least one member:

```
spawn_finished && spawn_count > 0 &&
destroyed_count * 1000 >= spawn_count * threshold_permille
```

It sets `threshold_crossed` once. A wave completes when spawning has finished,
`spawn_count > 0`, and `resolved == spawn_count`.

The resolution pass runs after spawning and dive updates in the frame. It
advances `wave_index` exactly once per completed wave. When `wave_index` reaches
`wave_count`, it sets `Level.level_end`; `.Level_Transition` remains the owner of
the actual transition.

Deaths are attributed at the moment health reaches zero, not by a later scan of
a slot array. The collision path receives the level, so the kill increments the
owning wave directly.

Wave resolution is split into two steps. This step lands ownership, counters,
the crossing test, completion, and advancement. Crossing the threshold sets and
logs `threshold_crossed` but removes nothing; `fled_count` remains zero.
Completion therefore still means all spawned bacteria destroyed. The flee
response is Phase 1.3.

### Reason

`enemy_indices` describes slots at spawn time. `find_free_bacteria_slot` recycles
a slot as soon as its occupant dies, so one index can describe two different
bacteria within the same wave, and dead indices remain in the array. A count
derived from it is unsound even before returning bacteria exist. Ownership is the
smallest identity that survives recycling.

The pool belongs to the level because the level is its lifetime: bacteria do not
survive a transition, while what does — the master seed, the game state and the
pending roster — already lives on `World`. That makes `level_init` the single
reset authority, which matters because a forgotten reset is silent: a stale
owner makes the formation check and diver count see a bacterium that is not in
the wave.

Ownership is stated separately from `active` so that "this bacterium belongs to
this wave" has exactly one authority. If ownership were derived from `active`,
every scan would need both flags, and any code that wrote one without the other
would become a latent correctness bug instead of a visible inconsistency.

The stored index is the wave's position in the level, not a composite
`(level, wave)` value, because the pool is level-scoped: only one level's
bacteria exist at a time. A composite would duplicate the level number on every
bacterium and create a second source of truth for which level the pool belongs
to.

Two counters keep the threshold meaningful. Fleeing must resolve a wave without
counting as destruction; one combined counter would make the fraction destroyed
rise when bacteria escape, which is the opposite of what the threshold measures.
Deriving resolved avoids a third value that can disagree with its inputs.

The spawning gate protects the denominator. `spawn_count` is the denominator, and
it grows while spawning. Without the gate, one kill early in a wave can cross
almost any threshold, and the rest of the wave's budget would be resolved away
before it ever spawned.

The gate is `spawn_finished`, not `spawn_count == enemy_count`. The equality means
"the budget was filled", which is a different question and is unreachable when
the formation cannot place the whole budget. `spawn_finished` means "no more
bacteria will spawn", which is the property the denominator actually needs.

The `spawn_count > 0` term keeps a degenerate wave inert. Without it, a wave that
spawned nothing satisfies `0 >= 0` and completes on its first frame, hiding the
generation bug that produced it.

Attribution at the moment of death avoids an ordering dependency. A later scan
would have to run before the next spawn recycles the slot; making that safe is
more fragile than incrementing the owning wave at the kill site.

Splitting the response out keeps the roster questions — next-wave accounting,
roster capacity, level transitions — out of the mechanics that must exist anyway.
The crossing branch is the only part that changes in 1.3.

### Consequences

- Ownership lives on `BacteriaCold` beside `bacteria_state`; it is identity, not
  per-frame transform data.
- Wave identity is the level number plus the wave's stored index rather than a
  run-wide counter, so no extra state is threaded through transitions. The
  bacterium stores only the index; the level is implicit in the `Level` that
  owns the pool.
- `Bacteria` moves from `World` to `Level`. Update, collision, rendering and the
  overlay read it through the level, and `Level_Transition` resets per-level
  runtime by re-running `level_init` rather than reaching into `World`.
- The wave index is stored on the wave so scans and logs do not need it passed
  alongside the wave pointer. Array position remains the lookup for advancement;
  the stored index is identity. Both are assigned together in `wave_init`.
- `enemy_indices` is deleted. The formation check, diver count, and diver
  selection scan the pool for bacteria owned by the wave; ownership alone
  answers membership, and `active` remains the render/update gate.
- Because `-1` is the sentinel and `0` is a valid owner, a zeroed
  `BacteriaCold` is not a valid "not in play" state. The sentinel pass is part
  of the reset, not an optimisation after it.
- `fled_count` stays zero until 1.3, so threshold crossing is observable only in
  logs during 1.2.
- `wave_init` must assign the wave's stored index and reset `spawn_count`,
  `spawn_index`, timers, `formation_complete`, `formation_complete_time`,
  `threshold_crossed`, and both counters. `level_init` must reset `level_end`,
  `wave_index`, and the bacteria pool (zero, then the sentinel pass).
- A failed `bacteria_spawn` must not increment `spawn_count`; otherwise the wave
  carries a phantom member that can never resolve.
- A formation that places fewer bacteria than `enemy_count` no longer stalls.
  `spawn_finished` is set when the region walk runs out, so a shortfall wave
  still forms up, crosses, and completes against `spawn_count` — the count that
  actually spawned, not the budget. `enemy_count` remains the intended budget and
  is read only by the spawn check and the shortfall log.
- `Level.level_end` is consumed by `.Level_Transition` to start the next level.
  The `wave_index < wave_count` guard stops wave updates while the level is
  ending.
- Temporary `fmt` logging is the verification channel until the Clay overlay
  lands. Remove it when the overlay carries wave state.
- This supersedes the "assign-and-display only" scope note under "Flee
  threshold": the crossing test now lands in 1.2 and the response in 1.3.

## Fleeing and returning

### Decision

Only the last wave of a level can flee (see "Flee scope"). When it does, the
fraction of the wave **destroyed** reaches a per-wave threshold, expressed in
per-mille. That threshold is a seeded random draw, rolled **once per wave** at
spawn time and compared deterministically on every subsequent frame; non-last
waves draw it but do not use it.

Fled bacteria are not removed. They withdraw and return in a later wave,
strengthened by **resistance buffs**. On return they are restored to spawn max
health, which may itself be buff-boosted.

Strengthening is by resistance only. **Bacteria never change species.**

### Reason

Three separate reasons.

First, a single roll preserves determinism. A per-frame probabilistic roll would
make runs irreproducible, contradicting the determinism principle in
`PROJECT.md`. Rolling once at spawn and comparing thereafter keeps replay intact.

Second, fleeing-and-returning is the difficulty-escalation mechanism that
`ARCHITECTURE.md` describes as *"the next wave bacteria is determined by what the
player is not killing."* Bacteria that fled are by definition bacteria the player
did not kill. The document describes the effect; this specifies the cause.

Third, bacteria develop resistance rather than transforming. Modelling real
biology keeps `BACTERIA_DEFS` a clean const table, introduces no species mutation
anywhere, and makes the return path simple — nothing about species needs tracking
on a returning bacterium. An earlier draft of this decision specified tier
promotion on return; that was rejected because it contradicts how bacteria
actually behave.

### Consequences

- Fleeing is not a fail-state escape valve. It is the primary difficulty
  escalation engine.
- Wave resolution has **three** cases, not two: dead (resolved), fled (resolved
  *and* scheduled to return), still alive (unresolved).
- Fleeing is evaluated on the last wave only; earlier waves cannot flee.
- A fled bacterium requires a pending roster that outlives the wave, so that
  roster lives on `World`, not on `Wave`. See "Return scope".
- Return scheduling must use seeded RNG, or determinism breaks.
- **Pending bacteria carry across level boundaries.** They do not die at the
  end of a level. See "Return scope" below.
- This is a *partial* realization of the architecture doc's adaptive bias. True
  wave-composition bias — skewing spawns toward species the player is not killing
  — remains separate, deferred work that depends on a kill-count system that does
  not exist.
- Wall-clock time (`sdl.GetTicks()`) must not appear in any generation or
  threshold decision.
- **No species promotion, ever.** An earlier decision to promote fleeing
  bacteria only to already-unlocked species is superseded and no longer applies.
  There is no promotion to gate.
- `species_unlocked` is wired into spawn variety (1.4 substep C), not promotion.
  Fresh spawns draw a species from `derive_seed(wave.seed, .Wave, 1 +
  wave.spawn_index)` against `min(species_unlocked, len(BACTERIA_DEFS))`;
  returners keep their stored species. Level 1 therefore draws Strep only.

## Flee scope

### Decision

Only the **last wave of a level** can flee. Every earlier wave must be fully
destroyed to resolve; crossing its threshold does nothing. The last wave draws
and uses its flee threshold as before, and its survivors enter the return roster.
A fleeing-prohibited level (boss) still uses `1000` on the last wave, so nothing
flees there either.

This supersedes the per-wave flee rule in "Fleeing and returning": the
threshold comparison still exists for every wave, but it is gated on the wave
being the last one.

### Reason

Fleeing on every wave let the roster grow throughout a level and let a wave end
without being cleared. Concentrating the escape on the last wave makes every
earlier wave a real gauntlet and turns the flee into a level-closing event,
which is also the moment that shapes the next level's opening wave.

### Consequences

- Mid-level waves resolve only by destruction. A level has at most one flee
  event, on its last wave.
- Buff rolls, `fled_count`, and roster pushes happen only on the last wave.
- The last wave can be `.Fill` or `.Replace`; its flee phase still completes
  before wave resolution and the level transition.
- The effective threshold scaling (`+50 * max_buff_count`) still applies on the
  last wave.
- `flee_prohibited` (boss) keeps its meaning: the last wave uses `1000` and must
  be fully destroyed.
- The threshold is still drawn per wave (unused on non-last waves) so the
  seeding graph is unchanged; only the gate is new.
- `Wave` needs to know whether it is the last wave, either as a stored flag set
  in `level_init` or as a `wave_count` argument to `wave_update`. Do not infer
  it from `wave_index`, which advances.
- Verification: a non-last wave left below its threshold must not flee or push
  roster entries; the last wave must flee normally; a boss last wave must not.

## Return scope

### Decision

The pending roster lives on `World` and **survives level transitions**.

A bacterium that flees enters the queue and is scheduled for the **next wave** —
one queue step, not a per-level dump. Because only a level's last wave can flee
(see "Flee scope"), that means the next level's opening wave. If it flees again,
it is scheduled one wave later again. The queue is FIFO. A level therefore never
opens with a flood; the backlog arrives one wave at a time.

Carried bacteria **may flee again**, rolling a fresh buff and receiving a fresh
health restore each time. There is no escape counter.

At a **boss level, all bacteria must be destroyed** before the player can advance.
Bosses are the pressure valve for the roster: fleeing is not permitted there, so a
fully-stacked bacterium must finally be killed. Boss levels are what eventually
force a hard clear. Before bosses exist, the per-bacterium stack is still bounded
at five slots; a sixth escape replaces the oldest buff.

Boss specifics — whether a boss is a separate level or a special wave, whether
fleeing is disabled outright or permitted but buff-free, whether a threshold is
rolled at all, and whether the roster enters or is spent before the boss — are
**deferred**. Only the flush behaviour is decided.

### Reason

Carrying was chosen over dropping the roster at level end, and over special-casing
the final wave.

Dropping creates an exploit: fleeing on the **last wave** of a level would be free,
because the level still counts as complete and the bacteria are gone forever. That
is not an edge case — the final wave is precisely where the flee threshold is most
likely to be crossed, so "let them all run on the last wave" becomes the optimal
strategy and defeats the escalation engine entirely.

Special-casing the final wave was rejected because it makes the level's climax
play by different rules than every other wave, and in the wrong direction: the last
wave would become *less* dangerous, which is backwards.

Carrying has no such problem, and its accumulation cost is already bounded by the
existing requirement to cap the roster against `MAX_ENEMIES`.

Bosses as the flush point are what make indefinite re-fleeing acceptable. Without a
periodic hard-clear, a bacterium could be escaped on indefinitely and the 5-slot cap
becomes the only thing holding the whole system together. With it, escapes are
bounded across a run and the roster develops a rhythm — build up, flush, rebuild —
rather than a monotonic ramp.

Disabling fleeing at boss levels gives the system a periodic hard clear. Before
boss levels exist, a bacterium with five buffs can escape again, so the fixed-size
array needs a rule: the new buff replaces the oldest.

### Consequences

- The roster lives on `World`, not `Level`. `Level_Transition` must **not** clear
  it — a change to what that state does when resetting per-level state.
- **No escape counter** exists on a bacterium. The 5-slot cap is load-bearing, not
  merely a safety bound. A sixth escape replaces the oldest buff; the slot count
  never grows.
- Because a carried bacterium can be escaped on repeatedly, the roster can grow
  faster than fresh spawns. Late levels risk becoming a wall of returning bacteria
  rather than a mix. A tuning concern, not a structural one.
- The boss system stops being purely cosmetic. The roadmap lists boss fights as
  deferred, but the flush behaviour is now part of the difficulty architecture and
  cannot be designed entirely later.
- At minimum, the current slice needs a way to mark a level as **fleeing
  prohibited**, even with no boss content. That is a small addition, but it means
  this slice is not fully independent of the deferred boss system.
- It is expected that bosses are infrequent — the meter in `ARCHITECTURE.md` is
  hidden and fills across levels — so escapes remain freely stackable *between*
  bosses. That appears intended rather than a gap.

### Open questions (not yet decided)

- **At boss levels, is fleeing disabled outright, or permitted but buff-free?**
  Only "disabled" makes "clear all bacteria" mean what it says.
- **Does the roster enter the boss level, or is it spent first?** Letting it arrive
  means the boss level is the hardest thing in the game by design — the player
  brings their worst case and must finally kill it. This appears dramatically
  stronger than flushing beforehand, but it is unconfirmed.
- **Boss shape.** Separate level, or special wave within a level? If a special
  wave, the other waves in that level follow normal flee rules.

## Return queue mechanics

### Decision

The roster is a FIFO on `World`, capped at `MAX_ENEMIES`. Each entry stores the
bacterium's species, its buffs, and `waves_until_return`. A bacterium that flees is
added with a delay of one wave. When a wave completes, every pending delay above
zero is decremented; entries at zero are due. Due entries are consumed at spawn
time, before fresh bacteria, and each consumes one of the wave's existing spawn
slots. Fresh bacteria fill the remaining slots. If more entries are due than the
wave can hold, the remainder stays due for the following wave.

When the roster is full, adding a fled bacterium drops the oldest entry.

### Reason

Reusing the next wave's spawn slots keeps `enemy_count`, the generated formation,
and the `MAX_ENEMIES` pool bound unchanged. Adding returners on top would require
extra formation positions and could exceed the pool. FIFO keeps the return order
deterministic and reads "positionally" as queue order.

### Consequences

- `spawn_count` includes returning bacteria, so they count toward the wave's
  threshold denominator and must be resolved before it completes.
- A returning bacterium can flee again; it re-enters the queue for the following
  wave and gains another buff.
- A large backlog may take several waves to clear. That is the intended "one wave
  at a time" behaviour, not a dropped return.
- The roster is initialized in `world_init` and must not be cleared by
  `level_init` or `Level_Transition`.
- The roster is a compact array with the oldest entry at index 0. Push and pop
  shift only the filled portion. At `MAX_ENEMIES` the copy cost is irrelevant,
  and chronological order stays readable in logs and a debugger.
- Returners spawn with their preserved species and restored health, using the next
  wave's entry path and formation position.
- The delay decrement runs at the completion of the wave the bacterium fled
  from, after the flee phase has pushed it. A delay of one therefore means "due
  for the next wave". This makes the update order load-bearing: flee finish must
  run before wave resolution, or the entry misses its tick and returns a wave
  late.

## Flee animation phase

### Decision

The flee response is a short wave phase. In 1.3 the phase has zero duration.
Crossing the threshold marks the remaining bacteria `.Fleeing` and sets the phase
active, but does not advance the wave yet. Advancement waits until every fleeing
bacterium finishes the phase. At finish, each survivor is pushed into the roster
and `fled_count` is incremented, then its ownership is cleared and its slot
deactivated.

Fleeing bacteria remain valid collision targets. A bacterium killed during the
phase increments `destroyed_count`, is not pushed into the roster, and does not
count as fled. Future animation work adds a duration and exit motion to the
phase; it does not change resolution or roster ownership.

### Reason

Waiting for the phase avoids two separate problems: the wave advancing while its
bacteria are still leaving, and fleeing bacteria needing a visual-only
representation outside the pool. Because only the last wave can flee, no later
wave is ever gated on the phase. The pool and ownership stay valid for the whole
phase. Keeping fleeing bacteria targetable makes the escape contestable: the
player can deny a return by finishing the job during the phase.

### Consequences

- The wave is headed for resolution at crossing, but its counters are only
  complete at finish. `fled_count` counts escapes that actually happened.
- The `flee_phase_active` gate in `wave_resolution_update` is load-bearing: if
  the player kills every fleeing bacterium mid-phase, `destroyed_count` alone
  reaches `spawn_count` before finish has pushed the roster and cleared the
  phase.
- A killed fleeing bacterium does not return, so an escape is not guaranteed at
  crossing. The roster's build-up/flush rhythm depends on the player denying
  escapes.
- The zero-duration phase makes 1.3 behave as an immediate flee while leaving one
  insertion point for the eventual animation.
- The animation itself is presentation only and must not decide anything.

## Flee threshold

### Decision

Each wave draws its flee threshold once, at spawn, from
`derive_seed(wave_seed, .Level, 0)`. Only the last wave of a level uses it (see
"Flee scope"); earlier waves draw it but cannot flee. The threshold is a
per-mille integer fraction **destroyed**, not a fraction remaining. The crossing
test is `destroyed * 1000 >= spawn_count * threshold_permille`, all integer: no
division, no float compare, no boundary rounding. The rolled value is the **base**
threshold; "Flee threshold scaling" defines the effective value the crossing test
actually uses.

The curve is a half cycle of a raised cosine over 20 levels:

```
t = clamp((level - 1) / 20, 0, 1)
base = 500 + 225 * (1 + cos(pi * t))
```

A per-wave spread of ±50 is drawn around the base, then the result is clamped to
`[500, 1000]`.

The threshold was assign-and-display only before wave resolution. The crossing
test now lands in Phase 1.2 alongside wave-membership tracking; the flee response
lands in Phase 1.3.

### Reason

Direction was the whole problem. The old `WaveParams.threshold = 0.8` was
ambiguous between "flee at 80% destroyed" and "flee while 80% alive"; read as
fraction remaining, it inverts the difficulty. Naming the quantity *destroyed*
and storing per-mille makes the value unambiguous and diffable in logs, which is
how the seeding work is verified.

The curve is flat at both ends and steepest mid-curve, so early levels stay
predictable and the middle of the run moves fastest. Two separate bounds do
different jobs: 500 is the chosen floor, and 1000 is what keeps the value
crossable.

The spread is applied before the clamp. `base + spread` peaks at exactly 1000 at
level 1, so the upper bound is exactly sufficient and the spread stays symmetric
everywhere. A lower upper bound would truncate the positive half of the draw at
early levels and make the coin flip one-sided.

### Consequences

- Only the last wave uses its draw; earlier waves draw and ignore it, so waves
  still differ but only the finale's value matters.
- The 500 floor and the `/20` span were picked for shape, not balance, and are
  expected to be tuned in play.
- `WaveParams.threshold` has been removed; the seed is the only source.
- The spread is the inclusive range ±50, matching the decision text above. The
  earlier `[-50, 49]` behaviour is superseded by "Range semantics".
- Per-wave sizes are roughly 3–6 under the budget split, so one kill is
  167–333 permille and crossings are coarse. The old table written against
  `3 + level*2` per wave is superseded and removed; the curve's shape is
  unchanged.
- At level 15 the threshold is around 593 permille, so a five-bacterium wave
  flees with roughly two still standing.
- A level marked `flee_prohibited` skips the threshold draw entirely and uses
  `1000`. The flag has no CLI or menu surface in 1.3; it is verified by a
  temporary code edit and becomes a boss-level setting in Phase 8.

## Flee threshold scaling

### Decision

The effective threshold is the rolled base plus a per-buff increase, using the
highest buff count among the wave's active owners:

```
effective = clamp(base + 50 * max_buff_count, 500, 1000)
```

The increase is evaluated at the crossing test, not stored. With no buffed
bacteria it equals the base. If the highest-buffed bacterium dies, the effective
threshold drops on the next frame. The `50` is provisional.

### Reason

This keeps the threshold a wave-level decision while making a carried bacterium
fight harder before escaping. Using the highest count rather than the average
prevents one veteran from being diluted by fresh bacteria. Recomputing at the
crossing test means killing the resistance source makes the rest easier to rout.

### Consequences

- A single heavily buffed bacterium anchors the whole wave's flee point.
- The overlay's threshold value is the rolled base unless it is extended to show
  the effective value; logs should carry both.
- The `50` is a tuning constant, not a base-stat value, and can change without
  changing the roster or buff model.
- This resolves the open question: the flee threshold does scale with buff count.
- Only the last wave evaluates the crossing test, so scaling is felt once per
  level, at the finale.

## Resistance buffs

### Decision

Fleeing bacteria gain resistance buffs on return. Buffs are per-instance, held in
a fixed-size array of **5** slots on `BacteriaCold`. Each escape rolls a category
from the full set, so repeats are allowed by design. The roll happens at the flee
event and is stored in the roster entry; it is applied when the bacterium returns.
If all five slots are filled, the new buff replaces the oldest.

Categories for v1, one per axis: **Hardy** (+max health), **Resistant** (reduced
damage taken), **Biofilm** (absorbs the first N hits), **Frenzied** (+speed).

A returning bacterium keeps its identity and species. Health is restored to spawn
max, which may itself be buff-boosted.

### Reason

Resistance is the correct model for bacteria under pressure, and it keeps species
definitions immutable. Five slots is enough to feel consequential while remaining
a fixed compile-time constant, which suits the existing SoA layout — buff data
cannot live in `BACTERIA_DEFS`, since that is a `const` array indexed by species and
buffs vary per individual.

Rolling from the full set rather than excluding held categories was chosen for
simplicity and for greater variance in resulting stacks.

### Consequences

- **Buffs live on the bacteria instance**, not in `BACTERIA_DEFS`.
- **The roll is stored on the roster entry.** A pending bacterium is self-contained:
  species, buffs, and its return delay. Dropping an entry does not need a later
  roll to be undone.
- **Buff rolls are seeded.** The roll derives from a stored `Wave.seed` through a
  new `.Buff` seed category and the fleeing slot index. A wave flees once, so the
  slot index is unique within that roll.
- **The roll is taken at flee begin.** The escaping pool slot carries the new
  buff for the duration of the phase, and `wave_flee_finish` copies it into the
  roster entry. A bacterium killed during the phase discards that roll with its
  slot; nothing needs undoing.
- **Phase 1.3 owns the scaffolding.** It adds the category enum, the five-slot
  array, `BUFF_DEFS`, and the seeded roll because the flee response needs them.
  Phase 1.4 applies the four effects and wires `species_unlocked` into spawning
  (both landed).
- **Each escape is a compounding gain**: a buff plus a free full-health restore,
  while the rest of the wave stays at spawn baseline. Failure makes the game
  harder, which is thematically intended. The array never grows past five; a sixth
  escape replaces the oldest. Boss levels are the eventual hard clear, not the
  thing that enforces the slot count. Growth is additive within a category and
  bounded by that category's ceiling (see "Buff magnitude scaling").
- **The specific runaway risk is Frenzied stacking.** A 5-stack Frenzied
  Pseudomonas at base speed 400, multiplied by a wave `speed_scalar` that already
  scales with level block (`src/procedural.odin:132`), could produce an
  unplayable screen. The additive-with-cap rule bounds this; the ceiling is still
  a tuning value.
- **`Resistant` has no weapon-weakness interaction.** Weapon weakness was removed
  (see "Weapon weakness removed"); damage is one number per weapon. Resistant
  reduces that number with a floor that keeps the bacterium killable.
- **Magnitudes are percentages, not absolute values**, per "Buff magnitude
  scaling". The earlier rule — absolute values in `BUFF_DEFS`, deliberately not
  derived from `BACTERIA_DEFS` — is superseded. A percentage is an explicit
  design multiplier, not a silent rescaling driven by later base-stat changes.
- Buffs need a visual tell, or the player cannot learn to prioritize. Species color
  already carries identity (`r/g/b` per species, all four 16x16 with distinct
  colors), so the buff visual needs its own channel rather than competing for
  color.

### Open questions (not yet decided)

- **What visual channel do buffs use?** One outline per category is the current
  leaning, held loosely. Does not need resolving before the skill tree.

## Buff storage representation

### Decision

Buffs are stored per instance as `[MAX_BUFFS]BuffInstance` plus a `buff_count`.
Each `BuffInstance` holds a `BuffCategory` and the rolled magnitude, stored as a
permille fraction of that category's ceiling in `BUFF_DEFS`. Slots stay in
chronological order. When all five are filled, a new buff shifts slots 1–4 down
and is written at index 4, so index 0 is always the oldest.

`max_health` lives on `BacteriaHot`, beside `health`.

### Reason

The magnitude varies per escape — level scaling and the lucky/unlucky range make
it instance data, not a table lookup. Storing it with the category keeps the
append and shift atomic and makes a roster entry self-contained. `BUFF_DEFS`
retains the per-category ceiling and unit, so tuning still has one anchor.
Chronological order makes logs and any later display read naturally; with five
slots the shift cost is irrelevant. `max_health` is combat state, so it belongs
with `health` rather than with the buff list.

### Consequences

- `bacteria_buff_add` is the append path for a new escape. Restoring a roster
  entry must copy the whole array and count, not call the append helper once per
  buff, or the slots shift again.
- `bacteria_init` clears buffs before a spawn path can copy stored buffs onto a
  reused slot. Any future spawn-params buffs must be applied after that clear.
- `max_health` is base health in 1.3. The return path must compute the buffed
  value before restoring health, otherwise Hardy bacteria return at base health.
- `BuffInstance` carries both category and magnitude. Restoring a roster entry
  copies the whole array; `bacteria_buff_add` shifts whole instances, never
  categories alone.
- The total cap is applied at read time by `buff_total(cold, category)`, not at
  roll time. A sixth escape still replaces the oldest slot; the cap only decides
  how much of the new stack actually counts.
- The `BuffCategory` ordinal is part of a seeded roll once the flee path indexes
  the enum. The order is frozen as `Hardy, Resistant, Biofilm, Frenzied`.
- `Hardy` is ordinal zero, so unused slots past `buff_count` read as `Hardy`.
  Every consumer iterates to `buff_count` only; a full-array loop would silently
  apply Hardy buffs.

## Weapon weakness removed

### Decision

Weapon weakness matching is removed. `WeaponDefinition` carries one `damage`
value instead of effective / neutral / ineffective tiers, and
`BacteriaDefinition.weakness` is deleted. `WeaponType` remains as identity — it
indexes the weapon texture arrays, `Player.current_ammo`, `Bullets.weapon_type`,
and `WEAPON_DEFS`.

The player starts with Neutral. PCN and PMX are unlocked through the skill tree,
which also grants active abilities and passive stat nodes. Until that tree exists,
the player only ever fires Neutral; no switching control is added in Phase 1.

Weapons will be differentiated by a damage-versus-fire-rate tradeoff: some faster
and weaker, others slower and stronger. Current single damage values are
placeholders; tuning belongs to Phase 7.

### Reason

The weakness system could not be made to work in play. Keeping a mechanic that
does not function adds branching to the damage path without adding a decision the
player can meaningfully make. Moving unlocks to the skill tree gives weapons
progression without requiring every weapon to have a matching bacteria weakness.

### Consequences

- `calculate_bullet_damage` is deleted; the collision path applies a single
  weapon damage value, then resistance buffs.
- The `bacteria_def` local in `collision_update` becomes unused and must be
  removed with the damage call, or it becomes a new vet finding.
- PCN and PMX are stat-identical placeholders (different textures only) until
  Phase 7 tunes their speed and damage tradeoff.
- `PROJECT.md`'s claim that weapon selection was implemented was wrong: no key
  changes `current_ammo`. Corrected to match the code.
- Weapon progression is entirely owned by Phase 7. If that phase slips, there is
  no weapon variety in the meantime.
- Resistant no longer has a weakness interaction to resolve; that open question
  is closed.

## Buff magnitude scaling

### Decision

Every buff roll produces a **normalized fraction** in permille of a per-category
ceiling. `BUFF_DEFS` stores that ceiling (`max_magnitude`) in the category's own
unit: Hardy in percent of base health, Resistant in permille damage reduction,
Biofilm in hit count, Frenzied in percent of base speed.

The fraction's range depends on the 5-level block from "Early-level determinism":

| block | levels | fraction (permille of ceiling) | Hardy equivalent |
|-------+--------+-------------------------------+------------------|
|     0 |    1–5 |                         20–40 |         10–20%   |
|     1 |   6–10 |                       100–200 |        50–100%   |
|     2 |  11–15 |                       200–400 |       100–200%   |
|     3 |  16–20 |                       300–600 |       150–300%   |
|    4+ |   21+  |                      500–1000 |       250–500%   |

The table is a starting proposal, not balance. Tuning changes the numbers, not
the mechanism.

The total magnitude for a category across all of a bacterium's slots is clamped
to that category's ceiling. Stacking is additive-with-cap, never free
multiplication. Biofilm floors at one hit so an early roll is meaningful.

Both the category and the fraction are rolled at flee begin from the existing
per-slot RNG (`derive_seed(wave.seed, .Buff, slot_index)`), category first, then
fraction. The draw order is part of the seeded contract.

### Reason

The design goal is that early escapes are a small bonus and late escapes can be
enormous, with a seeded lucky/unlucky spread inside each band. A single normalized
curve gives every category the same shape while keeping its own unit, so tuning
lives in one table plus one band table.

Additive-with-cap answers the Frenzied stacking question and bounds the
`speed_scalar` compounding. A per-category cap is the only coherent reading:
health percent, damage permille, hit count, and speed percent cannot share one
number.

The earlier absolute-value rule is superseded. Its reason was to avoid silent
rescaling when base stats change; a percentage is a deliberate multiplier, and
level scaling requires a per-roll value that cannot be a static table entry.

### Consequences

- `BuffDefinition.magnitude` becomes `max_magnitude`; `BuffInstance` stores the
  rolled fraction, so the effective magnitude is computed at the application
  site.
- The cap is enforced at read time in one helper used by all four effect sites;
  a sixth escape still replaces the oldest slot, the cap only decides how much
  counts.
- Hardy and Frenzied apply in `bacteria_init`; Resistant and Biofilm apply at the
  damage site. `max_health` must be computed before health is restored.
- The category remains the first draw from the per-slot RNG, so existing category
  rolls are unchanged; the fraction is a new second draw.
- The flee threshold's `+50 * max_buff_count` is a separate mechanism and stays
  flat and count-based. Scaling both at once would make tuning uninterpretable.
- Level 1–5 buffs stay small by construction, matching early-level determinism.

## Bacteria identity and behavior

### Decision

Separate species identity from reusable gameplay behavior. A species defines
what a bacterium is; its behavior configuration defines what it does. Behaviors
should be composed from reusable categories rather than implemented as a separate
bespoke behavior for every species.

The initial categories are:

- Movement — e.g. straight, sine, zigzag, scatter, sweep
- Attack — e.g. basic, charge, ranged, spawn
- Defense — e.g. normal, armored, resistant
- Group — e.g. none, swarm, protect
- Lifecycle — e.g. normal, split, spore, reposition

These are design categories, not a commitment to implement every example. Start
by refactoring the existing four species to use the model before adding more
species or expanding the behavior set.

### Reason

Species-specific behavior branching does not scale well as the roster grows.
With 10–15 species, putting each species' unique rules into multiple switches
would spread species knowledge throughout the code and make combinations hard to
reason about.

Separating identity from behavior allows species to share capabilities and makes
encounter composition more expressive: procedural generation can eventually
choose species, formations, entry patterns, and compatible behavior combinations
without requiring every combination to have its own implementation.

This also preserves the decision that bacteria never change species. A returning
bacterium keeps its species identity and instance-specific resistance buffs;
those are separate from its reusable behavior configuration.

### Consequences

- Keep species definitions as the source of species identity and base properties.
  Do not make each species synonymous with one bespoke movement implementation.
- Implement behavior categories as reusable building blocks, and compose species
  from the behaviors they need. Avoid adding categories without a concrete
  gameplay use.
- Refactor the existing Strep, Staph, E. coli, and Pseudomonas behaviors first.
  Use those species to validate the architecture before adding more bacteria.
- Keep per-instance state (health, current behavior state, wave membership, and
  buffs) separate from species definitions and reusable behavior configuration.
- The behavior architecture is deferred until the current level/wave lifecycle
  slice is complete and verified. Do not interrupt the current slice to redesign
  the enemy system.
- Once the architecture is established, new species can be added by composing
  existing behaviors where possible; genuinely new behavior should be introduced
  only when it creates a distinct gameplay role.
- Behavior and procedural composition must preserve seeded determinism. Any
  random choices that affect generated behavior must use the project's seed
  derivation rules, not wall-clock time.
- Adaptive wave composition remains separate deferred work, as recorded in
  "Fleeing and returning". Choosing encounters based on what the player is not
  killing still requires a kill-count system.

## Determinism

### Decision

Determinism means **deterministic decisions with continuous motion** — reading C
from the three options considered.

Concretely, two separate clocks:

- A **tick counter** that increments by a fixed amount each update. Every decision
  and every branch point reads this.
- **Real elapsed time**, used only for how far things move. Never for decisions.

No decision may read wall-clock time. A decision may depend on continuous motion
only when that motion is itself tick-driven.

Recorded input replay is explicitly **not** in scope. If that need ever arises, it
is a tooling decision to make when the first such test is written, not an
architecture decision made now.

### Reason

Three readings of "same seed, same results" were considered:

- **A — generated content identical.** Nearly free; already true of the
  generation code, which derives everything from `derive_seed` at init before any
  player input exists. Does not make gameplay debuggable.
- **B — full run identical including outcomes.** Requires recorded input, a fixed
  timestep, and bit-exact float determinism maintained indefinitely. Delivers a
  regression-testing tool, not a player-facing feature.
- **C — deterministic decisions, continuous motion.** Keeps A's guarantee, and
  makes replay debuggable: a bug report about a level 7 wave 3 flee threshold can
  be reproduced exactly, because thresholds and waves are identical even though
  the player's kills may differ.

C was chosen as the only reading that both holds the determinism guarantee and
stays achievable for an interactive game. B was rejected because a human player
could never observe it without replaying a recorded input stream, and because it
demands float-exact discipline forever.

Note that `PROJECT.md` already scopes this correctly: it asks for *"fun,
deterministic enemy waves"* — waves, not runs.

### Consequences

- **Progress.** The clock split has landed and no decision path reads wall-clock
  time. The main loop is the only wall-clock reader; it emits a 60 Hz tick count
  (`TICK_RATE`, clamped to `MAX_TICKS_PER_FRAME = 5` with the excess dropped).
  Wave spawn and dive timers, the level transition, `flee_start_tick`, and
  `formation_complete_tick` all read that clock; `delta_time` feeds motion only.
  The always-true dive gate was deleted rather than converted, because
  `wave_dive_update`'s `!formation_complete` early return already gates diving.
  `formation_complete` became tick-driven by advancing entry motion with
  `ticks_this_frame / TICK_RATE`. The dead `state_start_time` field and its eight
  wall-clock writes were removed. See `docs/plans/archive/2-determinism.md`.
- **`formation_complete` was the one real threat to this rule.** It was a
  decision derived from continuous motion: whether every bacterium had finished
  its entry path depended on accumulated time, so it could land on different
  ticks across runs and diverge everything downstream. Entry motion now advances
  by the tick-derived step, so `.Holding` is reached on a deterministic tick
  while staying coupled to visible motion. The rule's third clause exists
  specifically to forbid the old coupling.
- **Decisions are evaluated once per frame, not once per tick.** A frame that
  carries several ticks can therefore shift a decision by up to
  `MAX_TICKS_PER_FRAME - 1` ticks, and the shift accumulates across level
  boundaries. This is a consequence of clamping and of keeping one spawn or one
  diver selection per frame; it is bounded and it does not make a decision
  wall-clock-dependent. Measured drift for a 20-tick stall: level transition
  start +2 and end +4 ticks. Motion still moves by real elapsed time in the same
  frames, which is why the two domains can drift apart by design.
- **Two alternatives were rejected.** Fixed timestep throughout the main loop is
  the textbook answer but changes game feel, which is not worth paying for yet.
  Making the decision unconditioned on motion (a seeded fixed delay) is cheapest
  but decouples the fiction — the formation could "complete" while bacteria are
  visibly still in flight.
- **Scope:** this decision is recorded now so later work does not violate it. The
  `delta_time` refactor itself is tracked separately from level advancement,
  because mixing a timing refactor into an advancement slice makes both harder to
  verify independently. The door is left open for fixed timestep later — it becomes
  a small change under this model, not a rewrite.
- **Verification means "generate twice, compare," plus "same branch events."** It
  does not mean identical runs. Identical *flee behavior* is untestable with a
  human at the controls and should not be asserted.
- **Seed sensitivity is separate from determinism.** "Same seed, same run" is the
  contract; how much the run changes when the *seed* changes is a feel decision.
  Early levels are deliberately near-insensitive to the seed and later levels are
  not (see "Early-level determinism"). This does not weaken the contract.

### Resolved

The flee threshold direction is settled: a per-mille fraction **destroyed**, drawn
once per wave from `derive_seed(wave_seed, .Level, 0)`. The old
`WaveParams.threshold = 0.8` was ambiguous between fraction killed and fraction
remaining and has been removed, so the seed is the only source of a threshold.
See "Flee threshold".

## Frame pacing

### Decision

Vsync is enabled by default and is the game's normal frame pacer. `--vsync
<true|false>` controls it explicitly; the old `--no-vsync` flag is replaced.

When vsync is off, a software limiter paces the loop at `--fps`, default **60**.
`--fps 0` disables the limiter, so a no-vsync run spins unbounded again. With
vsync on, `--fps` has no effect.

The limiter uses a deadline accumulator, not a fixed sleep: it holds an absolute
deadline of `base_ms + (frames * 1000) / fps`, sleeps only for the whole
milliseconds remaining, and resets the base to now when a frame overruns. It runs
after `RenderPresent`. Multiplying before dividing keeps the long-run average
exact; adding `1000 / fps` per frame truncates 60 fps to a 16 ms step and runs
about 4% fast.

### Reason

`--no-vsync` was parsed and advertised but never read: `RENDERER_FLAGS` always
included `PRESENTVSYNC` (`src/game.odin:17`), so the renderer was never actually
vsync-free and the flag did nothing. Replacing it with an explicit boolean makes
the setting honest and lets a test run turn vsync off without a source edit.

With vsync genuinely off, the loop has no upper bound. Some players turn vsync off
deliberately; without a replacement pacer they get an unbounded loop. Two things
follow. CPU use is unbounded for no visual benefit. And because `delta_time` comes
from `GetTicks()` at millisecond resolution (`src/game.odin:547-548`), many frames
compute `delta_time == 0`, so motion stalls on those frames instead of advancing.
A 60 fps default restores a sane cadence and matches the rate the game is tuned
against.

The cap applies only when vsync is off, so a vsync'd run on a 120/144 Hz display
keeps the monitor's rate. A deadline accumulator was chosen over sleeping the
remaining frame budget because truncation and late wakes accumulate as drift;
deadline accounting keeps the average rate correct without catch-up bursts.

### Consequences

- `config.no_vsync` becomes `config.vsync`, defaulting to `true`; the CLI shape
  is `--vsync <true|false>`, space-separated and parsed with
  `strconv.parse_bool`.
- `--fps` is silently ignored when vsync is on, and `--help` says so. It is not
  an error, so a saved command line still works if vsync is flipped.
- `--fps 0` restores the unbounded loop deliberately. It is a testing value, not
  a supported play mode.
- The pacer's state (`FramePacer`) is loop-local and passed by pointer to the
  helper. It reseeds when `config.fps` changes and whenever the limiter re-enters
  after vsync or `--fps 0`, so Phase 5's runtime changes need no reset call from
  the settings menu.
- Below 12 fps the Phase 2 clamp (`MAX_TICKS_PER_FRAME = 5`) drops ticks, so a
  slower `--fps` still paces the loop but decisions fall behind wall time. The CLI
  accepts those values; enforcing or documenting the floor is still open.
- The limiter is pacing, not determinism. It does not supply the fixed tick
  counter and does not make any decision reproducible. See "Determinism".
- `delta_time` keeps its source and resolution. Capping removes most zero-length
  frames but does not make them structurally impossible; that is the tick work.
- "Vsync unavailable" is not detected. The limiter keys strictly off
  `config.vsync`; if a driver ignores `PRESENTVSYNC`, the loop still relies on
  it.
- 60 is a default, not a hard design rule. Changing the target is a CLI concern,
  not a gameplay decision.
- The options are eventually exposed in a settings menu. Until that exists, the
  CLI flags are both the testing path and the only path. The limiter must read
  `config.fps` live rather than caching the target at startup, or a menu change
  will not take effect until restart.

### Resolved

Settings precedence, runtime vsync failure, and the menu structure are settled
in "Settings persistence and fallback".

## Settings persistence and fallback

### Decision

Settings precedence is defaults < saved < CLI. The CLI override applies to the
current session only; a change made in the settings menu writes to the saved
file.

If `SDL_RenderSetVSync` fails at runtime, the game falls back to the software
frame limiter at the current FPS target, shows a notice, and does not persist the
failure. The renderer is not recreated.

Settings live as a page inside `.Menu`. They do not get a new top-level
`GameState`; `.Level_Transition` remains the skill-tree mount point.

### Reason

The standard precedence is least surprising: a saved preference survives
restarts, while a one-off CLI flag is clearly a testing override. Recreating the
renderer to recover vsync would invalidate every loaded texture and force an
asset reload for a setting the limiter already covers. A separate state for a
single menu page adds dispatch and render branches without adding behavior.

### Consequences

- `--vsync` and `--fps` override the saved values for that run only.
- A menu change updates the saved file immediately; it does not wait for exit.
- A runtime vsync failure is a session state, not a saved setting. The next
  launch retries vsync.
- The limiter must read the live FPS target, as recorded in "Frame pacing".
- `.Menu` gains a page enum; the title page remains the entry page.

## Player survival and damage

### Decision

The player has a health bar with variable damage, drawn at the bottom-left.

Contact is mutual. A bacterium that touches the player deals its contact damage to
the player and takes contact damage itself. The contact does not destroy the
bacterium outright; it dies only if the contact damage brings its health to zero.
After any hit the player has a short global invulnerability window with visible
feedback, so one contact cannot drain several hits in consecutive frames.

Hazard damage uses the same player-damage path. Phase 6's Clostridium spore hazard
is the first hazard consumer; Phase 8 bosses use the same path.

At zero health the game enters `.Game_Over`, which offers **Retry level** and
**Restart run**:

- Retry re-initializes the current level from the run seed and level number.
- Restart re-initializes from level 1 with the run seed.

Both reset player health, bullets, hazards, and the return roster deliberately.

### Reason

Variable damage lets species and hazards differ in threat without a second health
model. Mutual contact keeps collision meaningful: touching a bacterium is costly
to both sides, but the player cannot clear a wave by ramming. A global
invulnerability window is the simplest way to stop frame-by-frame drain without
per-bacterium cooldown state.

Retry and restart cover two different intentions: clean practice of the current
level, and a fresh run. The run seed keeps a retry identical to the level the
player just lost.

### Consequences

- `.Game_Over` becomes reachable; the state-machine decision and the state table
  in `ARCHITECTURE.md` must reflect it.
- Player health survives level transitions only until the restore policy runs.
  See "Health restore policy"; the policy is settled and lives at one seam.
- Retry and restart are separate reset paths. Each must reset the return roster,
  bullets, hazards, buffs, and world timers; a partial reset is a bug.
- The Phase 4A debug restart reuses the retry path; debug advance reuses the
  normal transition path.
- Contact damage values, the invulnerability duration, and maximum health are
  tuning constants, not architecture.
- Hazards are level-owned and damage through this path; they do not enter the
  bacteria pool or change wave accounting.

## Health restore policy

### Decision

Player health restores to 100% at each level start. The restore runs at the
level-start seam: after the previous level's final damage, before the next
level's first frame, and before any shield conversion. Retry and restart restore
full health through the same seam.

The restore amount is one constant, `HEALTH_RESTORE_PERMILLE = 1000`, so changing
the policy does not scatter magic numbers through the level and player code.

Revisit trigger, not a decision: if health packs, lifesteal, or another in-level
recovery source is added, replace the 100% restore with 50%. At that point health
becomes a resource carried between levels rather than a per-level fail counter.

### Reason

While nothing can restore health, cross-level attrition would only create a death
spiral: one bad level would make every later level harder with no way to recover.
A full restore makes each level independently playable and makes damage tuning
per-level. Expressing the value in permille matches the project's damage and buff
convention and makes the later 50% change a one-line edit.

### Consequences

- The restore happens after the transition's frozen frame, so the transition
  shows the health the player actually finished with; the next level begins full.
- Max-health upgrades restore to the new maximum.
- The regenerative shield's level-start conversion runs after this restore; the
  two orderings must not be swapped.
- The 50% value is deliberately not recorded as the current policy. It is the
  expected replacement once in-level healing exists.
- If health is restored at the level-start seam, retry and advance cannot diverge
  in health behavior.

## Regenerative shield

### Decision

A Phase 7 skill-tree node converts health into a regenerating shield while it is
active. Every level start runs, in order: full health restore, current health set
to 1, shield filled to its maximum.

Baseline shield capacity is 60% of max health. Capacity nodes add to that
baseline, so max-health upgrades raise the 60% portion and capacity nodes raise it
further. The shield starts full at every level, including retry and restart.

The shield absorbs damage before health. The remainder hits health; with 1 health,
any overkill is lethal.

Regeneration waits 2 seconds after the most recent shield damage. Any hit that
reaches the shield resets the timer, so sustained fire suppresses regeneration
entirely. Once the delay elapses, the shield refills continuously until full. The
rate is flat shield points per second; there is no percentage component.

Regeneration and the delay timer advance only while the game is in `.Playing`.
Delay-reduction nodes can lower the wait, clamped at zero. At zero delay a hit
resets the timer to zero and regeneration effectively becomes continuous; that is
the fully invested end state, not the baseline.

If health packs or lifesteal exist, healing is redirected entirely to the shield
at a reduced multiplier while the node is active. Health stays at 1. Overheal at a
full shield is wasted.

The HUD draws the shield as an overlay on the health bar, PoE-style. Because
capacity nodes can push the shield past the 60% baseline, the bar's scale covers
health plus shield rather than health alone.

### Reason

The node trades raw health for recovery: avoided damage is cheap, sustained
damage suppresses the shield, and burst damage is lethal. That is a distinct build
identity rather than a straight upgrade. Starting the shield full each level makes
the node consistent with the level-start health restore and avoids a first-hit
death.

The two-second delay makes the node about breaking contact and recovering, not
tanking under fire. Flat regeneration keeps each node's contribution legible and
avoids capacity nodes quietly improving recovery through a percentage term. With
no item system, the skill tree is also the only source of regen values, so a flat
number per node is easier to tune and explain than a percentage of a changing
shield maximum. It keeps capacity and regen separate: a larger shield takes longer
to refill at the same flat rate. Letting delay nodes reach zero gives the tree a
capstone without making continuous regeneration the starting behavior.

Redirecting healing keeps the 1-health drawback intact. If packs and lifesteal
healed health normally, the first pickup would erase the node's identity.

### Consequences

- Removing or respeccing the node must restore health under the normal restore
  policy at the next level start. The respec path belongs to Phase 7.
- Capacity, flat regen rate, delay reduction, and the healing multiplier are
  tuning constants. The rules above are architecture.
- Capacity does not improve regeneration. A larger shield refills more slowly at
  the same flat rate, which is the intended tradeoff for capacity nodes.
- The shield uses the same damage path as contact and hazards, so every damage
  source gets the shield-first rule for free.
- Shield regeneration and its delay timer are state-gated: neither advances while
  paused or during `.Level_Transition`.
- Health packs and lifesteal are not committed by this decision. The redirect is
  the rule that applies if they are added.
- The 50% health-restore revisit trigger still applies to builds without the node.
- Balance risk: at zero delay with heavy capacity and regen investment, the build
  becomes continuous regeneration. That is the intended capstone; node cost and
  the flat values are the limiters, not hidden rules.
- The debug overlay's player section should show health and shield once the node
  exists.

## State machine

### Decision

`Level_Transition` is a real state that does real work, and it is the designated
mount point for the skill tree when that system is built.

### Reason

The skill tree is deliberately deferred until level advancement, procgen, and
formation generation are solid. Building the transition state now means the later
skill tree mounts into an existing state rather than requiring a rewrite.

### Consequences

- The transition state must own level progression: deriving the next level's seed,
  drawing its wave count, initializing its waves, and resetting per-level state.
  It is the single place level advancement happens.
- It must have observable behavior now — hold the frame, display the level number,
  advance. A transition state with no output is dead code that reads like a
  feature, is hard to test, and is easy to leave broken.
- Note the tension: mounting the future skill tree here was chosen deliberately
  over a purely cosmetic transition, accepting some speculative structure in
  exchange for a clean integration point later.

## Seeding

### Decision

Add `.Level` to the existing `SeedCategory` enum rather than reusing `.Wave`
with a distinguishing number. Add `.Buff` for the per-escape resistance roll, so
buff rolls do not overload `.Enemy` when species choice is wired later.

Derive seeds by **chaining**, not by a single global counter: a level derives from
the run seed by level number, and each wave derives from its level seed by its
index within that level.

### Reason

Self-documenting, and avoids overloading an existing category with a second
meaning.

A global monotonic wave number was considered and rejected. It requires cumulative
state threaded through level transition, and to number level 9's waves you must
already know how many waves levels 1-8 drew — which are themselves seeded draws.
That makes a wave's seed depend on run history rather than on its position, and
draws a level's wave count before any wave can be named.

Chaining satisfies the same uniqueness requirement with no accumulated state, and
keeps the invariant checkable locally: every `(parent, category, number)` triple
appears once.

### Consequences

- The uniqueness invariant is **per parent**, not global. No `(parent_seed,
  category, number)` triple may be reached twice in a run; the same
  `(category, number)` under a different parent is fine. This replaces the earlier
  requirement that `(category, number)` be unique across a full run, which chaining
  makes both unnecessary and misleading.
- `level_init` must draw the level's wave count *before* initializing any wave.
  The loop index is the wave index.
- `level_seed` carries per-level decisions, `wave_seed` carries per-wave ones. The
  flee threshold is `derive_seed(wave_seed, .Level, 0)` rather than a `.Level`
  number on the level seed, so no `.Level` number's meaning depends on how many
  waves a level happened to draw.
- A wave seed is a pure function of `(run seed, level, wave index)` and can be
  recomputed without simulating anything. It must be stored on `Wave` because the
  flee-time buff roll happens after `wave_init` has returned.
- `.Level` no longer means "level number" below the root derivation; it is reused
  for per-level draws with small numbers. A second category would restore strict
  meaning but is not worth it at this call count.
- Same seed in, same run out.
- `master_seed` lives on `World`, not `Game`. The transition path and
  `Level_Transition` both need to derive seeds and only see `World`. Selection —
  fixed from `--seed` or clock-derived — still happens once, in `game_init`, and
  must be written before `world_init` runs.
- The derivation graph has **eight** distinct `(parent, category, number)` triples
  in a run:
  - `(master_seed, .Level, level_number)` → `level_seed`
  - `(level_seed, .Level, 0)` → the level's wave count
  - `(level_seed, .Wave, i)` → `wave_seed`
  - `(wave_seed, .Entry, 0)` → entry points
  - `(wave_seed, .Level, 0)` → flee threshold
  - `(wave_seed, .Wave, 0)` → count jitter
  - `(wave_seed, .Wave, 1 + spawn_index)` → fresh-spawn species (added with
    species variety in 1.4; the `+1` keeps it clear of the jitter triple)
  - `(wave_seed, .Buff, slot_index)` → the buff for a bacterium fleeing from
    that wave
- The species triple is re-derived on a failed spawn retry: `wave_update` returns
  before advancing `spawn_index`, so the next spawn tick reaches the same triple
  again. This is harmless because `derive_seed` is a pure function — the retry
  produces the same species — but it means the uniqueness invariant is about
  *purpose*, not byte-level call count: no triple may be used for two different
  generated values. A literal "never reached twice" reading is violated by the
  retry.
- The buff triple is keyed by the fleeing bacterium's slot. A wave flees once, so
  each slot is used at most once per wave; a bacterium that returns and flees
  again does so under the new wave's seed.
- Index bases: level number is 1-based and player-facing, matching
  `level_to_params`. Wave index is 0-based and internal, matching
  `level.wave[i]`. Mixing them is how a level silently wraps to the wrong block.

## Scope

### Decision

The next slice covers level advancement *and* a minimal menu, rather than level
advancement alone.

### Reason

Level advancement cannot be observed or verified without a way to reach
`.Playing`. Currently `world.state` is set to `.Menu` and never changed, and the
main loop ignores `world.state` entirely, updating every system unconditionally.

### Consequences

- State gating in the main loop is a prerequisite of this slice, not optional
  polish.
- "Minimal menu" means only enough to start the game: state gating, an entry
  action, and a visible hint. A full menu — options, quit confirmation, and so on
  — is separate work.
- Every `GameState` variant must be reachable. `.Game_Over` becomes reachable
  with Phase 5B player health; before that it had no trigger.
- Phase 5B defines the death condition: player health reaches zero through the
  contact and hazard damage path. See "Player survival and damage".

## Menu and debug entry

### Decision

`.Menu` renders **only** the menu. The world is not drawn behind it. Today that is
a title and a keybind hint; the intent is full-screen art behind the same clear
later.

`level_init` runs in `world_init`, before any state transition, so the menu phase
does not generate a level in response to input. Enter is a bare state flip.

`--debug` starts directly in `.Playing` with the debug overlay enabled, skipping
the menu.

### Reason

Drawing the menu over a generated world would make the menu's contents depend on
whether a level already exists, and would show a level the player has not opted
into. Keeping the menu self-contained means `render_menu` owns its own clear and
its own output, and becomes purely a matter of adding art.

`level_init` having exactly one call site is worth more than the purity of
"nothing exists before the player starts". A second call site for the debug path
would be the kind of duplication that drifts — it already caused `--level` to be
silently dropped once.

### Consequences

- `render_state` must handle `.Menu` separately from the world-rendering states.
  Empty cases are not acceptable: `.Menu` previously fell through with no clear,
  which smears the previous frame rather than showing a blank screen.
- The level exists while `.Menu` is displayed; it is simply not drawn or updated.
  This is harmless while nothing observes it.
- `--debug` is a development convenience and does not define a gameplay rule. If
  it ever conflicts with a real startup path, the real path wins.
- `Level_Transition` is the owner of level progression. `world_init` holds the
  only initial generation and the transition holds all later ones; the "one
  call site" rule applies per path, not per program.

## Sequencing

### Decision

Level advancement, procgen, and formation generation will be nailed down before
the skill tree is added.

### Reason

The skill tree is a large independent system — node graph, persistence across
levels, UI, stat application — and building it against unstable underlying
systems risks rework.

### Consequences

- `ARCHITECTURE.md`'s skill tree is committed *intent*, not a speculative idea,
  but it is not next.
- Wave cadence and formation variety are scheduled as Phase 3A, after Phase 3
  (frame pacing) and before Phase 6 (enemy behavior) and Phase 7 (skill tree).
  Tuning before frame pacing would need re-tuning; the handoff seam must exist
  before the flee phase gains animation duration.
- The boss meter and boss fights described in `ARCHITECTURE.md` are also deferred.
  Their interaction with fleeing-driven difficulty is an open question: two
  escalating systems can stack multiplicatively and quietly break difficulty
  tuning, so this should be decided before tuning begins.

## Vet review cadence

### Decision

A vet review runs at the end of each top-level phase in `ROADMAP.org`, not after
each numbered step within a phase. Each phase carries one gate: run
`odin check src -vet` and resolve every finding before the phase is verified.

### Reason

`-vet` catches dead declarations left behind by refactors and stubs, not logic
bugs. Running it after every small step would turn normal in-progress leftovers
into blockers and slow iteration; running it never lets scaffolding accumulate.
The phase boundary is already the project's verification boundary — "a phase
starts when the one before it is verified" — so attaching the gate there adds no
new cadence.

### Consequences

- Phase 1's gate is step 1.8, after the unit tests, not a check after each of
  1.1 through 1.7. Phases 2–11 each carry a final checkbox item.
- A phase is not verified while vet is dirty. The gate is a cleanup obligation,
  not a claim about gameplay correctness; behavioral verification stays with
  the phase's own tasks.
- Vet work found mid-phase is deferred to that phase's gate. This supersedes
  folding vet cleanup into an individual step such as 1.3.
- The gate names `odin check src -vet` explicitly. If a `make vet` target is
  added later, the gate text should point at it.

## Wave pressure

### Decision

Difficulty is carried by three properties, with peak cluster size demoted to a
rhythm knob:

- **Peak floor.** No wave share may fall below the level-1 peak of five. This is
  the only monotonic guarantee about cluster size; it does not promise that later
  waves get bigger.
- **Total pressure.** The level budget stays `3 + level*2` and is split across
  waves under "Enemy counts". It is non-decreasing and is the main structural
  ramp.
- **Sustained occupancy.** Fill/replace handoff is tuned so average alive over
  play does not fall across levels. Deliberate lulls and the fake-out telegraph
  are excepted; there is no "no idle frames" requirement.
- **Wave count is a per-level weighted draw** over `1..MAX_WAVES`, masked to the
  cap `max(1, budget/5)` and renormalised. Weight on one wave falls as the level
  rises, with a floor around 5%, so big waves stay possible but get rarer.
  Weighting later levels toward more waves also feeds the occupancy ramp: more
  waves means more fill/replace handoffs.

### Reason

Level 1 fields five enemies in one wave. Level 2 originally drew one or two waves
under a budget of seven; the two-wave case split into four and three, so the
largest cluster the player saw dropped from five to four. The budget rose while
the pressure fell, which is the opposite of the intended ramp. Average share is a
poor proxy for what the player feels.

The cap fixed that floor, and a first revision tried to guarantee a rising
*ceiling* by flattening the block minima. But a floor of five makes peak and
wave count trade off linearly: `peak ≤ budget − 5·(count − 1)`. Any level that
draws many waves has small ones, so a guarantee that the typical peak rises
would force most high levels to be a single huge wave. That removes the
multi-wave churn the handoff needs and makes the later game flat. The ramp is
therefore carried by the budget and by occupancy, while peak is treated as a
rhythm knob: big waves stay possible, not promised. The initial draw is weighted
toward one wave at low levels and away from it at high levels, so early levels
stay simple and later levels have more waves to overlap.

### Consequences

- Wave count stays a seeded draw, now weighted per level. No run history enters
  wave seeding, and level 1's one-wave-of-five shape survives because the cap
  forces it.
- Peak is allowed to shrink at a later level. That is expected, not a bug, as
  long as the floor of five holds and occupancy does not fall.
- Weighting later levels toward more waves deliberately trades cluster size for
  more handoffs and steadier occupancy. Big waves remain possible at every
  level through the odds floor; they are not typical.
- A bound alone is not enough if waves stay sequential: the next wave cannot
  begin before the current one clears, so pressure still drains at the handoff.
  This decision depends on "Wave handoff".
- Flee thresholds and buff scaling are untouched by this sizing rule. "Flee
  scope" later gates fleeing to the last wave; that is a combat/roster change,
  separate from the pressure ramp.
- Fill handoff (see "Wave handoff") gives one reinforcement burst per handoff:
  the fill wave is sized to the free slots present when it activates. It is not
  a continuous plateau, so occupancy is measured as an average, not as a
  no-idle guarantee.

## Wave handoff

### Decision

Each wave has a handoff mode that decides how **it** starts relative to the
previous wave:

- **`.Replace`** — this wave starts only after the previous wave fully resolves.
  This is the sequential behaviour: no overlap.
- **`.Fill`** — this wave starts while the previous wave is still alive, once
  that wave's live count reaches a relative threshold.

Wave 0 is the opener and has no predecessor; its mode is drawn for seeding
consistency but has no effect. A wave's mode describes its own arrival, not the
next wave's.

A fill wave starts from the same budget share as a replace wave; the total level
budget is unchanged. When a fill wave is shrunk to fit the previous wave's free
slots, the remainder is not lost: it moves to another wave. The fill trigger is

```
live * 1000 <= spawn_count * fill_permille
```

where `live` and `spawn_count` are the **previous wave's** active owned members
and spawned total, and `fill_permille` is the arriving wave's own threshold. The
trigger is gated
on `spawn_finished`, so it cannot fire during the spawn ramp. `fill_permille`
**falls** across the level blocks and carries a seeded per-wave variance.

The mode itself is a per-wave seeded draw with a block-varying probability:
early blocks are mostly `.Fill`, later blocks mix. The final wave is seeded like
every other wave; there is no special-cased finale.

Fill waves fill literal gaps: they spawn into slots vacated by the previous
wave's dead members. Ownership stays with the new wave index; only the slot is
borrowed. Free slots are snapshotted by stored formation-slot index at the fill
wave's activation and are not extended by later deaths. When a fill wave's share
exceeds that snapshot, the fill wave is **shrunk** to those slots and the
remainder moves to the nearest not-yet-spawned wave. If there is no later wave,
the remainder stays with the fill wave itself and spills into its own formation.
A fill wave enters through its **own** entry point and path; the borrowed slot
supplies only the destination.

Formation generation is deferred from `level_init` to a wave's first activation,
after any redistribution, so a wave's final size drives its layout.

A `.Replace` wave that follows a run of `.Fill` waves is the fake-out beat. It
may be preceded by a deliberate short lull and a telegraph (spawn animation,
sound, or screen flash). The lull is a planned presentation beat; it must not
generalize into a general between-wave pause. Deliberate lulls are exempt from
any occupancy target.

A wave still ends only when all of its own members resolve, never on a timer.
Resolution of one wave is still the gate for a `.Replace` follower, but not for
a `.Fill` one.

### Reason

The player wants sustained pressure rather than a burst followed by a pause:
fill waves keep the screen busy while the previous wave drains, and literal gap
filling avoids two bacteria occupying one position. Falling `fill_permille`
means early fills trigger sooner but with fewer free slots, while later fills
wait longer and deliver larger bursts. `.Replace` waves give a distinct rhythm
and the fake-out: the player clears a fill chain believing the level is done,
then a full wave arrives. Seeding the mode and threshold keeps generation
deterministic and stops the finale from becoming predictable. Sharing one budget
share keeps the "Enemy counts" invariant intact, and moving a shrunk wave's
remainder forward keeps the level's total budget exact.

### Consequences

- `wave_index` alone no longer says which waves are active; the bounded active
  window in `world_update` remains, and a follower activates on its own mode:
  `.Fill` on the live-count trigger, `.Replace` when the leading wave has
  resolved.
- Ownership is still carried on the bacterium by wave index, so overlapping
  waves need no composite key. A fill wave's slot borrows the previous wave's
  formation position but is owned by the new wave.
- The `spawn_finished` gate is mandatory for `.Fill`; a wave's live count is
  meaningless while it is still spawning.
- Literal gap filling means the spawn walk cannot rely only on the wave's own
  `formation_positions`; it must use a snapshot of the previous wave's free
  slots. Slots are identified by stored index, not by position, because
  different waves can generate identical coordinates. This overlaps 3A.3
  (multiple formations) and 3A.4 (position-based species), which must preserve
  it.
- The free-slot snapshot is taken once, at activation. A fill wave is a
  one-shot reinforcement; deaths after it activates are not refilled by it.
  This is why the handoff layer is measured by average occupancy.
- A fill wave uses its own entry point and path even when it borrows the
  previous wave's slot. The borrowed slot is a destination, not an identity.
- Formation generation moves from `level_init` to a wave's first activation, so
  its size is final before its layout is drawn. Seeding is unchanged: the layout
  still derives from the wave seed.
- Shrinking a fill wave and moving the remainder changes later waves'
  `enemy_count` at runtime, so level composition depends on player kills.
  Shrinking is one-shot and uses the activation snapshot. Decisions remain
  deterministic given state; a same-seed no-input replay stays identical.
- `fill_permille` and the mode draw each need a seed triple under the wave seed;
  add them to "Seeding" when they land so the per-parent invariant holds.
- The fake-out lull and telegraph are presentation; they must not become a
  general between-wave pause. Phase 6's flee animation must also not gate a
  `.Fill` spawn.
- The final wave is seeded, so the fake-out is probabilistic, not guaranteed.
- Only the last wave can flee (see "Flee scope"), so a mid-level fill wave
  resolves by destruction only. The roster grows only at level end; the earlier
  concern that overlapping waves compound the roster faster no longer applies.
- The trigger reads live count, which depends on player kills; decisions remain
  deterministic given state, and a same-seed no-input replay stays identical.
- `wave_resolution_update`, the roster tick, and level end are unchanged: a wave
  still resolves only when its own members do, and the level ends when the last
  wave does.

### Open questions (not yet decided)

- **Tuning.** The `fill_permille` table and spread (start wide), the mode
  probability ramp, and the lull duration are first-pass values, not
  architecture. Fine-tune once testing starts.
- **Fake-out scope.** Does every replace wave get the lull and telegraph, or
  only a replace that follows a run of fill waves?

## Formation position and species

### Decision

"Front" means closer to the player, not earlier in spawn order. Depth is a
continuous coordinate across the formation, from 0 at the back edge to 1 at the
front edge.

**3A.4 owns depth bias.** Each species has a preferred depth. Placement scores an
empty slot by how close its depth is to that preference:

```
depth_score = 1000 * (1 - abs(slot.depth - species.preferred_depth))
```

The score is used as a seeded weight. There is no discrete front/mid/back class.
Starting preferred depths: E. coli 0.8, Staph 0.7, Strep 0.5, Pseudomonas 0.2.
These are tuning values.

**Phase 6 owns relationships.** They use one relation vocabulary and add to the
same score:

| Relation | Placement effect |
|---|---|
| near | +weight for each pair within the neighborhood |
| avoid | −weight for each pair within the neighborhood |
| pair | +weight when the two are adjacent; zero otherwise |
| protect | +weight when the protector is near the protected |
| leader/follow | +weight when the follower is near the leader and farther from the player |

Relationships land with the group behaviors, so a formation never advertises a
relationship that does not function yet. A returning bacterium keeps its species
and is placed by the same depth and relation score.

### Reason

Continuous depth preserves the front/back intent without forcing a formation
into arbitrary class boundaries. A V or semicircle already places slots at a
range of distances from the player; a preferred-depth score uses that shape
directly, and a species like Strep can sit anywhere without being quantized into
a class.

The relation vocabulary is the same set of group behaviors Phase 6 implements.
Keeping depth in 3A.4 and relations in Phase 6 keeps each phase honest: 3A.4 gets
positional variety, and Phase 6 gets connections that actually do something.

### Consequences

- Species choice moves from the spawn-index draw in `wave_update` to a
  position-aware assignment. This changes the purpose of the
  `(wave_seed, .Wave, 1 + spawn_index)` triple in "Seeding"; that section must be
  updated when step 3A.4 lands.
- Returners keep their species and their resistance buffs; they use the same
  depth and relation score as fresh spawns.
- Depth is a preference, not a constraint. Every slot fills; the score only
  decides which bacterium is most likely to take it.
- Relations are preferences, not constraints. An unsatisfiable relation degrades
  to the depth score rather than failing generation.
- Phase 6 adds a sparse relation table. `pair` and `protect` can require
  adjacency or proximity; `leader/follow` is directional, with the follower
  preferring a slot near the leader and farther from the player.
- The decision applies to generation only. It does not change entry, hold, dive,
  or return motion, which Phase 6 owns.

## Background composition

### Decision

The background is two vertically scrolling layers of 32×32 panels, both seeded
from the level seed. The back layer scrolls slowly and the front layer quickly;
the speed difference is what reads as forward motion. Proposed starting speeds
are 20 px/s for the back layer and 60 px/s for the front.

Sixteen panels are authored: eight for the back layer and eight for the front.
Each level draws a cohesive subset — four back and four front as a starting
point. Panel choice and one of eight orientations (four rotations × two flips)
are seeded per tile.

The front layer is sparse: a seeded hash places panels over roughly 30–40% of
the tiles, leaving gaps for the back layer. The tile pattern is periodic in Y so
scrolling wraps without a special seam. A 128-row period is the starting length.

Scroll and animation advance in `.Menu` and `.Playing`; they freeze in `.Paused`
and `.Level_Transition`.

### Reason

A static layered collage does not create depth; differential vertical scrolling
does, and it supports the fiction that the ship is moving forward through the
arena. A periodic pattern scrolls a randomized collage without a visible wrap
seam or a second generation mechanism. A sparse front layer preserves the back
layer instead of hiding it.

### Consequences

- Presentation only. No decision, spawn, or wave logic reads the background.
- Appending `.Background` to `SeedCategory` keeps existing category ordinals.
- Same seed, same background; different seeds, different subsets and layouts.
- The pattern repeats every period length. A longer period delays recognition at
  the cost of memory; 128 rows is the starting point.
- Scroll speed, subset size, and occupancy are tuning constants, not
  architecture.
- The menu uses the same background; pause and transition hold the current
  offset and animation frame.
- A later camera or player-motion parallax would add an offset to layer
  positions; it should not change selection or wrapping.
- Phase 3B uses a temporary palette. Phase 12 finalizes the palette and recolors
  the atlas; the selection, scroll, and wrap model are unaffected.
