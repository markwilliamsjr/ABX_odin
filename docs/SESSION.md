# Current Session

Last updated: 2026-12-12

## Now

Phase 3A.1 (wave cadence and difficulty ramp), in `src/level.odin` and
`src/game.odin`. The 2026-12-06/07 passes settled the handoff and pressure
model. Steps 1–4 are in the tree (step 4 is commit `f2f311b`); steps 5–7 remain.

Step 5 was partially scaffolded in the working tree on 2026-12-11
(`BorrowedSlot`, `borrowed`, `borrowed_count`, `formation_params`,
`handoff_started`, a stub `wave_activate`, and the `generate_formation` call
removed). That tree did not compile and did not generate formations; it was
restored on 2026-12-12 and step 5 restarts from slices.

The settled model:

- Each wave draws a handoff mode from its seed. `.Fill` starts while the
  previous wave is alive, once `live * 1000 <= prev.spawn_count *
  fill_permille` and the previous wave is `spawn_finished`; `.Replace` waits
  for full resolution. Early blocks are mostly fill, and the mix shifts later.
- `fill_permille` falls across level blocks and carries a seeded per-wave
  variance.
- Difficulty is a peak floor of five, a non-decreasing `3 + level*2` budget,
  and non-decreasing average occupancy. Peak is a rhythm knob, not a
  guarantee; deliberate lulls are exempt.
- Wave count is a per-level weighted draw over `1..cap`; the one-wave weight
  falls with level to a ~5% floor, so big waves stay possible but rarer.
- Fill waves take the previous wave's free slots by stored index, snapshotted
  once at activation. They use their own entry point, shrink when oversized,
  and move the remainder to the nearest unspawned wave. Formation generation
  is deferred to activation.
- Only the last wave can flee, so a fill trigger and a flee cannot collide.

## Next step

Finish the revised 3A.1 plan
(`docs/plans/3A.1-wave-cadence-and-difficulty.md`):

1. Step 5: literal gap filling with one-shot shrink and redistribute, and
   deferred formation generation.
2. Step 6: fake-out lull and telegraph before a replace wave that follows fill.
3. Step 7: with a deterministic kill driver, record the share table, mode mix,
   `fill_permille`, spawn timestamps, and average alive for levels 1–12, then
   run the same-seed replay. `odin check src -vet` was clean at `f2f311b`; the
   2026-12-11 working tree broke the build and has been restored.

## Open issues

- `--fps` below 12 is accepted but falls under `MAX_TICKS_PER_FRAME = 5`, so
  decisions lag wall time. Enforce a floor or document it.
- `dive_delay` is never assigned in `level_to_params`, so `dive_delay_ticks` is
  0 and the first dive shares the formation tick. Dive scheduling is also
  motion-coupled through `max_simult_divers`; Phase 6 owns dive behavior.
- `wave_init` writes `region_enemy_count[i] = result.placed` for every region,
  i.e. the full total into each. Correct while `compute_formation_bounds`
  returns 1; wrong when it returns more.
- `wave_init` assigns `spawn_region = 0` twice.
- `LEVEL_TRANSITION_TICKS` is a temporary five-second hold, and the transition
  has no fade-in on the new level.
- `RenderSetVSync` is not declared in the vendored SDL2 bindings; Phase 5 needs
  a local declaration.
- Deferred runtime checks: the full-pool spawn-failure path, and a phase kill
  during the flee animation (Phase 6).

## Recently landed

- 2026-12-11: `BacteriaSpawnParams` and `BacteriaCold` gain
  `formation_regions`/`formation_slots` scaffolding (`7346ad5`).
- 2026-12-07: seeded fill/replace handoff (3A.1 step 4, `f2f311b`).
- 2026-12-07: pressure metric revised, flee gated to the last wave, weighted
  wave count per level.
- 2026-11-29: Phase 3 frame pacing verified; 3A.1 steps 1–3.

## Where things live

- Remaining work and phase order: `ROADMAP.org`
- Intended design: `ARCHITECTURE.md`
- Why decisions were made: `DECISIONS.md`
- Provisional numbers: `TUNING.md`
- What exists today: `PROJECT.md`
- Session and decision history before 2026-12-08: `archive/`
- Current step plan: `plans/3A.1-wave-cadence-and-difficulty.md`
