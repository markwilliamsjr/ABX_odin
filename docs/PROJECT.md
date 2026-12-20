# ABX!

## What is it?

ABX! is a 2D action game written in Odin using SDL2.

The player is an antibiotic fighting waves upon waves of bacteria.

## Goal

Fun, deterministic enemy waves: the same seed produces the same results every
time.

## Technology

- Odin
- SDL2
- Linux

## Current State

What exists today. Intended design: `ARCHITECTURE.md`. Remaining work:
`ROADMAP.org`. Why things are the way they are: `DECISIONS.md`. Provisional
numbers: `TUNING.md`.

| Subsystem | State |
|---|---|
| Player | Movement, firing, bullets, bullet/bacteria collision. Balanced ammo only; no switching control (Phase 7). One damage value per weapon; Balanced, PCN, and PMX are all 3 until tuned. |
| Bacteria | Four species in a level-owned SoA pool: spawn, movement, diving, rendering. All four enter, hold, dive, and return; non-Strep motion is a placeholder (Phase 6). Each stores its owning wave index, with `-1` for not in play. |
| Waves and levels | Seeded level and wave seeds; weighted wave count; `3 + level*2` budget split with floor 5 and ±1 jitter; ownership scans; `destroyed_count`/`fled_count`; threshold crossing; resolution and advancement; last-wave flee; seeded `.Fill`/`.Replace` handoff activation; seeded fake-out lull/telegraph. |
| Generation | Seed chaining, entry-point selection (top-center pinned for levels 1–2), formation bounds, seeded formation pick (line, V, semicircle, circle, grid, staggered, sine), entry paths. |
| Flee and return | Buff-scaled threshold, zero-length flee phase, seeded buff roll, FIFO roster on `World` that survives transitions, returners filling the next wave's slots. |
| Transition | `.Level_Transition` holds the frame, dims it, shows the level number, and calls `level_init` for the next level. The five-second hold is temporary. |
| App shell | Menu, playing, paused, and transition states; Esc pauses; `--debug` skips the menu. `Game_Over` exists but is unreachable until Phase 5B. |
| CLI | `--debug`, `--seed`, `--level`, `--vsync <true\|false>`, `--fps <n>`, `--waves <n>`, `--mode <fill\|replace>`, `--seat <n>`, `--fakeout <n>`, `--lull <n>`, `--formation <f>`, `--help`. |
| Clocks | The main loop is the only wall-clock reader: a fixed tick count for decisions, real elapsed time for motion, and a deadline-accumulator FPS limiter when vsync is off. |
| Debug overlay | FPS, state, wave count, and the active wave's flee threshold, drawn directly with SDL. |

Not yet implemented, grouped by the phase that owns it:

- 3A.1: literal slot filling with one-shot shrink/redistribute, deferred
  formation generation, and the fake-out lull/telegraph. Handoff activation
  exists; slot filling does not.
- Fleeing animation (Phase 6).
- Player health, contact and hazard damage, invulnerability, game over, and the
  health bar (Phase 5B).
- Scrolling layered 32×32 panel background (Phase 3B).
- Per-species entry/hold/dive/return behavior and the Clostridium and
  Klebsiella roster expansion (Phase 6).
- Weapon switching and unlocks, the skill tree, and the regenerative shield
  node (Phase 7).
- Clay UI, settings, bosses, and adaptive wave composition.
- Branding and presentation assets (Phase 12).
- Unit tests.
- Cross-platform release packaging.

## Important Principles

- Deterministic generation
- Simple systems
- Minimal dependencies
- Explicit data flow
