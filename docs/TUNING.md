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
| `ONE_WAVE_PERMILLE` | 700 at level 4, falling to a 50 floor at 24+ (levels 1–3 are 1000 but never read) | `src/level.odin` |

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
| `FILL_BASE_PERMILLE` | 800, 725, 650, 575, 500 for blocks 0–4 | `src/level.odin` |
| Fill threshold spread | ±100, clamped to 300–950 | `src/level.odin` |
| Fake-out lull duration | undecided | docs |

## Combat and survival

| Constant | Current | Where |
|---|---|---|
| Weapon damage | 3 for Neutral, PCN, PMX (placeholder) | `src/player.odin` |
| `HEALTH_RESTORE_PERMILLE` | 1000 (planned) | docs |
| Player max health, contact/hazard damage, invulnerability | undecided | docs |
| Shield baseline capacity | 60% of max health | docs |
| Shield regen delay | 2 s | docs |
| Shield flat regen, capacity nodes, delay reduction, healing multiplier | undecided | docs |

## Placement and background

| Constant | Current | Where |
|---|---|---|
| Preferred depth: E. coli / Staph / Strep / Pseudomonas | 0.8 / 0.7 / 0.5 / 0.2 | docs |
| Formation relation weights | undecided | docs |
| Background scroll: back / front | 20 / 60 px per second | docs |
| Per-level panel subset | 4 back + 4 front of 16 | docs |
| Front-layer occupancy | 30–40% | docs |
| Tile period | 128 rows | docs |
| Frames per panel | 3–4 | docs |
