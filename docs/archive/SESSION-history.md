# Session history

Pre-compaction snapshot of `docs/SESSION.md`, kept verbatim (2026-12-08).
It is history, not current context: the working file is `../SESSION.md`.
Sections are in the order the file accumulated them (mostly newest first,
with older October material in the middle).

## Moved out 2026-12-14 (step 5 scaffold note)

> Step 5 was partially scaffolded in the working tree on 2026-12-11
> (`BorrowedSlot`, `borrowed`, `borrowed_count`, `formation_params`,
> `handoff_started`, a stub `wave_activate`, and the `generate_formation` call
> removed). That tree did not compile and did not generate formations; it was
> restored on 2026-12-12 and step 5 restarts from slices.

Superseded: step 5 was implemented in slices on 2026-12-14 and awaits runtime
verification.

# Current Session

## Date

2026-12-07 (3A.1 step 3 landed: flee gated to the last wave)
2026-12-07 (3A.1 step 1 landed: per-level weighted wave count)
2026-12-07 (3A.1 pressure metric revised: peak floor + budget + occupancy ramp,
per-level weighted wave counts, one-shot fill, free-slot snapshot, own entry
point)
2026-12-06 (wave handoff modes decided: fill/replace, relative trigger, literal
gap-fill, fake-out lull and telegraph)
2026-11-29 (Phase 3 frame pacing implemented and verified)
2026-11-29 (Phase 2 steps 4–7 implemented; determinism jitter check run)
2026-11-28 (health restore policy and regenerative shield node decided)
2026-11-26 (docs/tmp folded into the roadmap; Phase 3B scrolling background
decided)
2026-11-24 (Phase 2 steps 1–3 implemented; tick clock, transition and wave
timers converted)
2026-11-24 (Phase 3A planned; wave pressure, handoff, and placement decisions
recorded; 3A.1 step plan written)
2026-11-23 (1.6 verified; plan archived; Biofilm floor fix recorded)
2026-11-23 (1.5 implemented and archived; docs updated)
2026-11-23 (1.4 implemented; species dives are placeholders)
2026-11-21 (1.4 decisions settled and docs updated; implementation not started)
2026-11-19 (1.3 steps one–six plus the return spawn path, verified; 1.2
complete 2026-11-05; earlier work 2026-11-01 and 2026-10-31)

## Wave handoff decision pass (2026-12-06)

No source changed. Settled the handoff model that replaces the
`threshold_crossed` follower trigger:

- Each wave has a **handoff mode**, drawn from the wave seed, describing how it
  starts relative to the previous wave: `.Fill` or `.Replace`. Fill and replace
  waves start from the same budget share; the level budget is unchanged.
- `.Fill` starts this wave while the previous is still alive when
  `live * 1000 <= previous.spawn_count * fill_permille`, gated on the previous
  wave's `spawn_finished`. `fill_permille` belongs to the arriving wave,
  **falls** across level blocks, and carries a seeded per-wave variance. Start
  the band wide; fine-tune once testing starts.
- `.Replace` starts this wave only after the previous fully resolves.
- The mode mix is seeded with a block ramp: early blocks are mostly fill, later
  blocks mix. The final wave is seeded like every other wave, so the fake-out is
  probabilistic.
- Fill waves fill **literal** gaps: they spawn into slots vacated by the previous
  wave's dead members, owned by the new wave. If the fill wave is larger than the
  free slots, it is **shrunk** to those slots and the remainder moves to the
  nearest not-yet-spawned wave; with no later wave, it stays with the fill wave
  and spills into its own formation.
- Formation generation is **deferred** to a wave's first activation, after any
  redistribution, so the final size drives the layout.
- A replace wave after a run of fill waves gets a deliberate short **lull** plus
  a **telegraph** (animation, sound, or flash). This is the fake-out beat, not a
  general between-wave gap.
- Difficulty has **two layers**: peak share is the generation invariant
  (non-decreasing), sustained occupancy is the handoff target (non-decreasing,
  no idle frames while playable).
- Only the **last wave** can flee. Earlier waves draw their threshold but cannot
  flee; `flee_prohibited` still uses `1000` on the last wave. This keeps the
  roster growth at level end and removes the mid-level flee interplay with fill.
- Open: the fake-out scope (replace-after-fill or every replace); the exact
  `fill_permille` table and mode probabilities. Because only the last wave can
  flee, a wave that feeds a fill trigger never flees, so fill and flee cannot
  collide.

> Superseded in part by "3A.1 pressure metric (2026-12-07)" below: peak is a
> floor, not a monotonic ceiling; the block minima are replaced by a per-level
> weighted draw; fill is one-shot; free slots are stored by index; fill waves use
> their own entry point; and the no-idle requirement is withdrawn.

## 3A.1 plan revisions (2026-12-07)

> Superseded by "3A.1 pressure metric" below. The peak-ceiling wording recorded
> here is no longer the plan.

No source changed. Revised the 3A.1 plan after checking it against the code:

- **Peak share is a ceiling, not a per-level guarantee.** The cap
  `budget / 5` ensures no wave below five, but at block starts it equals the new
  minimum wave count, forcing all-five waves. Level 6's largest wave was
  therefore at most six after level 5's seven or more. The block minima will be
  flattened so the peak-share ceiling keeps rising. Step 1 is reopened; the exact
  ranges are chosen there.
- **Fill is one-shot shrink and redistribute.** A fill wave snapshots the
  previous wave's free slots at activation; if its share is larger, it shrinks
  to the snapshot and moves the remainder to the nearest unspawned wave. Later
  deaths are not refilled by that wave.
- **Free slots are identified by stored formation-slot index**, not by position,
  because different waves can generate identical coordinates.
- **A fill wave uses its own entry point and path.** The borrowed slot supplies
  only the destination, so the reinforcement reads as its own wave.
- **"No idle frames" is withdrawn.** Deliberate lulls and the fake-out telegraph
  are allowed; sustained occupancy is measured as an average.

## 3A.1 pressure metric (2026-12-07)

No source changed. Replaced the peak-share ceiling with a three-property model:

- **Peak floor.** No wave below five. This is the only monotonic guarantee about
  cluster size; it does not promise later waves get bigger.
- **Total pressure.** The `3 + level*2` budget is non-decreasing and is the main
  structural ramp.
- **Sustained occupancy.** Average alive over play is non-decreasing; deliberate
  lulls and the fake-out telegraph are excepted. The handoff carries the felt
  ramp.
- **Peak is a rhythm/variance knob.** A floor of five makes peak and wave count
  trade off (`peak ≤ budget − 5·(count − 1)`), so demanding a rising typical peak
  would force high levels into one huge wave and remove the handoff.
- **Wave count is a per-level weighted draw** over `1..cap`, where `cap` is
  `clamp(budget/5, 1, MAX_WAVES)`. Weight on one wave falls with level and floors
  at 5%, so big waves stay possible but rarer; later levels draw more waves,
  which feeds the fill/replace handoff. The weights are `ONE_WAVE_PERMILLE`,
  recorded in DECISIONS "Early-level determinism".

This supersedes the "peak-share ceiling" wording in this file, `DECISIONS.md`,
`ARCHITECTURE.md`, and `ROADMAP.org`.

## Roadmap expansion (2026-11-26)

No source changed. The `docs/tmp` material was folded into `ROADMAP.org` and the
supporting docs:

- **Phase 3B — Scrolling layered background** added after 3A. Two 32×32 panel
  layers scroll downward at different speeds; each panel loops through 3–4
  frames; the per-level subset, panel, and orientation are seeded. The front
  layer is sparse and the pattern is periodic so vertical scrolling wraps
  without a seam. Decision recorded in `DECISIONS.md` "Background composition";
  step plan at `docs/plans/3B-scrolling-background.md`.
- **Phase 4A — Debug UI expansion** added from `docs/tmp/debug_ui.md`: player,
  enemy, and procgen sections; collision visualisation; debug actions; polish.
- **Phase 6** gains the first roster expansion (Clostridium and Klebsiella) and
  encounter composition from `docs/tmp/bacteria_design.md`.
- **Phase 12 — Visual identity and presentation** added from
  `docs/tmp/branding.md`: palette, typography, wordmark, title screen, UI
  conventions, and promotional assets.
- **Deferred and exploratory** section added for the remaining roster,
  encounter, branding, and debug-UI possibilities. These are not commitments.

## Decision pass (2026-11-26)

Settled the near-term open items:

- Species placement uses a continuous depth score: a preferred depth per species
  in 3A.4, with relation scoring (near, avoid, pair, protect, leader/follow) in
  Phase 6. Starting preferred depths are E. coli 0.8, Staph 0.7, Strep 0.5, and
  Pseudomonas 0.2.
- Phase 4A debug actions: collision/hitbox toggle, restart level, advance level,
  spawn selected species, and force flee. Restart is a clean level slate;
  advance preserves the return roster.
- Settings: defaults < saved < CLI with CLI session-only; a runtime vsync
  failure falls back to the limiter with a notice and is not persisted; settings
  is a page inside `.Menu`.
- Palette: 3B uses a temporary palette; Phase 12 finalizes it and recolors the
  atlas.
- Roster: Clostridium (on-death spore hazard, level-owned hazard list) and
  Klebsiella (armored protector aura) are the first Phase 6 expansion. The five
  starting encounter patterns are recorded in Phase 6; the remaining roster is a
  prioritized backlog table with a promote-when condition per candidate.
- Survival: Phase 5B added before Phase 6 because the hazard and bosses need a
  fail state. Health bar with variable damage at the bottom-left; mutual contact
  damage; a global invulnerability window; reachable `.Game_Over` offering retry
  level or restart run. Clostridium's hazard depends on this path.

## Decision pass (2026-11-28)

- Health restores to 100% at each level start through one permille constant.
  Cross-level attrition would only create a death spiral while nothing restores
  health. Revisit at 50% if health packs, lifesteal, or another recovery source
  is added.
- The regenerative shield node is committed to Phase 7. It sets current health to
  1 and fills a shield to 60% of max health plus capacity nodes at each level
  start. Shield absorbs before health, and regenerates at a flat rate after a
  2-second delay; any shield damage resets the delay. Delay nodes can reach zero,
  making continuous regen a fully invested capstone. Future healing redirects to
  the shield at a reduced multiplier. HUD is a PoE-style overlay with a combined
  scale. Decisions: `DECISIONS.md` "Health restore policy" and "Regenerative
  shield".

## Phase 2 steps 4–7 and verification (2026-11-29)

Steps 4–7 of `docs/plans/archive/2-determinism.md` are implemented, and the
deterministic decision checks were run. The instrumented build was a copy of
`src/` under `/tmp`, so no temporary edit ever existed in the working tree.

- **Comparisons.** Spawn and dive gates are integer comparisons against
  `spawn_delay_ticks`/`dive_delay_ticks`; each adds `ticks_this_frame`, compares
  `>=`, and subtracts the delay once, so a multi-tick frame still spawns one
  enemy and selects one diver.
- **Dive gate.** The `sdl.GetTicks() >= formation_complete_tick` comparison was
  deleted, not converted. `wave_dive_update`'s `!formation_complete` early return
  already gates diving. `level.odin` no longer reads the clock, and
  `formation_complete_tick` now has no reader outside the verification log.
- **Formation completion.** `world_update` derives
  `tick_step = ticks_this_frame / TICK_RATE` and threads it through
  `bacteria_update` into `bacteria_enter_update`. Only the entry path moved; hold,
  dive, and animate stay on `delta_time`. The return path also stays on real time
  deliberately: `.Returning` is only entered from the dive path, which already
  requires `formation_complete`, so it cannot affect the first completion.
- **Dead writes.** `state_start_time`, its eight `sdl.GetTicks()` writes, and the
  `= 0` reset in `bacteria_spawn` were all removed. No reader existed.
- **Verification method.** Frame time was replaced by a synthetic pattern chosen
  by an environment variable, with a 3000-tick cap: `plain` = `1/60`,
  `sub` = `[1/60, 0, 1/120, 0]`, `multi` = 1–3 ticks per frame plus a 20-tick
  stall every 240 frames. Each run used `--seed 1 --level 2 --debug`. A temporary
  forced resolution 180 ticks after formation made the level transition reachable
  without player input.
- **Results.** Spawn gaps were exactly 18 ticks in all three runs. Formation tick
  minus that wave's first spawn tick was identical across the three runs for every
  wave except one — level 4 wave 1 read 121 in `plain`/`sub` and 122 in `multi`.
  The other offsets were 220, 272, 310, and 214. Level 2's transition ticks
  matched exactly; level 3's start moved +2 and end +4 under `multi`.
- **What the +1 is.** Entry progress accumulates in `f32` and float addition is
  not associative, so a different per-frame grouping can cross `t >= 1.0` one
  tick apart. It is the only unexplained variance found. If exactness is ever
  needed, derive entry progress from an integer tick count instead of summing
  per-frame steps.
- **Generated fields unchanged.** A dump of 1122 generated-field lines (levels
  1–26, seed 7: wave counts, enemy counts, region counts, entry points, formation
  positions, thresholds, converted delays) was byte-identical between `HEAD`
  (steps 1–3) and the working tree (steps 4–7), md5 `bf51247f…`. Two runs of the
  same binary also matched. The 1.6 baseline log itself no longer exists — it was
  in `/tmp` and has been rotated — so this compares against `HEAD` instead of the
  original 1.6 capture. Steps 4–7 touched no RNG draw site.
- **Residual: dive scheduling is still motion-coupled.** `dive_delay` is never
  assigned in `level_to_params`, so `dive_delay_ticks` is 0 and the first dive
  lands on the formation tick. Later dives moved by up to 15 ticks between runs
  because `max_simult_divers` is satisfied by a diver whose lifetime is
  motion-driven. Selection is tick-gated; the "is a diver still out" input is not.
  Dive behaviour belongs to Phase 6, and the unset `dive_delay` is its own gap for
  Phase 3A or 6.
- **Gate not yet closed.** `odin check src` was clean when the Phase 2 work
  landed, but `src/cli.odin` is mid-edit for Phase 3 (the `vsync` rename) and does
  not compile, and `odin check src -vet` still reports the five Phase 1 findings
  (`debug.odin` unused `ttf`, two unused locals in `procedural.odin`, two unused
  `bacteria_def` locals in `enemy.odin`).

## Phase 3 — Frame pacing (2026-11-29)

The six functional Phase 3 items landed. The phase vet review is still open.

- **CLI.** `Config` holds `vsync: bool` (default `true`) and `fps: int` (default
  `60`). `--vsync <true|false>` uses `strconv.parse_bool`; `--fps <n>` parses an
  int, accepts `0` as unlimited, rejects negatives, and returns `.ERROR` on a
  parse failure. `--no-vsync` is gone and `--help` lists both flags.
- **Renderer.** `BASE_RENDERER_FLAGS` is accelerated only;
  `initialize_sdl` ORs in `RENDERER_PRESENTVSYNC` when `config.vsync` is true.
  Two earlier attempts were caught before verification: one built a typed
  `renderer_flags` but still passed the old const to `CreateRenderer`, the other
  put the pacer state in function locals and forgot the `return` on the inert
  path.
- **Limiter.** `FramePacer` (`base_ms`, `frames`, `last_fps`) lives in `main`
  beside the tick accumulator and is passed by pointer to `fps_limit`, which runs
  after `RenderPresent`. It is inert while vsync is on or `fps <= 0`, reseeds on
  an fps change, sleeps only whole milliseconds with `sdl.Delay`, and drops the
  debt on overrun. The deadline is `base_ms + (frames * 1000) / fps`: `1000 / fps`
  truncates 60 fps to 16 ms and runs about 4% fast.
- **Verification.** Frame-count instrumentation was added to a copy of `src/`
  under `/tmp`; the working tree was not modified.

  | Run | Expected | Measured |
  |---|---|---|
  | `--vsync true` | monitor rate | 9.95 ms/frame (~100 Hz display) |
  | `--vsync true --fps 30` | unchanged | 9.97 ms/frame |
  | `--vsync false --fps 60` | 16.667 ms | 16.6672 ms; 3600 frames in 60002 ms |
  | `--vsync false --fps 30` | 33.333 ms | 33.34 ms |
  | `--vsync false --fps 144` | 6.944 ms | 6.9467 ms |
  | `--vsync false --fps 240` | 4.167 ms | 4.17 ms |
  | `--vsync false --fps 0` | unbounded | 0.1266 ms/frame, no crash |

  The 60-second run is the drift check: 3600 frames in 60002 ms. The broken
  earlier helper produced 33.5 ms/frame with vsync on at `--fps 30`, 6.2 ms at
  `--fps 144`, and a core dump at `--fps 0`; all three disappeared.
- **Open findings.** `--fps` below 12 still paces the loop but drops ticks
  through `MAX_TICKS_PER_FRAME = 5`, so decisions fall behind wall time; the CLI
  accepts those values today. The vendored SDL2 bindings do not declare
  `RenderSetVSync`, which Phase 5 needs for its runtime toggle; SDL 2.30.0 on this
  machine does export it.
- **Gate.** Six Phase 3 roadmap boxes are ticked; the vet review is not. Five
  Phase 1 findings remain (`debug.odin` unused `ttf`, two unused locals in
  `procedural.odin`, two unused `bacteria_def` locals in `enemy.odin`).

> Vet closed later on 2026-11-29: `odin check src -vet` is clean and roadmap 1.8,
> Phase 2, and Phase 3 vet boxes are ticked. The "vet open" text above and in the
> Phase 2 section is the pre-cleanup state, kept as history.

## Phase 2 progress (2026-11-24)

Steps 1–3 of `docs/plans/2-determinism.md` are implemented; `odin check src` is
clean. `odin check src -vet` still shows only the five findings already deferred
to Phase 1 gate 1.8.

- **Tick producer.** Both `sdl.GetTicks` calls in the main loop are one clock: the
  pre-loop seed and the per-frame read. From `delta_time` the loop emits
  `ticks_this_frame` (accumulator at `TICK_RATE = 60`, clamped to
  `MAX_TICKS_PER_FRAME = 5`) and `total_tick` (monotonic), passing both
  explicitly into `world_update` alongside `delta_time`.
- **Overrun policy.** On a long frame the accumulator clamps and zeroes the
  remainder (clamp-and-drop), so a stall cannot leave every later frame
  re-clamped at the maximum.
- **Transition.** `LevelTransition.elapsed`/`duration` are ticks;
  `LEVEL_TRANSITION_TICKS = 5 * TICK_RATE`; the overlay divides as `f32`, so the
  dim still ramps instead of integer-snapping.
- **Wave timers.** `spawn_delay_ticks`/`dive_delay_ticks` are converted once in
  `wave_init` with `+ 0.5` rounding (0.3s → 18 ticks). `spawn_timer` and
  `dive_timer` accumulate `ticks_this_frame`; `flee_start_tick` and
  `formation_complete_tick` store `total_tick`. `wave_update`, `wave_flee_begin`,
  `wave_flee_update`, `wave_flee_finish`, and `wave_dive_update` take tick
  values instead of `delta_time`.
- **Bugs fixed during the step.** The spawn branch briefly decremented
  `spawn_delay_ticks` instead of subtracting it from `spawn_timer`, shrinking the
  interval toward zero. The first clamp branch left the remainder untouched, so
  every later frame re-clamped to 5 ticks.
- **Naming.** The two wave timestamps were renamed `_time` → `_tick`, and
  `LEVEL_TRANSITION_TIME` → `LEVEL_TRANSITION_TICKS`. A field that holds ticks
  must not be named `_time`; that mismatch is what makes ms/ticks bugs easy.
- **Still wall-clock.** The always-true dive gate
  (`u64(sdl.GetTicks()) >= formation_complete_tick`, now a mixed-unit compare
  that is still true) and the eight dead `state_start_time` writes in
  `enemy.odin`. Steps 4–7 own the comparisons, the gate removal, tick-driven
  formation completion, and the dead writes.
- **Not yet run.** The plan's jitter/same-seed runtime checks are pending; only
  compile checks are recorded so far.

## 3A planning (2026-11-24)

No source changed; decisions recorded in `DECISIONS.md`, a new phase inserted in
`ROADMAP.org`, and the 3A.1 step plan written under `docs/plans/`.

Planning session settled four questions:

- Difficulty is measured by **peak simultaneous enemies**, non-decreasing per
  level. The level-2 dip is real: budget rises 5→7 but the two-wave case splits
  into 4+3, so peak cluster falls from five to four.
- The next wave **overlaps** the current wave's resolve and flee phase. A wave
  still ends only when its own members resolve; that is no longer a global gate
  on the next wave's spawn. Phase 6's flee animation must not restore the gap.
- The work is scheduled as **Phase 3A**, after Phase 3 (frame pacing) and before
  Phase 6 (enemy behavior) and Phase 7 (skill tree). Later phase numbers were
  left unchanged to avoid churning cross-references.
- "Front" means **closer to the player**, not earlier in spawn order. Returners
  take the slot class matching their species. The per-species class mapping and
  whether the bias is a hard rule remain open, tracked in ROADMAP.org.

The phase is split into five steps: 3A.1 cadence and ramp, 3A.2 real layouts,
3A.3 multiple regions, 3A.4 position-based species, 3A.5 dynamic feel. Only 3A.1
has a written plan so far.

> Superseded in part: difficulty is now peak floor + budget + occupancy ramp
> (peak is a rhythm knob, per "3A.1 pressure metric" above), the handoff uses
> seeded fill/replace modes, and only the last wave can flee. The "front" note is
> refined by 3A.4's continuous depth score.

## Goal

Finish the Level and Wave Lifecycle slice: wave resolution, fleeing and
returning, resistance buffs, and real level transition. Clay UI and release
packaging stay deferred.

## What was worked on

The 2026-10-26 implementation session completed Units A–D plus the `wave_index`
field:

- **A.** `WaveParams.total_enemies` → `enemy_budget`, `Wave.total_enemies` →
  `enemy_count`, and `wave_init` takes `enemy_count` explicitly.
- **B.** `level_init` loops over every drawn wave, deriving `.Wave, i` per index,
  with wave 0 coming from the same loop.
- **C.** The level budget is split across waves (base + remainder, floor 3, floor
  wins), a per-wave ±1 jitter is drawn from `derive_seed(wave_seed, .Wave, 0)`,
  and block 0's wave count was specified as `[1, min(level, 4)]` — the draw only
  reached that upper bound once 1.1 added the `+1`.
- **D.** Entries are pinned to `ENTRY_POINTS[2:3]` for levels 1–2.
- `wave_index` added to `Level`, initialized to 0. `Wave.is_active` removed:
  `wave_index` is now the only authority for the active wave.

The 2026-10-31 session restructured the docs only: `ROADMAP.org` now lists
remaining work; rationale moved to `DECISIONS.md`, intended design to
`ARCHITECTURE.md`, and current state to `PROJECT.md`. No source files changed.

The same day's decision session settled two more questions without changing
source:

- **Range semantics** are inclusive: every draw passes `hi + 1`. The documented
  ranges are the source of truth; the exclusive upper bound is an API detail.
- **Wave membership**: the `Bacteria` pool moves into `Level`, each `Wave` gets
  a stored index, and each bacterium stores its owning wave index with `-1` as
  the not-in-play sentinel. Ownership is an independent invariant, and
  `level_init` zeroes the pool and then writes the sentinel into every slot.

Only `DECISIONS.md` and this session file changed in the decision pass; no
source files were touched then.

Roadmap 1.1 was then implemented in `src/level.odin` and committed as
`93405b0`:

- count jitter draws `(-band, band + 1)`; band 0 still skips the draw
- block 0 draws `int_range(1, min(level, 4) + 1)`, with the level-1 shortcut
  retained
- the `MAX_WAVES` branch triggers on `max >= MAX_WAVES` so block 3 joins the
  clamped path, and draws `int_range(min, MAX_WAVES + 1)`
- block 5+ still returns `MAX_WAVES` without drawing
- the threshold spread draws `(-50, 51)` with no adjustment on the result

The 2026-11-01 session implemented the ownership slice of 1.2:

- `Bacteria` moved from `World` to `Level`; `level_init` now takes only
  `(&level, master_seed, level_number)`.
- `Wave.index` stores the wave's position; assigned in `wave_init`, which gained
  a `wave_index` parameter.
- `BacteriaCold.wave_index` stores the owner, with `OWNER_NONE :: -1`. Set in
  `bacteria_init` from a new `BacteriaSpawnParams.wave_index`, and cleared
  together with `hot.active = false` at the health-zero branch in
  `collision_update`.
- `bacteria_pool_reset` zeroes the pool and then writes the sentinel into every
  ownership slot; `level_init` calls it first.
- The formation check, diver count, and `select_first_found` now scan the pool
  by ownership; `Wave.enemy_indices` is deleted.
- A failed `bacteria_spawn` returns before advancing `spawn_index` or
  `spawn_count`, so it is retried on the next spawn tick.
- The formation check counts owned bacteria and requires
  `owned == spawn_count`, so a wave whose members all died is not vacuously
  "holding".

Diving did not work after the first pass: both new owner scans had the skip test
inverted (`==` instead of `!=`), so `select_first_found` rejected the wave's own
bacteria and returned `-1`. Fixing both restored diving.

The counters and spawn-bound slice followed, committed as `b2c7ca5`:

- `destroyed_count` and `fled_count` on `Wave`, with `wave_resolved` returning
  their sum. No stored `resolved` field.
- `collision_update` takes `^Level`. A kill captures `cold.wave_index` before
  clearing `active` and the owner, bound-checks the owner against `wave_count`,
  and increments the owning wave. A per-kill log line is in place.
- `wave_init` now owns its reset: `spawn_count`, `spawn_index`, `spawn_region`,
  `spawn_timer`, `dive_timer`, `formation_complete_time`, `destroyed_count`,
  `fled_count`, `threshold_crossed`, `formation_complete`, `spawn_finished`.
  `level_init` zeroes `level.wave` before the wave loop and sets
  `level_end = false`.
- `spawn_finished` separates "spawning is done" from "the budget was filled".
  It is set when `spawn_count == enemy_count` or when the region walk runs out
  of regions. `Wave.region_count` stores the bound the walk was missing.
- The formation check gates on `spawn_finished` rather than on
  `spawn_count == enemy_count`, so a shortfall wave can still form up.

The first attempt at the spawn bound was inert: `wave_init` never stored
`region_count`, and the exhaustion test used `>` where the walk guarantees
`==`. The two bugs masked each other and only showed on the shortfall path.

The rest of 1.2 landed in `6d0d9ff` and `f7930ed`:

- `wave_update` applies `destroyed_count * 1000 >= spawn_count *
  threshold_permille` once `spawn_finished` and `spawn_count > 0`, sets
  `threshold_crossed` once, and logs the transition. Crossing removes nothing;
  `fled_count` stays zero.
- `wave_resolution_update(level)` runs after the dive update and inside the
  `wave_index < wave_count` guard. It completes the wave when `spawn_finished`,
  `spawn_count > 0`, and `wave_resolved == spawn_count`, advances `wave_index`
  once, and sets `level_end` when the new index reaches `wave_count`.
- The pass logs resolution, advancement, and level end.
- `debug.odin` clamps the displayed wave with
  `min(wave_index, wave_count - 1)`, so the overlay keeps reading a valid wave
  after the level ends.
- The completion gate uses `spawn_finished`, not `spawn_count == enemy_count`,
  so a shortfall wave crosses and completes against what actually spawned.
  `DECISIONS.md` was amended to match.

## 1.3 design decisions (2026-11-06)

No source changed in this pass; these decisions are recorded in `DECISIONS.md`.

- Flee threshold scales with the wave's highest buff count:
  `clamp(base + 50 * max_buff_count, 500, 1000)`, recomputed at the crossing test.
- Returning bacteria substitute into the next wave's existing spawn slots, FIFO,
  returners first, overflow stays queued. The roster is on `World` and is not
  cleared by `level_init`.
- Buff scaffolding lands in 1.3: `BuffCategory`, the 5-slot array, `BUFF_DEFS`,
  `max_health`, and a seeded roll. 1.4 becomes buff effects plus
  `species_unlocked` wiring.
- Buffs roll at flee and are stored on the roster entry. The seed is
  `derive_seed(wave.seed, .Buff, slot_index)`. A sixth escape replaces the oldest
  buff.
- Fleeing is a zero-duration wave phase in 1.3. Crossing marks the rest
  `.Fleeing`; advancement waits for the phase. Revised 2026-11-15: fleeing
  bacteria stay targetable, and `fled_count` is incremented at finish so a phase
  kill counts only as destroyed. The future animation only adds duration and
  motion.
- `Level.flee_prohibited` skips the threshold draw and uses `1000`. It has no CLI
  surface; verify with a temporary code edit.

## 1.3 step one: buff scaffolding (2026-11-06)

Implemented in `src/enemy.odin`; `odin check src` passes.

- `MAX_BUFFS :: 5`; `BuffCategory`; `BuffDefinition` and `BUFF_DEFS` with the
  unit of each category documented.
- `BacteriaHot.max_health` is set from `BACTERIA_DEFS` health in
  `bacteria_init`, and `health` is then restored from it.
- `BacteriaCold.buffs` and `buff_count` are cleared on every spawn, so a reused
  slot cannot inherit the previous occupant's buffs.
- `bacteria_buff_add` appends until full, then shifts slots 1–4 down and writes
  the new category at index 4. It is unused until the flee roll lands.
- All `BUFF_DEFS` magnitudes are `1` placeholders and no effect reads them yet.

Review notes not yet acted on:

- `BuffCategory` is ordered `Frenzied, Hardy, Resistant, Biofilm`, while the docs
  and `BUFF_DEFS` list `Hardy, Resistant, Biofilm, Frenzied`. Freeze the order
  before the seeded roll uses the enum ordinal.
- A magnitude of `1` is meaningful for Biofilm (one hit) but not for Resistant
  (1 permille) or Frenzied (1 speed point). Treat the values as provisional.
- `BacteriaState` was moved above `Sine_Dive`; unrelated to the scaffolding.
- `bacteria_buff_add` sits after `bacteria_animate`, outside the helper section.

## 1.3 step two: `.Buff` seed and `Wave.seed` (2026-11-13)

- `.Buff` is appended to `SeedCategory`, after `.Level`, so existing category
  ordinals and all previously derived seeds are unchanged.
- `Wave.seed: u64` stores the wave seed, assigned in `wave_init` before any
  derivation.
- The existing entry and threshold derivations still use the local `wave_seed`.
  The stored field is unread until the flee roll lands.

## 1.3 step three: return roster (2026-11-13)

- `PendingBacteria` stores species, buffs, `buff_count`, and
  `waves_until_return`. `ReturnRoster` is a compact `[MAX_ENEMIES]` array plus a
  `count`; both live in `src/enemy.odin`.
- `World.return_roster` is zeroed in `world_init`. `level_init` takes only
  `^Level`, so it cannot clear the roster.
- `return_roster_push` appends until full, then shifts the filled portion down and
  drops the oldest entry. `return_roster_pop` removes index 0, shifts the
  remainder, decrements `count`, and zeroes the vacated tail.
- A temporary `return_roster_self_test` ran at startup and passed under the dummy
  SDL video driver: empty pop, FIFO order, cap at `MAX_ENEMIES`, and dropping the
  two oldest on overflow. The check was removed after the run.

## 1.3 step four: flee phase (2026-11-15)

- `Wave.flee_phase_active` marks the phase. `wave_flee_begin` marks every active,
  owned bacterium `.Fleeing`, rolls its buff, and records `flee_start_time`.
- `wave_flee_update` runs after `wave_update` and before `wave_resolution_update`.
  The phase is zero-duration, so it calls `wave_flee_finish` immediately.
- `wave_flee_finish` pushes each survivor into the roster, deactivates the slot,
  clears ownership, and increments `fled_count` per survivor. A bacterium killed
  during the phase is already inactive, so it is neither pushed nor counted as
  fled.
- `fled_count` therefore settles at finish, not at crossing. The
  `flee_phase_active` check in `wave_resolution_update` is load-bearing: killing
  every fleeing bacterium mid-phase makes `destroyed_count` reach `spawn_count`
  before finish runs.
- Fleeing bacteria stay targetable; collision has no `.Fleeing` skip. With a
  zero-length phase this is unobservable in 1.3 and is verified with the
  animation.
- Logs: `flee begin` reports the candidate count, `flee finish` reports
  `fled_count`, roster count, and elapsed milliseconds from `sdl.GetTicks()`.

## 1.3 step five: buff roll at flee (2026-11-15)

- `BuffCategory` is reordered to `Hardy, Resistant, Biofilm, Frenzied`, matching
  the docs. The order is now frozen because it indexes the seeded roll.
- The picker casts `rand.int_range(0, len(BUFF_DEFS))` to `BuffCategory`; the
  range derives from the table, so adding a category cannot silently shorten the
  roll. The roll is inlined in `wave_flee_begin` rather than kept as a helper.
- `wave_flee_begin` derives one RNG per escaping bacterium from
  `derive_seed(wave.seed, .Buff, slot_index)` and appends the roll with
  `bacteria_buff_add`. A sixth escape replaces the oldest.
- `wave_flee_finish` is unchanged: it copies `cold.buffs` and `cold.buff_count`
  into the entry, so the new buff rides along.
- The roll happens at begin, so the pool slot carries the buff during the phase.
  A bacterium killed mid-phase discards the roll with its slot. `bacteria_init`
  clears buffs on reuse.
- `BuffCategory`'s zero value is now `Hardy`, so unused slots past `buff_count`
  read as Hardy. Consumers must iterate to `buff_count` only.

## 1.3 step six: queue scheduling (2026-11-19)

- `return_roster_tick` decrements every `waves_until_return > 0` across the
  filled portion of the roster. Due entries stay at zero.
- `wave_resolution_update` now returns `bool`, true only on the frame a wave
  completes. `world_update` calls `return_roster_tick` only when it returns true,
  so the tick runs once per completion rather than once per frame.
- The tick runs at the end of the wave the bacterium fled from, after
  `wave_flee_update` has pushed it. A pushed delay of one becomes zero in the
  same frame, so the entry is due for the next wave.
- Update order is load-bearing: `wave_flee_update` must stay before
  `wave_resolution_update`, or an entry misses its tick and returns a wave late.
- The tick also runs for the last wave before `level_end`, so a last-wave escape
  is due for the next level's first wave in 1.5.
- No entry is ever observed at delay one between frames; delays above one are
  only reachable through a temporary test edit.

## 1.3 return spawn path (2026-11-19)

- `BacteriaSpawnParams` carries `buffs` and `buff_count`; `bacteria_init` copies
  them onto the slot instead of clearing them, so a reused slot inherits the
  roster entry's buffs while fresh spawns pass a zeroed array and count.
- `wave_update` takes the roster, peeks `return_roster_front_due` at each spawn
  tick, builds the same entry path and destination either way, and pops only
  after `bacteria_spawn` succeeds. Species, buffs, and `wave_index` come from the
  entry for a returner; fresh spawns still use `.Strep`.
- Health is restored to base/max by `bacteria_init`; Hardy's magnitude stays a
  placeholder until 1.4.
- Verified headlessly with a temporary forced crossing under the dummy SDL
  driver: returners lead each wave, buffs compound 1→5 with the cap holding,
  health reads 6/6 on every return, one deferred entry returned a wave late, a
  preloaded roster capped at 50 with the oldest dropped, flee-prohibited logged
  1000‰ on all waves, and two same-seed runs produced byte-identical 72-line
  logs. All temporary edits were reverted; source hashes were unchanged.
- The full-pool spawn-failure case and a phase kill remain untested at runtime.

## 1.3 remaining logs (2026-11-19)

- Three lines landed: `[roster] push` in `wave_flee_finish`, `[roster] drop` in
  `return_roster_push`, and `[wave %v] flee prohibited` in `wave_init`.
  Flee begin/finish, per-slot buff, and return logs already existed.
- Both roster logs report `buff_count`, not the raw `buffs` array. The raw array
  prints unused slots as `Hardy` (zero value), which reads like five buffs; the
  specific category is already carried by the `flee: slot=` line.
- The drop log captures `roster.entries[0]` before the shift loop. After the
  loop, index 0 has been overwritten with `entries[1]`, so logging there would
  name the wrong entry.
- `core:fmt` returned to `src/enemy.odin` for the drop log; it is used, so the
  deferred vet errors at gate 1.8 are unchanged.
- Verified headlessly with temporary edits, all reverted and source hashes
  matched: 48 near-cap preload + 4 fled produced two `drop` lines with
  `roster=50` (cap held), push lines matched the flee lines on species and
  buff count with delay 1, and the temporary flag logged `flee prohibited`
  once per wave alongside `permille = 1000`.
- `flee prohibited` is emitted at init, not at crossing, so it prints per wave
  whether or not the wave actually flees.

## 1.4 decisions (2026-11-21)

No source changed in this pass; decisions recorded in `DECISIONS.md` and the
roadmap, architecture, and current-state docs updated to match.

- Weapon weakness is removed. One `damage` value per weapon;
  `BacteriaDefinition.weakness` and `calculate_bullet_damage` are deleted.
  `WeaponType` stays as identity. Reason: the system could not be made to work;
  progression moves to the skill tree.
- The player starts with Neutral only. No switching control exists today, so none
  is added in Phase 1; Phase 7 adds unlocks, switching, active abilities and
  passive stat nodes. PCN and PMX remain stat-identical placeholders until then,
  to be tuned along a damage-versus-fire-rate tradeoff.
- Buff magnitude is a normalized permille fraction of a per-category ceiling in
  `BUFF_DEFS`, stored per instance on the buff slot and roster entry. Reverses the
  earlier category-only, absolute-magnitude rule; the reason is that level scaling
  and a lucky/unlucky range make magnitude instance data.
- Total magnitude per category is capped at its ceiling: additive-with-cap,
  resolving the Frenzied stacking question. Per-category because the units differ
  (health %, damage permille, hit count, speed %).
- Fraction bands reuse the 5-level blocks. Proposed starting bands in permille of
  ceiling: `[20,40]`, `[100,200]`, `[200,400]`, `[300,600]`, `[500,1000]` for
  blocks 0–4+. Numbers are tuning, not architecture.
- The category stays the first draw from the per-slot RNG; the fraction is a new
  second draw. The flee threshold's `+50 * max_buff_count` is out of scope.
- `species_unlocked` wiring is a separate third substep, after weakness removal
  and buff effects.
- Discrepancy found: `PROJECT.md` claimed weapon selection was implemented.
  `current_ammo` is never written after `player_init`; corrected.

## 1.4 implementation (2026-11-23)

- **A. Weapon weakness removed.** `WeaponDefinition` collapsed to a single
  `damage`; `BacteriaDefinition.weakness` and `calculate_bullet_damage` deleted.
  Neutral, PCN, and PMX are all `damage = 3` placeholders; Phase 7 tunes them.
- **B. Buff effects.** `BuffInstance` carries category and rolled fraction;
  stored on `BacteriaCold`, spawn params, and roster entries. `BUFF_DEFS` holds
  per-category ceilings and `BUFF_FRACTION_BANDS` holds the 5-level permille
  bands. `buff_total` converts each matching slot and caps the sum at the
  ceiling, with the Biofilm floor applied only when a Biofilm slot exists.
  Hardy and Frenzied are applied in `bacteria_init` (health restore moved below
  them); Resistant and Biofilm are applied by `bacteria_dmg_after_buffs` at the
  damage site in `game.odin`. `biofilm_hits` is reset on spawn.
- **Flee roll.** `wave_flee_begin` draws the category then the fraction from the
  per-slot RNG, stores both, and logs the fraction.
- **C. Species variety.** Fresh spawns draw from
  `derive_seed(wave.seed, .Wave, 1 + spawn_index)` against
  `min(species_unlocked, len(BACTERIA_DEFS))`; returners keep their stored
  species. `wave_init` now stores `species_unlocked` (it had been computed but
  never assigned, so the draw started at `int_range(0, 0)` and asserted).
- **All-species placeholder motion.** Entry and return bezier movement are
  duplicated per species, and `entry_path_length` is set for all four in
  `bacteria_init` and `bacteria_return_init`. E. coli's `Zigzag_Dive` advances a
  timer, flips direction on cooldown, moves horizontally and downward, and
  bounces off the screen edges. Pseudomonas's `Sweep_Dive` copies its four
  control points into a temporary `EntryPathData` and reuses `bezier_calc` over a
  fixed two-second placeholder duration. Every dive type now sets
  `return_start_points`, `t = 0`, `dive_initialized = false`, and
  `return_initialized = false` when it enters `.Returning`.
- `return_initialized` reset is load-bearing for repeated dives: without it the
  second return reused the first return's path. This was latent for Strep.
- The duplicated non-Strep blocks and the hardcoded dive speeds are deliberate
  placeholders for Phase 6; Frenzied still reaches only Strep motion.

## 1.5 implementation (2026-11-23)

- **Transition state.** `World.transition` holds a `LevelTransition`
  accumulator (`elapsed`, `duration`). `LEVEL_TRANSITION_TIME` is a temporary
  five-second hold, marked TEMP until the skill tree.
- **Entry.** In `.Playing`, after the wave block, `Level.level_end` switches the
  state to `.Level_Transition`, resets `elapsed`, and logs
  `transition start`. The check is now outside the `wave_index < wave_count`
  guard, so it no longer depends on the final resolution happening inside it.
- **Exit.** The transition branch owns the only later `level_init` call: it
  passes `master_seed` and `level_number + 1`, clears bullets, logs
  `transition end next=`, and returns to `.Playing`. The completed level number
  is captured before `level_init` so the log keeps both values.
- **Reset policy.** The player keeps its position; the return roster is on
  `World` and survives. `level_init` resets `level_end` and the bacteria pool.
- **Render.** `render_level_transition` runs after `render_world`, so the world
  frame is frozen rather than cleared. A blended black overlay ramps to alpha
  220 over the first 10% of the hold; `Level N Cleared` and
  `Wait for next level` are drawn on top. The additive-with-blend text
  allocation from `fmt.ctprintfln` / `fmt.caprintfln` is a temporary leak,
  accepted until the skill tree replaces the transition UI.
- **Removed.** `Level.end_chance`.
- The plan is archived at `docs/plans/archive/1.5-level-transition.md` with an
  Outcome; runtime checks are listed in "Verification to record".

## 1.6 verification (2026-11-23)

Drove the slice headlessly under the dummy SDL video driver with a temporary
instrumented build: a frame-cap auto-exit, generated-state logs at wave init,
a forced flee once a wave finished spawning, a deferred `wave_flee_finish`, a
preloaded roster, and spawn/buff self-test logs. All temporary edits were
reverted — source hashes match `source-hashes-before.txt`, `odin check src` is
clean, and no `TEMP-VERIFY` marker remains. Raw logs and the temporary binary
are in `/tmp/opencode/1.6/`.

- **Seed collisions.** Static audit of all 8 `derive_seed` call sites against
  the 8 triples in DECISIONS "Seeding"; no purpose shares a triple. A failed
  spawn retry re-derives the species triple with the same value, so DECISIONS
  now states the invariant in terms of purpose rather than call count.
- **Same-seed replay.** Two runs at seed 7, level 3, with a forced flee on
  every wave, 3000 frames. All 365 generated-field lines (init seeds, counts,
  thresholds, entries, positions, spawn species, flee rolls, roster pushes,
  returns) were byte-identical. The only four differing lines were
  `[verify] forced flee: frame=` timings, off by one frame — frame pacing, not
  a decision.
- **Seed sensitivity.** At level 3, seeds 1/7/12345 drew 2/3/1 waves with
  different entries. Levels 1–2 stayed pinned: level 1 was one wave of five,
  and both levels used the top-center entry `(320,-50)` across all seeds.
- **Wave-count ranges.** Observed L1=1, L2=1–2, L3=1–3, L5=1–3, L6=4–5,
  L11=6–8, L16=7–10, L20=7–10, L21=9–10, L26=10; no `int_range` panic at 26.
- **Roster and transition.** A level-1 flee returned in level 2's first wave
  with species and buffs intact. The transition-end log read `bullets=0`,
  `roster=5`, `wave_index=0`. Six levels produced six start/end pairs with no
  skip or repeat.
- **Deferred finish.** With a 5-frame delay, `flee finish` preceded `resolved`
  and `advance` on both waves observed; the `flee_phase_active` gate holds.
- **Full roster.** Preloading 48 entries then fleeing a 5-member wave produced
  3 `drop` lines, holding the cap at 50 and dropping the oldest entries.
  Overflow staying queued was already verified in 1.3.
- **Species unlocks.** Level 11 spawned Strep, Staph, and E. coli only; level
  16 added Pseudomonas. Every spawn had a finite nonzero `entry_path_length`.
- **Buff effects.** Hardy raised max health to 36/36 from a base of 6;
  Frenzied raised Strep speed from 170.0 to 416.5; Resistant at 400 permille
  reduced damage 10→6; Biofilm at ceiling 2 absorbed two hits then passed 10.

**Problem discovered and fixed.** `buff_total` in `src/enemy.odin` shadowed
`present` with `present := true` inside its loop, so the outer flag never became
true and the `.Biofilm` floor at the end of the proc never fired. A low early
Biofilm roll (e.g. 20 permille of ceiling 10 = 0) absorbed **zero** hits,
contradicting DECISIONS "Buff magnitude scaling". The developer changed it to
`present = true` after verification; the fix is in the 1.6 commit.

**Harness labeling note.** The temporary self-test printed a wrong expectation
for Resistant (`(expect 5)`); 400 permille of the 800 ceiling is 400 permille,
so 10→6 is correct behavior. The log is otherwise a faithful record.

**Not verified.** The phase-kill half of 1.6 stays deferred to the flee
animation (Phase 6); the full-pool spawn-failure path remains untested.

## Current code state

`odin check src` is clean. Roadmap 1.2 and 1.3 are implemented end to end.
Roadmap 1.4 is implemented: weakness removed, all four buff effects live,
species drawn from the seeded pool, and all four species enter, dive, and
return. The non-Strep entry/hold/dive/return blocks and the hardcoded dive
speeds are placeholders for Phase 6. Roadmap 1.5 is implemented:
`Level_Transition` is a real state that holds the frame, dims the world, shows
the level number, and calls `level_init` for `level_number + 1`.
`Level.end_chance` is gone.

Runtime verification: the 1.3 flee/return checks were exercised headlessly with
a temporary forced crossing, including same-seed replay. The 1.4 species and
buff effects, and the 1.5 transition, have not been recorded as standalone
runtime runs yet.

Two issues recorded in earlier sessions are fixed in the current source: the
wave guard uses `<` and `wave_dive_update` is guarded, and the overlay reads
`wave[wave_index]` consistently and within bounds.

## 3A.1 implementation (2026-11-29)

Steps 1–3 of `docs/plans/3A.1-wave-cadence-and-difficulty.md` are implemented in
`src/level.odin` and `src/game.odin`; `odin check src` and `odin check src -vet`
are clean. Step 4 (verify) is pending.

- **Step 1 — wave-count clamp.** `level_init` now caps the seeded draw with
  `max(1, enemy_budget / ASSUMED_MIN_ENEMIES_PER_WAVE)` (currently 5). The
  seeded draw, floor, and block ranges are untouched; only the upper bound is
  constrained. `MIN_ENEMY_PER_WAVE` was removed in favour of
  `ASSUMED_MIN_ENEMIES_PER_WAVE`.
- **Step 2 — first-spawn delay separated.** `Wave` gained
  `spawn_start_delay_ticks`. `wave_init` sets it to the full `spawn_delay_ticks`
  for wave 0 and 1 tick for followers. `wave_update` selects it when
  `spawn_count == 0`; `spawn_delay_ticks` remains the between-spawn interval.
  Shortfall/failed-spawn handling is unchanged.
- **Step 3 — overlapping waves.** `world_update` now iterates a bounded active
  window `wave_index ..= min(wave_index + WAVE_ACTIVE_AHEAD, wave_count - 1)`
  (currently one ahead), activating a follower only one frame after the previous
  wave crosses its threshold (snapshot of `threshold_crossed`). Per-wave
  `wave_update`/`wave_flee_update`/`wave_dive_update` run for each active wave;
  resolution still advances the leading wave and sets `level_end` only when the
  last resolves.
- **Constants chosen.** `WAVE_ENEMY_FLOOR = 5`, `ASSUMED_MIN_ENEMIES_PER_WAVE = 5`,
  `WAVE_ACTIVE_AHEAD = 1`. `WAVE_ENEMY_FLOOR` is now a tuning constant adjusted
  by feel (previously 3); see DECISIONS "Enemy counts".
- **Share table / spawn timestamps** not yet recorded — step 4 verification
  pending. Baseline replay comparison against the pre-3A.1 state still to run.
- **Resolution.** `world_update` uses the single
  `if wave_resolution_update(...) { return_roster_tick(...) }` form (one
  resolution per frame). The resolution cascade decision (one vs. many
  resolutions per frame) is still open.
- **Superseded in part (2026-12-06).** The follower trigger described above is
  `threshold_crossed`; the handoff decision replaces it with tick-driven
  fill/replace modes, a relative fill threshold, and literal gap filling. Steps 3
  and 4 are reopened for the new trigger.

## Current task

Phases 2 and 3 are implemented and verified. The Phase 2 plan is archived at
`docs/plans/archive/2-determinism.md`; all six functional Phase 3 roadmap items
are ticked. `odin check src` and `odin check src -vet` are clean; the Phase 1
1.8, Phase 2, and Phase 3 vet reviews are closed. Phase 1's 1.7 unit tests
remain open, so the phase order is still a deliberate deviation.

The 3A planning output stands: `DECISIONS.md` carries "Wave pressure", "Wave
handoff", "Flee scope", and "Formation position and species", and `ROADMAP.org`
has the phase with five steps. 3A.1 steps 1–3 are landed; the 2026-12-06 handoff
decision reopened the follower trigger from `threshold_crossed` to seeded
fill/replace modes, and the 2026-12-07 passes settled the peak floor + occupancy
ramp, the per-level weighted count, one-shot shrink, free-slot snapshot, and own
entry point. The revised plan now has step 4 (fill/replace handoff), step 5
(literal fill with shrink and redistribute, deferred formation generation), step
6 (fake-out lull and telegraph), and step 7 (verify). See "Wave handoff decision
pass", "3A.1 plan revisions", and "3A.1 pressure metric" above and the revised
plan.

## Next step

Implement the revised 3A.1 steps 4–6 and run step 7:

- add the per-wave handoff mode and the block-scaled, seeded `fill_permille`;
- gate `.Fill` on `spawn_finished` and the live-count threshold; keep `.Replace`
  on full resolution;
- snapshot the previous wave's free slots at activation by stored slot index;
- make fill waves spawn into those slots with their own entry point, shrink
  oversized ones, and move the remainder to the nearest unspawned wave; defer
  formation generation to activation;
- add the fake-out lull and telegraph before a replace wave that follows fill;
- record the share table, mode mix, `fill_permille`, spawn timestamps, and
  average alive for levels 1–12 with a deterministic kill driver, then run the
  same-seed replay. `odin check src -vet` is already clean.

Then decide the `--fps` floor: values below 12 are accepted but drop ticks under
the Phase 2 clamp. Several findings are recorded but not scheduled: `dive_delay`
is never assigned in `level_to_params`, so `dive_delay_ticks` is 0; dive
scheduling remains motion-coupled through `max_simult_divers` (Phase 6 owns dive
behaviour); and `RenderSetVSync` needs a local declaration when Phase 5 lands.
After that, close Phase 1 (1.7 unit tests) if the deviation is to be reconciled,
then Phases 3A, 3B, 4, 5, and 5B. The 1.7 test seam is still undecided: drive
`level_init` end to end, or extract the budget split and jitter into a pure
helper first. The phase-kill check and the full-pool spawn-failure path remain
outstanding. If you want to feel the change before those phases land, use
temporary edits (`spawn_delay`, forced wave counts) and revert them, as in 1.6.

## Open issues

- `BUFF_DEFS` ceilings and `BUFF_FRACTION_BANDS` are first-pass tuning values,
  not architecture.
- Phase 3B's 20/60 px/s layer speeds, 4+4 per-level panel subset, 30–40% front
  occupancy, and 128-row period are first-pass tuning values, not architecture.
- Phase 5B's maximum health, per-species contact damage, hazard damage, and
  invulnerability duration are first-pass tuning values; the damage path, the
  100% restore seam, and reset semantics are architecture.
- The shield's capacity nodes, flat regen rate, delay reduction, and
  reduced-healing multiplier are first-pass tuning values. The level-start
  conversion order, shield-first damage, the 2-second base delay, and state-gated
  regen are architecture.
- Species placement's preferred depths and relation weights are first-pass
  tuning values. The relation table is sparse and grows with the roster.
- Weapon damage is a flat `3` for Neutral, PCN, and PMX; differentiation is
  Phase 7 work.
- No weapon switching control exists; `current_ammo` is set once in `player_init`.
- No known `odin check src -vet` findings remain; the Phase 1 1.8, Phase 2, and
  Phase 3 vet reviews are closed.
- Wave handoff: fake-out scope (replace-after-fill or every replace); the
  `fill_permille` table and spread; and the mode probability ramp.
- 3A.1 fill and overlap verification needs a temporary deterministic kill
  driver; a no-input replay cannot trigger fill.
- Literal gap-fill and shrink/redistribute must survive 3A.3 multiple formations
  and 3A.4 position-based species; slots are matched by stored index, not
  position, so a fill spawn cannot stack on an occupied slot.
- Flee scope: only the last wave can flee; mid-level waves must resolve by
  destruction.
- `BuffCategory`'s zero value is `Hardy`, so unused buff slots past `buff_count`
  read as Hardy. Any consumer must loop to `buff_count`.
- Frenzied affects only Strep entry and dive motion; Staph, E. coli, and
  Pseudomonas dive speeds are hardcoded placeholders (Phase 6).
- Non-Strep entry/hold/dive/return behavior is duplicated placeholder code. The
  entry copies now take the tick-derived step; Phase 6 replaces them with composed
  behaviors.
- The full-pool spawn-failure path in `wave_update` (no pop, no counter advance)
  is structurally correct but untested at runtime; it needs a temporary edit
  that fills all `MAX_ENEMIES` slots before a spawn tick.
- Fleeing bacteria remain targetable, but the phase is zero-length in 1.3, so a
  phase kill cannot be observed and the counter rule is unverified.
- `fled_count` settles at finish, which makes the resolution gate load-bearing;
  the gate has not been exercised with a deferred finish.
- `LEVEL_TRANSITION_TICKS` is a temporary five-second hold (`5 * TICK_RATE`). The
  temp-allocator leak in the transition text is accepted until the skill tree
  replaces the UI.
- The transition dims and returns to full brightness at the swap; there is no
  fade-in on the new level. A true crossfade would need a second accumulator in
  `.Playing`.
- `--fps` values below 12 are accepted but fall below the Phase 2 tick clamp's
  fidelity floor (`MAX_TICKS_PER_FRAME = 5`), so decisions lag wall time. Enforce
  a minimum or document the floor.
- `dive_delay` is never assigned in `level_to_params`, so `dive_delay_ticks` is 0
  and the first dive shares the formation tick. Dive scheduling is also coupled
  to motion through `max_simult_divers`; Phase 6 owns dive behaviour.
- `wave_init` writes `region_enemy_count[i] = result.placed` for every region,
  i.e. the full total into each. Correct while `compute_formation_bounds`
  returns 1; wrong when it returns more.
- `wave_init` assigns `spawn_region = 0` twice.

## Verification to record

1.5 compile: `odin check src` is clean and `end_chance` has no readers. Runtime
checks still to record:

- clear level 1: exactly one `transition start` for level 1 and one
  `transition end next=2`
- level 2 starts with `wave_index == 0`, `level_end == false`, a fresh bacteria
  pool, and its own wave count and seed
- simulation is suspended during the hold: bacteria, bullets, and player do not
  move, while the world frame stays visible under the overlay
- the overlay ramps to its dim alpha over the first 10% of the hold and the
  level text is drawn on top
- a flee at the end of level 1 returns in level 2's first wave with species and
  buffs intact, and bullets do not carry over
- `--level 16` advances to 17 without re-reading the CLI
- same seed twice: level 2 composition identical; changing the hold duration
  does not change generation
- `--debug` starts in `.Playing` and transitions normally
- regression: wave resolution, flee, roster tick, and logging are unchanged
  until the transition starts

1.4 compile: `odin check src` is clean. Runtime checks still to record:

- level 1: Strep only; level 6 adds Staph; level 11 adds E. coli; level 16 adds
  Pseudomonas
- every fresh spawn has a finite nonzero `entry_path_length` and reaches
  `.Holding`; every species dives and returns without stale positions
- E. coli zigzags and bounces off the screen edges; Pseudomonas sweeps along its
  curve; both return from their dive exit point
- Hardy raises `max_health`; five block-4 Hardy rolls give exactly `base * 6`
- Frenzied raises Strep entry and dive speed
- Resistant reduces damage and floors at 1; Biofilm absorbs exactly its rolled
  hit count and resets on spawn/return
- Biofilm with no buff absorbs nothing; an early low-fraction Biofilm still
  absorbs one hit
- a second dive in the same life returns along its own new path, not the first
- same seed twice: identical species per slot, entry positions, buff fractions,
  and dives

1.3 seed and roster: compile clean. The temporary startup roster self-test passed
under the dummy SDL video driver and was removed: empty pop, FIFO order, cap at
`MAX_ENEMIES`, and dropping the two oldest on overflow. Still to record:

- same-seed run after appending `.Buff`: wave composition, formations, and
  thresholds unchanged from the pre-change build
- a roster entry survives `level_init` (structurally guaranteed by the `^Level`
  signature, but not exercised)

1.3 buff scaffolding: compile clean; no runtime behavior yet. Still to record:

- a reused pool slot starts with `buff_count == 0` and base `max_health`
- seven `bacteria_buff_add` calls leave the five newest, in order, with
  `buff_count == 5`

1.3 flee phase: compile clean; not yet run. The checks are

- level 11: kill to the effective threshold; the remaining bacteria log
  `flee begin`, `fled_count` matches at `flee finish`, the roster grows by that
  count, and the wave advances only after finish
- roster entries carry the remaining species, `waves_until_return == 1`, and the
  freed slots are inactive with `OWNER_NONE`
- `flee finish` elapsed time is reported; it is `0ms` or `1ms` in 1.3
- defer `wave_flee_finish` by a few frames temporarily: the wave must not advance
  while `flee_phase_active` is true, and must advance on the frame finish runs
- prohibited wave: full clear produces no flee phase, no roster entry, and one
  advancement
- a phase kill counts as destroyed and produces no roster entry; deferred with
  the animation because the phase is zero-length

1.3 buff roll: compile clean; not yet run. The checks are

- level 11 forced crossing: each escaping bacterium logs one category, and each
  roster entry has `buff_count == 1` matching the begin log
- same seed twice: identical category per slot per wave
- different slots get independent rolls; a five-member wave should not roll a
  single category
- a sixth escape replaces the oldest: temporary direct test of six
  `bacteria_buff_add` calls
- a phase kill leaves no roster entry and discards its roll (latent at zero
  duration)

1.3 queue scheduling: compile clean; not yet run. The checks are

- forced crossing: after the flee wave completes, every roster entry has
  `waves_until_return == 0`
- temporary delay of 3 in `wave_flee_finish`: it steps 3 → 2 → 1 → 0 across
  successive wave completions and never goes below zero
- a wave that completes without an escape still ticks older entries; an empty
  roster makes the tick a no-op
- last wave: `level_end` is set and the tick still ran
- same seed twice: same delays on the same frames

1.3 flee and return: verified 2026-11-19 under the dummy SDL driver with a
temporary forced crossing (no automated input can land kills). All temporary
edits were reverted and the source hashes matched the pre-test state.

- returners appear first in the next wave, preserve species, and spawn with
  restored health and their buff — passed; `health=6/6` and `species=Strep`
  on every return line across all six waves
- a carried bacterium flees again: new buff, no escape counter; a sixth escape
  replaces the oldest buff — passed; counts compound 1→2→3→4→5 and never
  exceed five, with the cap replacing the oldest
- a full roster drops the oldest; due overflow stays queued — passed; 48
  preloaded + 4 fled left `roster=50`, and the one entry left queued by wave 2
  returned in wave 3
- same seed twice: same thresholds, roster contents, and buff rolls — passed;
  two runs produced byte-identical 72-line logs
- flee-prohibited: passed; all six waves logged `flee prohibited` and
  `permille = 1000`
- 1.3 logs: passed; push lines matched flee lines on species and buff count with
  delay 1, two `drop` lines fired on a near-full roster with `roster=50`, and
  the flag logged once per wave
- not covered: the full-pool spawn-failure path, and a phase kill (deferred to
  the animation step because the phase is zero-length)

1.2 crossing: reported passing.

- boundary at the threshold fraction (cross at 3 of 5 for a 500-per-mille wave)
- set-once: later kills do not re-log
- shortfall wave: crossing uses `spawn_count` as the denominator, not
  `enemy_count`
- zero-spawn wave: no crossing, shortfall log only

1.2 resolution and advancement: not recorded. The checks are

- `--level 11`, five enemies: four destroyed logs the crossing but does not
  advance; the fifth logs resolution and advancement
- multi-wave level: one advancement per wave, `level_end` only after the last
- no stranded bacteria when a wave is left partly alive at low threshold — this
  is the check that separates completion from crossing
- overlay with `--debug` after `level_end` reads a valid wave
- same seed twice: advancement on the same frames

Counters slice: not yet recorded. The checks that prove the increment is
attributed once and to the right wave:

- kill one bacterium → `destroyed_count == 1`, `fled_count == 0`,
  `resolved == 1`
- two bullets into the same bacterium in one frame → still 1
- kill one, let the wave respawn into the freed slot, kill that → 2
  (the recycled-slot case the old index array got wrong)
- kill a whole wave → `destroyed_count == spawn_count`
- same seed twice → the same counts at the same points

Spawn bound: forcing `region_enemy_count[0] = 2` with `enemy_count == 5` should
give two spawns, `spawn_finished == true`, `spawn_count == 2`, and no read of
region 1. Not yet run.

Ownership slice: diving works after the inverted owner scans were fixed. Still
to record are the checks that separate "it runs" from "ownership is correct":

- exactly one bacterium dives at a time (`max_simult_divers = 1`), and the next
  is selected only after the previous one leaves play
- with `--level 2`, wave 1's bacteria are never selected by wave 0's dive pass
- killing bacteria mid-formation does not resurrect the freed slots as divers
- same seed twice: identical formation and dive order

1.1, still unrecorded. The first observations are the ones the old exclusive
ranges hid: levels 2–5 can now draw their full upper wave counts, block 1 waves
can reach 6, block 2 8, and block 3 10. Expected values assume the inclusive
range semantics settled on 2026-10-31:

- level 1: one wave, 5 enemies, no jitter, top-center entry across seeds
- levels 2–5 across seeds: 2, 3, and 4 waves respectively can appear
- level 6+: adjacent shares may differ by 2
- level 20: shares sum to 43, 10 waves can appear
- level 26: 10 waves, shares sum to 55, no `int_range` panic
- same seed twice: identical shares
- seed-collision check across a level's waves
- once resolution exists: same seed twice gives identical wave composition,
  formations, flee thresholds, and return schedules

## Problems discovered in the crossing and resolution slice

- **Completion gated on crossing.** The first `wave_resolution_update` advanced
  when `threshold_crossed` was set, not when `resolved == spawn_count`, so a wave
  advanced with bacteria still alive and left them stranded in the pool, owned by
  a wave that no longer existed. Level 1 hides this: its threshold is 900–1000,
  so crossing and completion happen on the same kill. Any level with a real
  threshold (11+) separates them.
- **A log outside its condition.** The first resolution line was placed before
  the predicate, so it printed every frame and buried the crossing and
  advancement lines. A log that fires on every frame is worse than no log: it
  looks like the channel works while the actual events scroll past.

## Problems discovered in the counters and spawn-bound slice

- **An unassigned bound.** `wave_init` computed `region_count` for the entry
  loop and never stored it on the wave. The walk's bound was therefore `0`, so
  the loop body never ran and the exhaustion branch never fired. The guard was
  inert in exactly the case it existed for.
- **`>` where the walk guarantees `==`.** Exhaustion is `spawn_region ==
  region_count`; testing `>` fell through to the spawn branch and read region
  `region_count`, which is outside the filled regions.
- The two masked each other: with `region_count == 0` the bad comparison was
  unreachable, and with the comparison fixed the missing assignment would have
  read past the filled regions instead. A guard that never executes is not
  tested by playing the game normally; it has to be forced.

## Problems discovered in the ownership slice

- **Inverted skip tests.** Converting `enemy_indices` loops into owner scans
  flipped the guard in two places: `if ... == wave.index do continue` instead of
  `!=`. The selector skipped exactly the wave's own bacteria and returned `-1`,
  so nothing dived; the diver count skipped its own divers, so the cap was never
  reached. The second was masked by the first. Owner scans are `!=` skip tests;
  a scan that "finds nothing" is the symptom to expect when one is inverted.
- **Vacuous formation completion.** An owner scan ignores dead bacteria, so a
  wave whose members had all died would satisfy "all holding" with an empty set.
  The `owned == spawn_count` term is what keeps the check honest; without it the
  formation completes over nothing.

## Problems discovered earlier

- **Loop before the draw.** The wave loop was placed above the
  `wave_count_picker` call, so `wave_count` was still 0 and the loop never ran.
- **Split's else branch.** `share = 0` instead of `base` made every wave past the
  remainder exactly the floor.
- **Jitter band inverted.** Block 0 took band 1 and later blocks took band 0.
- **Swapped call arguments.** `level_number` and `enemy_budget` were passed in
  each other's positions. Both are `int`, so it compiled silently.
- **`int_range` assertion.** Level 1 crashed at startup: `int_range(1, 1)`.
  Guarding that exposed the band-0 jitter and the `MAX_WAVES` saturation.
- `fmt.println("%v", x)` does not format; `fmt.printfln` does.

## Previously completed (2026-10-21 to 2026-10-24)

State and Input, CLI flags, and the planning of the count model. See
`PROJECT.md` Current State and `DECISIONS.md` for the recorded decisions.
