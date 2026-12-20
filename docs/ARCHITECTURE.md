# Game Architecture

This document describes the **intended** design, not the current
implementation. What exists today is tracked in `PROJECT.md`; remaining work is
tracked in `ROADMAP.org`.

Rationale for settled decisions lives in `DECISIONS.md`.

## Gameplay

Bacteria spawn in procedurally generated formations. After each level the player
levels up and is presented with a Path of Exile like skill tree to upgrade their
antibiotic. The tree unlocks weapons (the player starts with Balanced only) and
grants both active abilities and passive stat nodes. Weapons are strong on their
own — there is no weapon-versus-bacteria weakness system — and will be
differentiated by a damage-versus-fire-rate tradeoff. Until that tuning lands,
the current weapon damage values are placeholders.

As the player moves through levels, different types of bacteria become able to
spawn.

A **level** is a sequence of waves. Some levels contain a single wave; others
contain more. The count is drawn from the level's seed by a per-level weighted
draw: early levels usually field one wave, later levels usually several, and a
single large wave stays possible at every level.

A **wave** determines:

- number of enemies (a share of the level's budget)
- formation
- formation bounds
- enemy types
- spawn information

A level's `3 + level*2` figure is an **enemy budget**, not a per-wave count. It is
split across the level's drawn waves, with a floor of five per wave; the floor
wins, so a level may exceed its budget by a few bacteria. Per-wave sizes stay at
five or more, while the budget and wave count carry most of the growth.

Generation variance ramps with level. Early levels are close to authored: level 1
is always a single wave of five, entering from the same point. The wave-count
weights shift from one wave toward many, and per-wave count jitter and
entry-point choice widen, so later levels feel generated. Same-seed
reproducibility is unaffected.

Formation generation happens before spawning.

## State and frame loop

Every frame does two things: update, then render. Both are dispatched on
`world.state`, through `world_update` and `render_state` respectively. The two
switches mirror each other, so each state's behaviour is visible in one place per
phase rather than scattered through the loop.

| State | Update | Render |
|---|---|---|
| `.Menu` | nothing | menu only; no world behind it |
| `.Playing` | full simulation | world |
| `.Paused` | nothing | world, frozen |
| `.Level_Transition` | level progression; holds the frame and advances | world or transition output |
| `.Game_Over` | input only: retry-level and restart-run choices | world, frozen, plus the game-over UI |

Both switches are exhaustive, not partial. Adding a `GameState` must fail the
build until someone answers "what does this state update?" and "what does it
render?". Partial switches default to doing nothing, and doing nothing in render
means an uncleared back buffer, which smears the previous frame rather than
freezing it.

`.Paused` suspends simulation but keeps rendering. A paused game that stops
drawing is not paused, it is broken.

`--debug` starts directly in `.Playing` and enables the overlay, skipping the
menu. The level is generated in both paths, so there is a single call site for
initial level generation.

## Player damage and failure

Player health is a variable-damage bar. Bacteria contact is mutual: the bacterium
deals contact damage and takes contact damage, but is not destroyed by the contact
unless its health reaches zero. A short global invulnerability window follows any
hit. Hazard damage uses the same path.

Hazards, such as Clostridium's on-death spore, are level-owned and separate from
the bacteria pool, so they do not affect `spawn_count`, `destroyed_count`, or wave
resolution.

At zero health, `.Game_Over` offers retry level or restart run. Retry re-initializes
the current level from the run seed and level number; restart re-initializes from
level 1 with the run seed. Both are full resets of health, projectiles, hazards,
buffs, and the return roster.

Health restores to 100% at each level start, through one permille constant. The
restore runs at the level-start seam, so the frozen transition frame still shows
the health the player finished with. The value is expected to become 50% if
in-level healing is added.

Once the Phase 7 shield node exists, the level-start order is: restore health,
set current health to 1, fill the shield. The shield absorbs damage before health.
It waits 2 seconds after any shield damage, then refills continuously at a flat
points-per-second rate; delay-reduction nodes can take that wait to zero, making
regeneration effectively continuous at full investment. The delay timer and regen
advance only while `.Playing`. The shield draws as an overlay on the health bar
with a combined health-plus-shield scale. Any future health packs or lifesteal are
redirected to the shield at a reduced rate.

## Level progression

A level ends when all of its waves are resolved. `Level_Transition` owns
progression: it holds the frame, shows the level number, derives the next
level's seed, draws its wave count, initializes its waves, and resets per-level
state. `world_init` performs the only initial generation; every later level is
created by the transition state.

The pending flee roster lives on the world and must survive this transition.

## Ending a wave

A wave ends when every bacterium spawned in it is resolved. Resolution has
exactly three cases:

| Case | Result |
|---|---|
| Destroyed | Resolved |
| Fled | Resolved, and queued to return |
| Still alive | Unresolved; the wave continues |

There is no other exit. In particular a wave does not end on a timer.

A fleeing wave is headed for resolution when the threshold is crossed; its
counters settle when the flee phase finishes. The wave does not advance until
then. In 1.3 that phase is zero-length. Under the handoff modes below, a `.Fill`
wave may begin spawning while this wave is still resolving or fleeing; a
`.Replace` wave waits for resolution. Phase 6 adds duration and motion to the
flee phase, but that duration must not become a gate on a `.Fill` spawn or it
restores the handoff gap.

## Wave handoff

Each wave has a handoff mode that decides how **it** starts relative to the
previous wave. A **replace** wave starts only after the previous wave fully
resolves. A **fill** wave starts while the previous wave is still alive, once
enough of that wave's slots have been vacated to seat it:

```
free * 1000 >= arriving.enemy_count * seat_permille
```

`free` is the previous wave's vacated slots (`resolved` = destroyed + fled);
`arriving.enemy_count` and `seat_permille` are the arriving wave's own size and
requirement. The
trigger is checked only after the previous wave's spawning finishes. Wave 0 has
no predecessor; its mode is drawn but has no effect. `seat_permille` is the
fraction of the arriving wave that must be seatable before it starts; it falls
across the level blocks and carries a seeded per-wave variance, so early blocks
wait for near-complete seating and later blocks admit partial refills. The mode
is a seeded per-wave draw: early blocks are mostly fill, later blocks mix. The
final wave is drawn like any other, so the fake-out is probabilistic.

Fill waves use the same budget share and spawn into slots vacated by the
previous wave's dead members. The new bacterium is owned by the new wave; the
slot is borrowed. Free slots are snapshotted by stored slot index at the fill
wave's activation, not by position, and later deaths are not refilled by that
wave. If the fill wave's share exceeds the snapshot, the fill wave is
**shrunk** to those slots and the remainder moves to the nearest
not-yet-spawned wave. If there is no later wave, the remainder stays with the
fill wave and spills into its own formation. A fill wave uses its own entry
point and path; the borrowed slot supplies only the destination.

Because a wave's final size can change after redistribution, formation
generation is deferred from `level_init` to the wave's first activation, when
its size is known. The layout still derives from the wave seed.

A replace wave that follows a run of fill waves is a fake-out: a short,
deliberate lull and a telegraph (animation, sound, or flash) precede it. The
lull is not the general between-wave gap and must not be applied to every
handoff.

A wave still ends only when its own members resolve; a fill wave overlaps the
current wave's fight (and flee phase) without changing when either wave ends.

Difficulty is carried by three properties. **Peak floor:** no wave share may fall
below the level-1 peak of five. **Total pressure:** the `3 + level*2` budget is
non-decreasing and is the main structural ramp. **Sustained occupancy:** average
alive over play must not fall across levels; deliberate lulls, including the
fake-out telegraph, are exempt. Peak cluster size is a **rhythm/variance knob**,
not a monotonic invariant: a per-level weighted wave count makes big waves
possible at every level but rarer as levels rise, and later levels draw more
waves to feed the fill/replace handoff. Because a floor of five makes peak and
wave count trade off, the occupancy target, not peak, carries the felt ramp.

## Fleeing, resistance, and returning

Fleeing is not an escape valve. It is the primary difficulty-escalation engine:
*"the next wave's bacteria is determined by what the player is not killing."*
Bacteria that fled are by definition bacteria the player did not kill.

### Trigger

Only the **last wave of a level** can flee. Every earlier wave must be fully
destroyed; its threshold is drawn but not used. The last wave draws its flee
threshold from the seed **once**, at spawn. On every subsequent frame the
threshold is compared deterministically — no per-frame probability anywhere in
the flee path. The threshold is a per-mille fraction **destroyed**; when that
fraction reaches it, the remaining bacteria flee and the wave resolves.

The rolled value is the base. The effective threshold rises with the highest buff
count among the wave's active members, by a provisional 50 permille per buff,
clamped to `[500, 1000]`. The effective value is recomputed at the crossing test,
so killing the most resistant bacterium can lower it.

A level marked fleeing-prohibited skips the draw and uses `1000`, meaning the
last wave cannot flee and must be fully destroyed.

### Resistance

A fleeing bacterium is not destroyed and does not change species. It withdraws,
then returns having developed **resistance**. Four categories:

- **Hardy** — increased maximum health
- **Resistant** — reduced damage taken
- **Biofilm** — absorbs the first N hits
- **Frenzied** — increased speed

Each escape grants one category and restores the bacterium to spawn max health.
Because escapes compound, a bacterium can be fled on repeatedly and stack
resistance, up to five slots. The roll happens at the escape and is stored with
the pending bacterium. A sixth escape replaces the oldest buff.

Each category has a ceiling in `BUFF_DEFS`; the total across a bacterium's slots
is capped at that ceiling. The rolled magnitude is a normalized fraction of the
ceiling scaled by level block, so early escapes are small and late escapes can
reach the cap. See `DECISIONS.md`'s "Buff magnitude scaling".

### The return queue

Fled bacteria queue to return, and the queue **survives level transitions**. A
bacterium enters the *next wave* after its escape; if it escapes again, it enters
the wave after that. A level therefore never opens with the whole backlog at once
— it arrives one wave at a time.

The queue lives on the world, not on a level or a wave. It is FIFO and capped at
`MAX_ENEMIES`; when full, the oldest entry is dropped. Returning bacteria consume
the next wave's existing spawn slots before fresh bacteria, so the wave's count,
formation, and pool bound stay unchanged. If more are due than the wave can hold,
the remainder stays queued for the following wave.

### The flee phase

Crossing the threshold on the **last wave** puts every remaining member into
`.Fleeing`.
The wave's counters settle at the end of the phase, but advancement waits until
then. During the phase ownership is still valid and the fleeing bacteria remain
targetable; a phase kill counts as destroyed and produces no roster entry. At the
end the survivors enter the roster, ownership is cleared, and the slots are freed.
The phase is zero-length in 1.3; a later animation supplies duration and motion
without changing the resolution or roster rules.

### Bosses

There is a hidden boss fight meter that fills as the player completes levels,
raising the likelihood of a boss fight; it resets after one.

At a boss level, **every bacterium must be destroyed** before the player can
advance. Fleeing is not permitted there.

This makes bosses the pressure valve for the resistance system. Without a
periodic hard-clear, a bacterium could be escaped on indefinitely; with it,
escapes are bounded across a run and the roster develops a rhythm — build up,
flush, rebuild — rather than a monotonic ramp.

## Enemy behavior

Species define identity and base properties. Behavior is composed from reusable
categories — movement, attack, defense, group, and lifecycle — rather than
implemented as a separate branch per species. A species is a configuration of
behaviors plus its identity.

Per-instance state (health, behavior state, wave membership, and resistance
buffs) stays separate from species definitions and behavior configuration.
Returning bacteria keep their species; only their buffs change.

The existing four species are refactored onto this model before new species or
behavior categories are added. Behavior choices that affect generated content
must use the seed derivation rules, never wall-clock time.

## Seeding

Every generated value is derived from the run seed through `derive_seed`, which
hashes a `(category, number)` pair against a parent seed. The derivation graph is a
**chain of trees** rooted at the run seed:

```
root
└─ derive_seed(root, .Level, level_number)     → level_seed
   ├─ derive_seed(level_seed, .Level, 0)       → the level's wave count
   ├─ derive_seed(level_seed, .Wave, i)        → wave_seed, i = 0..wave_count-1
   │  ├─ derive_seed(wave_seed, .Entry, 0)    → entry path rng
   │  ├─ derive_seed(wave_seed, .Level, 0)    → that wave's flee threshold
   │  ├─ derive_seed(wave_seed, .Wave, 0)     → that wave's count jitter
   │  ├─ derive_seed(wave_seed, .Handoff, 0)  → that wave's handoff mode draw
   │  ├─ derive_seed(wave_seed, .Handoff, 1)  → that wave's seat_permille variance
   │  ├─ derive_seed(wave_seed, .Handoff, 2)  → that wave's fake-out roll
   │  ├─ derive_seed(wave_seed, .Formation, 0) → that wave's formation pick
   │  ├─ derive_seed(wave_seed, .Wave, 1 + spawn_index) → fresh-spawn species
   │  └─ derive_seed(wave_seed, .Buff, slot)  → a fleeing bacterium's buff roll
   └─ the level's enemy budget is split across its waves; the split itself is
      arithmetic, not a draw
```

`level_seed` carries per-level decisions; `wave_seed` carries per-wave decisions.
A wave's index within its level is its seed key, so a wave seed is a pure function
of `(run seed, level, wave index)` and needs no run history to recompute. The wave
stores its seed so flee-time buff rolls can derive from it after initialization.

The invariant is per parent: no `(parent_seed, category, number)` triple may be
used for two different generated values. The same `(category, number)` under a
*different* parent is fine — this is what lets `.Level` name both a level and a
decision made within it. A triple may be re-derived when a spawn is retried;
`derive_seed` is pure, so the retry produces the same value. See `DECISIONS.md`
"Seeding" for the eight triples and the retry caveat.

## Determinism

The same seed produces the same generated content. Determinism covers *decisions*,
not *motion*:

- A tick counter drives every decision and branch point.
- Real elapsed time moves things, and never decides anything.
- No decision may read wall-clock time.
- A decision may depend on continuous motion only when that motion is itself
  tick-driven.

What this buys is reproducibility of the run's *structure* — wave counts,
formations, flee thresholds, buff rolls — which is what makes a bug report
reproducible. Identical gameplay outcomes are not asserted, and could not be with
a human at the controls.

## Formation generation

Formations, the mix of bacteria types, total bacteria spawned, and the layout are
all procedurally generated from a set of rules. A wave's formation is generated
at its first activation, not at `level_init`, because fill redistribution can
change its final size. It still derives from the wave seed.

The formation kind is a seeded per-wave draw from a block-ramped weight table:
line, V, semicircle, circle, grid, staggered, and sine. Line stays the
plurality and each level block unlocks a silhouette. Every layout caps its
placements by the bounds-derived capacity and the pool size, and orders slots
deterministically. `--formation` forces a kind for testing.

For levels 1–2, entry is pinned to a single top-center point by passing a
one-element list of available points to the entry generator. Later levels draw
from the full set.

## Background

The play field sits over two vertically scrolling layers of 32×32 panels. Both
are generated from the level seed: a per-level subset of panels, a per-tile
orientation, and a sparse front layer. The back layer scrolls slowly and the
front layer quickly, producing the parallax that implies forward motion. Panels
animate through 3–4 frames.

The backdrop is periodic, so scrolling wraps without a seam. It is presentation
only; no gameplay decision reads it. Scroll and animation advance in the menu
and during play, and freeze while paused or in the level transition.

## UI

Clay (https://github.com/nicbarker/clay) is the layout layer for the debug
overlay, menu, settings, and eventually the skill tree. It handles layout only:
the project measures text and turns Clay's render commands into SDL draw calls.

The debug overlay, menu, and settings are currently drawn directly with SDL.
They move to Clay before the skill tree is built.

## Release

Development is Linux-only. Releases are built natively on each target OS rather
than cross-compiled from Linux: macOS needs its SDK, SDL needs per-target import
libraries, and neither build can be smoke-tested remotely.

Assets are resolved relative to the executable, not the working directory, so
shortcuts, app bundles, and Steam launch options all work.