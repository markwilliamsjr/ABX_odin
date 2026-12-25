# Tuning values

Provisional numbers, not architecture. The mechanism decisions live in
`DECISIONS.md`; this file is the single place to change a number. "docs" in the
Where column means a starting proposal is recorded but not yet in code.

## Timing and limits

| Constant | Current | Where |
|---|---|---|
| `TICK_RATE` | 60 | `src/game.odin` |
| `MAX_TICKS_PER_FRAME` | 5 | `src/game.odin` |
| `MAX_ENEMIES` | 50 | `src/game.odin` |
| `MAX_WAVES` | 10 | `src/game.odin` |
| `MAX_BUFFS` | 5 | `src/enemy.odin` |
| `LEVEL_TRANSITION_TICKS` | `5 * TICK_RATE` (temporary) | `src/game.odin` |

## Waves and counts

| Constant | Current | Where |
|---|---|---|
| `WAVE_ENEMY_FLOOR` | 5 | `src/game.odin` |
| `ASSUMED_MIN_ENEMIES_PER_WAVE` | 5 | `src/game.odin` |
| `WAVE_ACTIVE_AHEAD` | 1 | `src/game.odin` |
| Count jitter | 0 in block 0, ±1 from block 1 | `src/level.odin` |
| Level enemy budget | `3 + level*2` | `src/procedural.odin` |
| `ONE_WAVE_PERMILLE` | 700 at level 4, falling to a 50 floor at 24+ (levels 1–3 are 1000 but never read) | `src/level.odin` |

The level budget is the main difficulty ramp and exceeds `MAX_ENEMIES` (50) from
level 24; fill redistribution clamps the target wave and drops any overflow. The
formula is a first pass and may need adjusting by feel for later levels.

Sustained occupancy (average alive over a level) is a tuning target, not a gate:
it should not fall as levels rise, but it is only measurable once representative
play exists (real behavior, damage, and dives). Measure it with the temporary
per-level average from `[debug] level N avg_alive=...` and tune `seat_permille`,
the mode mix, and the wave-count weights together.

## Flee threshold

| Constant | Current | Where |
|---|---|---|
| Base curve | `500 + 225 * (1 + cos(pi * t))`, `t = clamp((level-1)/20, 0, 1)` | `src/level.odin` |
| Per-wave spread | ±50 | `src/level.odin` |
| Clamp | 500–1000 | `src/level.odin` |
| `FLEE_THRESHOLD_PER_BUFF` | 50 | `src/level.odin` |

## Buffs

| Constant | Current | Where |
|---|---|---|
| `BUFF_DEFS.Hardy` | 500 (% of base health) | `src/enemy.odin` |
| `BUFF_DEFS.Resistant` | 800 (permille reduction) | `src/enemy.odin` |
| `BUFF_DEFS.Biofilm` | 10 (hits) | `src/enemy.odin` |
| `BUFF_DEFS.Frenzied` | 300 (% of base speed) | `src/enemy.odin` |
| `BUFF_FRACTION_BANDS` | `{20,40} {100,200} {200,400} {300,600} {500,1000}` per block | `src/enemy.odin` |

## Handoff

| Constant | Current | Where |
|---|---|---|
| `MODE_FILL_PERMILLE` | 1000, 800, 650, 500, 400 for blocks 0–4 | `src/level.odin` |
| `SEAT_BASE_PERMILLE` | 900, 725, 650, 575, 500 for blocks 0–4; fraction of the arriving wave that must be seatable | `src/level.odin` |
| Fill threshold spread | ±100, clamped to 300–950 | `src/level.odin` |
| `FAKEOUT_PERMILLE` | 10, 150, 250, 400, 500 for blocks 0–4 | `src/level.odin` |
| `FAKEOUT_LULL_TICKS` | 20, 30, 40, 50, 60 (max 1 s) for blocks 0–4 | `src/level.odin` |

The fake-out intensity rule (at least one fill since the last fake-out) is a
first pass and needs testing; the probability and lull tables are tuned by feel.

## Formations

| Constant | Current | Where |
|---|---|---|
| `FORMATION_WEIGHTS` | per block 0–4 (Line/V/Semi/Circle/Grid/Stag/Sine): 900/100/0/0/0/0/0, 700/150/150/0/0/0/0, 550/150/150/150/0/0/0, 450/130/130/130/80/80/0, 400/110/110/110/90/90/90 | `src/level.odin` |
| `FORMATION_SPACING_GAP` | 4 logical px added to the widest unlocked sprite; open tuning | `src/enemy.odin` |
| Semicircle/circle radius fraction | seeded 0.6–1.0; scales both ellipse axes | `src/level.odin` |
| Circle ring gap | `min_spacing` (radial) | `src/procedural.odin` |
| V ring gap | `min_spacing` (perpendicular) | `src/procedural.odin` |
| Sine amplitude fraction / frequency | seeded 0.5–1.0 / 1.0–2.0 | `src/level.odin` |
| Region kind filter | literal: a kind must seat at least one; consider capacity weighting | `src/level.odin` |
| Formation pattern chance | 0/80/120/180/250 permille by block vs simple kinds | `src/level.odin` |
| Composite patterns | grid_circle, grid_v, line_circle, circle_grid (2 layers) | `src/level.odin` |
| Composite inner bounds | centered, half previous layer size per axis; dropped below `min_spacing` | `src/level.odin` |

Formation spacing is derived per wave: the widest `width`/`height` among the
unlocked species plus `FORMATION_SPACING_GAP`. The gap is an open tuning number;
4 is a first pass. Curved formations cap by arc length or circumference, so
high-count waves can log a spawn shortfall until multi-ring/multi-region work.

First pass; change during testing. Line stays the plurality and each block
unlocks a silhouette.

## Regions

| Constant | Current | Where |
|---|---|---|
| Region count | `clamp((level - 1) / 5 + 1, 1, MAX_REGIONS)` | `src/procedural.odin` |
| Axis weight | 650 permille to split the longer side | `src/procedural.odin` |
| Split ratio | 0.25–0.75; sliver 0.10–0.25 at 200 permille | `src/procedural.odin` |
| Region gap | 0.5 × `min_spacing` | `src/procedural.odin` |
| Minimum region | one `min_spacing` per dimension and seats 2 in a line | `src/procedural.odin` |
| Formation band height | 25/30/35/40/50% of screen height by 5-level block | `src/procedural.odin` |
| Entry side weight | `1_000_000 / (1_000 + dist²)` per available point | `src/level.odin` |

The band grows in stair steps every five levels, from the top quarter to the top
half of the screen; `BAND_HEIGHT_PERMILLE` is a first pass and is tuned by feel.

The region layout is drawn once per level from `(level_seed, .Level, 1)`. The
count split across regions is proportional to capacity with largest remainder,
so small waves can leave a region empty.

## Bacteria behavior

| Bacteria | Constant | Current | Where |
|---|---|---|---|
| Strep | `STREP_ENTRY_ANGLE_RATE` | 6.0 (higher turns to the path faster) | `src/enemy.odin` |
| Strep | `STREP_ENTRY_SLITHER_AMPLITUDE` | 3 logical px lateral sway on entry | `src/enemy.odin` |
| Strep | `STREP_ENTRY_SLITHER_WAVELENGTH` | 64 logical px per undulation cycle on entry | `src/enemy.odin` |
| Strep | `STREP_ENTRY_SLITHER_SURGE` | 0.3 fractional forward-speed pulse per stroke on entry | `src/enemy.odin` |
| Strep | `STREP_RETURN_SLITHER_AMPLITUDE` | 3 logical px lateral sway on return | `src/enemy.odin` |
| Strep | `STREP_RETURN_SLITHER_WAVELENGTH` | 64 logical px per undulation cycle on return | `src/enemy.odin` |
| Strep | `STREP_RETURN_SLITHER_SURGE` | 0.3 fractional forward-speed pulse per stroke on return | `src/enemy.odin` |
| Strep | `STREP_DIVE_SLITHER_AMPLITUDE` | 3 logical px lateral sway on dive | `src/enemy.odin` |
| Strep | `STREP_DIVE_SLITHER_WAVELENGTH` | 64 logical px per undulation cycle on dive | `src/enemy.odin` |
| Strep | `STREP_DIVE_SLITHER_SURGE` | 0.3 fractional descent-speed pulse per stroke on dive | `src/enemy.odin` |
| Staph | Staph frame duration | 1/16 s per frame, 8 frames | `src/enemy.odin` (`BACTERIA_DEFS.Staph`) |
| Staph | `STAPH_ENTRY_EDGE_GAP` | 10 logical px from the entry screen edge | `src/enemy.odin` |
| Staph | `STAPH_ENTRY_PAUSE` | 0.5 s | `src/enemy.odin` |
| Staph | `STAPH_BURST_ANIM_MULT` | 2.0x frame rate during the burst | `src/enemy.odin` |
| Staph | `STAPH_IDLE_ANIM_MULT` | 0.5x frame rate while holding in formation | `src/enemy.odin` |
| Staph | `STAPH_IDLE_PINGPONG_FRAMES` | 4 frames of jitter either side of the holding frame | `src/enemy.odin` |
| Staph | `STAPH_IDLE_ANGLE_STEP` | 1.5° per ping-pong step; rocks ±3° while holding | `src/enemy.odin` |
| Staph | `STAPH_FACING_MIN_SPEED` | 20 px/s horizontal before the sheet direction flips | `src/enemy.odin` |
| Staph | `STAPH_DIVE_ANGLE_RATE` | 8.0 (short ease; higher snaps faster) | `src/enemy.odin` |
| Staph | `STAPH_BURST_SPEED_MULT` | 2.0x movement speed during the burst | `src/enemy.odin` |
| Ecoli | `ECOLI_IDLE_ANIM_MULT` | 0.5x frame rate while holding in formation | `src/enemy.odin` |
| Ecoli | `ECOLI_ENTRY_DASH_DURATION` | 0.8 s per eased entry/return lunge | `src/enemy.odin` |
| Ecoli | `ECOLI_ENTRY_PAUSE_DURATION` | 0.2 s hold on frame 6 between entry lunges | `src/enemy.odin` |
| Ecoli | `ECOLI_ENTRY_AIM_DURATION` | 0.2 s aim cycle (frames 7, 8, 1) before each entry lunge | `src/enemy.odin` |
| Ecoli | `ECOLI_ENTRY_TURN_RATE` | 10.0 (higher turns to the path faster) | `src/enemy.odin` |
| Ecoli | `ZIGZAG_DASH_DURATION` | 0.8 s per eased lunge | `src/enemy.odin` |
| Ecoli | `ZIGZAG_PAUSE_DURATION` | 0.2 s hold on frame 6 between lunges | `src/enemy.odin` |
| Ecoli | `ZIGZAG_AIM_DURATION` | 0.2 s aim cycle (frames 7, 8, 1) before each lunge | `src/enemy.odin` |
| Ecoli | `ZIGZAG_TURN_RATE` | 10.0 (higher turns to the player faster) | `src/enemy.odin` |
| Staph + Ecoli | `HUNTER_IDLE_TURN_RATE` | 2.0 (higher tracks the player faster while holding) | `src/enemy.odin` |

## Combat and survival

| Constant | Current | Where |
|---|---|---|
| Weapon damage | 3 for Balanced, PCN, PMX (placeholder) | `src/player.odin` |
| `HEALTH_RESTORE_PERMILLE` | 1000 (planned) | docs |
| Player max health, contact/hazard damage, invulnerability | undecided | docs |
| Shield baseline capacity | 60% of max health | docs |
| Shield regen delay | 2 s | docs |
| Shield flat regen, capacity nodes, delay reduction, healing multiplier | undecided | docs |

## Placement and background

| Constant | Current | Where |
|---|---|---|
| Preferred depth: E. coli / Staph / Strep / Pseudomonas | 0.8 / 0.7 / 0.5 / 0.2 | `src/enemy.odin` (`BACTERIA_DEFS`) |
| Depth mix (region weight) | 500 permille region / 500 band | `src/procedural.odin` |
| Formation relation weights | undecided | docs |
| Background scroll: back / front | 20 / 60 px per second | docs |
| Per-level panel subset | 4 back + 4 front of 16 | docs |
| Front-layer occupancy | 30–40% | docs |
| Tile period | 128 rows | docs |
| Frames per panel | 3–4 | docs |

## Brand palette

Provisional role assignment, not a decision. Change it freely until Phase 12
settles it.

| Role | Current | Where |
|---|---|---|
| Main | `#36A9FF` electric blue | docs |
| Background | `#10182B` deep navy | docs |
| Secondary | `#F2F4F8` off-white | docs |
| Accent | `#A8E63D` toxic green | docs |

Contrast on navy: blue 6.97:1, green 11.83:1, white 16.06:1. Blue and green
share a luminance (1.70:1), and blue is close in luminance to several bacteria
hues, so keep white for HUD text and green out of the playfield.
