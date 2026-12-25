# Current Session

Last updated: 2026-12-24

## Now

Phase 3A (wave cadence and formations). 3A.1, 3A.2, 3A.3, 3A.6, and 3A.7 are
verified and ticked; 3A.4 (species by depth), the fire gate, and 3A.8
(composite formations) are implemented and ticked, with computer verification
complete on 2026-12-24 (`docs/RESULTS.md`) and two defects tracked in Open
issues. The
formation band now grows in stair steps with level, so later levels have more
room. Sustained occupancy is a tuning item, not a gate: it is not measurable
until representative play exists, so it is tracked in `TUNING.md` rather than
blocking the phase.

The settled 3A.1 model:

- Each wave draws a handoff mode from its seed. `.Fill` starts while the
  previous wave is alive, once `free * 1000 >= arriving.enemy_count *
  arriving.seat_permille` (vacated slots) and the previous wave is
  `spawn_finished`; `.Replace` waits for full resolution. Early blocks are
  mostly fill, and the mix shifts later.
- `seat_permille` is the fraction of the arriving wave that must be seatable.
  It falls across level blocks and carries a seeded per-wave variance, so early
  blocks wait for near-complete seating and later blocks admit partial refills
  (mini waves).
- Difficulty is a peak floor of five and a non-decreasing `3 + level*2` budget.
  Peak is a rhythm knob, not a guarantee; deliberate lulls are exempt.
  Non-decreasing sustained occupancy is a tuning target, not a verified gate.
- Wave count is a per-level weighted draw over `1..cap`; the one-wave weight
  falls with level to a ~5% floor, so big waves stay possible but rarer.
- Fill waves take the previous wave's free slots by stored index, snapshotted
  once at activation. They use their own entry point, shrink when oversized,
  and move the remainder to the nearest unspawned wave. Formation generation
  is deferred to activation.
- A `.Replace` after a fill may fake out: a seeded block-scaled chance of a
  short lull plus a red screen-edge telegraph, armed by a fill and disarmed
  when it fires. Rare early, common late.
- Formation kind is a seeded per-wave draw from a block-ramped weight table
  (line stays the plurality; each block unlocks a silhouette): line, V,
  semicircle, circle, grid, staggered, sine. `--formation` forces one for
  testing.
- Only the last wave can flee, so a fill trigger and a flee cannot collide.

## Next step

1. 3A.5 dynamic feel (seed-picked entry paths, more simultaneous divers);
   needs a step plan first.
2. Occupancy tuning when representative play exists (see `TUNING.md`).
3. Parked for later: weapon shot timer and ammo count (see `ROADMAP.org`
   Phase 7).

## Open issues

- `--fps` below 12 is accepted but falls under `MAX_TICKS_PER_FRAME = 5`, so
  decisions lag wall time. Enforce a floor or document it.
- `dive_delay` is never assigned in `level_to_params`, so `dive_delay_ticks` is
  0 and the first dive shares the formation tick. Dive scheduling is also
  motion-coupled through `max_simult_divers`; Phase 6 owns dive behavior.
- Fill shrink clamps a target wave to `MAX_ENEMIES` and drops any overflow; the
  budget-vs-pool relationship is a later-level tuning question.
- `LEVEL_TRANSITION_TICKS` is a temporary five-second hold, and the transition
  has no fade-in on the new level.
- Wave 0 can arm the fake-out: its mode is drawn but "ignored", yet a `.Fill`
  draw on wave 0 sets `fakeout_armed`, so the first `.Replace` wave of a level
  can telegraph with no real fill behind it. Decide whether arming requires
  `index > 0`.
- Deferred runtime checks: the full-pool spawn-failure path, and a phase kill
  during the flee animation (Phase 6).
- Staggered capacity probe overestimates in one-row regions: probed at
  `count = MAX_ENEMIES` it reports the full row width, but at small shares the
  generator halves its columns (`(count + 1) / 2`), so the level-10 strip logs
  cap=24 yet places 4 of its share of 8 (spawn shortfall 19/23). Pre-dates 3A.8;
  fix the probe or the generator in a later slice.
- Depth bias is weak for front species (verification C1, 8 seeds at level
  16): in share terms Staph and Pseudomonas skew correctly and Strep is
  neutral, but E. coli is flat (25% of back slots vs 27% of front). Front
  slots are scarce and Staph competes for them; consider steepening the
  score (e.g. squared) as a tuning slice.

## Recently landed

- 2026-12-24: Code-review cleanup A–C: hoisted formation log, offset fix,
  `capacities` alias removed, slot depths precomputed, prefix-drop roster
  removal with failed-pick guard, dead roster helpers removed. D deferred
  to 3A.9. Regression evidence in `docs/RESULTS.md`.
- 2026-12-24: 3A.8 verified and closed (Step 5 evidence in `docs/RESULTS.md`):
  roadmap ticked, plan archived, layer slot order recorded in DECISIONS.
- 2026-12-24: Carve-swallow fix: the pattern picker rejects any spec with a
  layer empty after carve (falling back to a simple kind), and forced specs
  log empty layers. Reruns in `docs/RESULTS.md` ("Fix: carve-swallow").
- 2026-12-24: Verification complete for 3A.8, the fire gate, and 3A.4
  (`docs/RESULTS.md`); two defects from it are tracked in Open issues.
- 2026-12-24: 3A.4 implemented: species composed per wave and assigned
  instance-first by mixed region/band depth at activation (`.Species,0`
  stream); returners placed first with stored buffs; verified 2026-12-24
  (front-species bias weak, see Open issues).
- 2026-12-24: Fire gate: the player cannot fire until all of wave 0's
  bacteria are placed holding in formation.
- 2026-12-24: 3A.8 step 1 in the tree: `FormationParams` is a layer list (max 4),
  generation loops layers into sequential slots, and the unused
  `WaveParams.formation_params` is deleted. All seven `--formation` layouts
  verified at level 10 (totals 23); the Staggered shortfall above is pre-existing.
- 2026-12-19: Debug aids: per-region tints under the entities (follows the debug
  toggle), the overlay panel moved to a bottom-right square, and the run seed
  logged at startup for replay with `--seed`.
- 2026-12-19: Formation band height now stair-steps by 5-level block, 25% to
  50% of screen height; `BAND_HEIGHT_PERMILLE` is recorded in `TUNING.md`.
- 2026-12-19: 3A.7 verified and closed. Nested V rings fill the wedge outer
  first, `min_spacing` apart perpendicular, each ring spread when not full.
- 2026-12-18: 3A.6 verified and closed. Multi-ring circles place the full wave
  per region (level 10: 23/23 across two regions; level 4: 11/11), with rings
  reading even and staying inside the band.

- 2026-12-18: 3A.3 closed. Entry points are side-matched per region by squared
  distance (single-region waves keep the uniform draw), each region draws its
  own formation kind filtered to kinds that seat at least one, formation fit
  probes use `(wave_seed, .Formation, 1)`, and V points spread along the arm
  when below capacity.

- 2026-12-17: 3A.3a-b2: seeded BSP regions now drive spawning. Per-region
  formations and capacity-proportional counts, and fill waves seat borrowed
  destinations across regions in spawn order. Entry points are per region but
  not yet matched to the region's side (3A.3c), and formation kinds are still
  one per wave (3A.3d).

- 2026-12-17: 3A.6 in the tree: circle rings are now ellipses over the band with
  a `min_spacing` radial gap, and multi-ring stays for the smaller region bounds
  planned in 3A.3. The level-10 circle wave places 23 (was 13). Visual check
  pending.

- 2026-12-16: 3A.2 closed. The seven layouts were visually checked; grid
  columns are aspect-aware with a row-capacity fallback, and staggered spans at
  least two rows. The circle shortfall stays until 3A.6 multi-ring.

- 2026-12-16: 3A.1 step 7 verification via debug overrides. Confirmed: fill
  activates only after `spawn_finished`; the seat fraction fires on the
  inclusive boundary (seat 500 → 4 free slots, seat 900 → 8); `.Replace` waits
  for full resolution; two waves can own live members in one frame; fill
  shrink/redistribute chains across waves; only the last wave flees and pushes
  roster entries; the fake-out telegraph and lull fire on replace waves;
  same-seed replay is identical for generation and spawn ordering. Occupancy
  across levels is deferred to tuning; fill-slot stacking remains a visual
  check.

- 2026-12-14: Staph 8-frame sheet; direction-aware animation (reverse when
  moving left, hold when stationary, faster during the burst); shared entry
  staging (approach, pause 10px inside the entry edge, snap straight to the
  formation slot) for both entering and returning. Dive numbers still open.
- 2026-12-14: 3A.2 formations: V, semicircle, circle, grid, staggered, and sine
  generators; seeded block-ramped formation picker; `--formation` override.
  Runtime verification pending.
- 2026-12-14: debug CLI overrides for testing the handoff: `--waves`,
  `--mode`, `--seat`, `--fakeout`, `--lull`. They can exceed the level budget,
  and the fakeout override bypasses the fill-armed gate.
- 2026-12-14: 3A.1 steps 5–6: deferred formation generation, literal slot fill
  with shrink/redistribute, seat-based fill trigger, and the seeded fake-out
  lull plus telegraph. Runtime verification pending.
- 2026-12-14: fill trigger re-anchored to the arriving wave; `fill_permille`
  renamed `seat_permille`. Early blocks wait for near-complete seating, later
  blocks admit partial refills.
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
- Current step plans: `plans/3B-scrolling-background.md` (Phase 3B, after 3A
  closes); no 3A.5 plan file yet
